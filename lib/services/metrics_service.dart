import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'api_client.dart';

/// Pushes OpenAI and Supabase metrics to the Mychanic API telemetry proxy,
/// which forwards them to Prometheus/Mimir using server-side credentials.
///
/// The payload encoding (protobuf + snappy) is the same as before;
/// only the destination changes from direct Prometheus to the API proxy.
class MetricsService {
  static final MetricsService instance = MetricsService._();
  MetricsService._();

  static const List<double> _latencyBuckets = [
    100, 250, 500, 1000, 2500, 5000, 10000, 30000, 60000,
  ];

  final Map<String, int> _counters = {};
  final Map<String, _HistogramAcc> _histograms = {};

  void recordOperation({
    required String operation,
    required String table,
    required String result,
    required int responseTimeMs,
  }) {
    _inc('supabase_operations_total{operation="$operation",result="$result",table="$table"}');
    _histAdd('supabase_operation_latency_ms{operation="$operation",table="$table"}', responseTimeMs.toDouble());

    if (result == 'error') {
      _inc('supabase_errors_total{operation="$operation",table="$table"}');
    }

    _push();
  }

  void recordRequest({
    required String model,
    required String callType,
    required String result,
    required int responseTimeMs,
    int tokensPrompt = 0,
    int tokensCompletion = 0,
    String? errorCategory,
    int retryAttempt = 1,
  }) {
    _inc('openai_requests_total{call_type="$callType",model="$model",result="$result"}');
    _histAdd('openai_response_latency_ms{call_type="$callType",model="$model"}', responseTimeMs.toDouble());

    if (tokensPrompt > 0) {
      _inc('openai_tokens_total{call_type="$callType",model="$model",token_type="prompt"}', by: tokensPrompt);
    }
    if (tokensCompletion > 0) {
      _inc('openai_tokens_total{call_type="$callType",model="$model",token_type="completion"}', by: tokensCompletion);
    }
    if (result == 'error' && errorCategory != null) {
      _inc('openai_errors_total{call_type="$callType",error_category="$errorCategory",model="$model"}');
    }
    if (retryAttempt > 1) {
      _inc('openai_retries_total{call_type="$callType",model="$model"}');
    }

    _push();
  }

  void _inc(String key, {int by = 1}) {
    _counters[key] = (_counters[key] ?? 0) + by;
  }

  void _histAdd(String key, double value) {
    _histograms[key] ??= _HistogramAcc();
    _histograms[key]!.add(value);
  }

  void _push() {
    _buildAndSend().catchError((e) {
      if (kDebugMode) debugPrint('[MetricsService] Push failed: $e');
    });
  }

  Future<void> _buildAndSend() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final series = <_TimeSeries>[];

    _counters.forEach((labelSet, value) {
      final labels = _parseLabels(labelSet);
      series.add(_TimeSeries(labels: labels, sample: _Sample(timestampMs: now, value: value.toDouble())));
    });

    _histograms.forEach((baseKey, acc) {
      final baseLabels = _parseLabels(baseKey);
      for (final bound in _latencyBuckets) {
        final count = acc.buckets.entries
            .where((e) => e.key <= bound)
            .fold<int>(0, (sum, e) => sum + e.value);
        series.add(_TimeSeries(
          labels: {...baseLabels, 'le': bound == double.infinity ? '+Inf' : bound.toString()},
          sample: _Sample(timestampMs: now, value: count.toDouble()),
        ));
      }
      series.add(_TimeSeries(
        labels: {...baseLabels, 'le': '+Inf'},
        sample: _Sample(timestampMs: now, value: acc.count.toDouble()),
      ));
      series.add(_TimeSeries(
        labels: {...baseLabels, '__name__': '${_parseName(baseKey)}_count'},
        sample: _Sample(timestampMs: now, value: acc.count.toDouble()),
      ));
      series.add(_TimeSeries(
        labels: {...baseLabels, '__name__': '${_parseName(baseKey)}_sum'},
        sample: _Sample(timestampMs: now, value: acc.sum),
      ));
    });

    if (series.isEmpty) return;

    final bytes = _encodeWriteRequest(series);
    final compressed = _snappyCompress(bytes);

    await ApiClient.instance.postRaw(
      '/api/mobile/telemetry/metrics',
      bytes: compressed,
      contentType: 'application/x-protobuf',
      contentEncoding: 'snappy',
    );
  }

  // ---------------------------------------------------------------------------
  // Label parsing helpers
  // ---------------------------------------------------------------------------

  static String _parseName(String labelSet) {
    final idx = labelSet.indexOf('{');
    return idx == -1 ? labelSet : labelSet.substring(0, idx);
  }

  static Map<String, String> _parseLabels(String labelSet) {
    final name = _parseName(labelSet);
    final labels = <String, String>{'__name__': name};
    final start = labelSet.indexOf('{');
    final end = labelSet.lastIndexOf('}');
    if (start == -1 || end == -1) return labels;

    final inner = labelSet.substring(start + 1, end);
    for (final pair in inner.split(',')) {
      final eq = pair.indexOf('=');
      if (eq == -1) continue;
      final key = pair.substring(0, eq).trim();
      var value = pair.substring(eq + 1).trim();
      if (value.startsWith('"') && value.endsWith('"')) {
        value = value.substring(1, value.length - 1);
      }
      labels[key] = value;
    }
    return labels;
  }

  // ---------------------------------------------------------------------------
  // Minimal Protobuf + Snappy encoding
  // (same logic as original metrics_service.dart)
  // ---------------------------------------------------------------------------

  static List<int> _encodeWriteRequest(List<_TimeSeries> series) {
    final buf = <int>[];
    for (final ts in series) {
      final tsBuf = _encodeTimeSeries(ts);
      buf.addAll(_encodeField(1, tsBuf));
    }
    return buf;
  }

  static List<int> _encodeTimeSeries(_TimeSeries ts) {
    final buf = <int>[];
    for (final entry in ts.labels.entries) {
      final lBuf = _encodeLabel(entry.key, entry.value);
      buf.addAll(_encodeField(1, lBuf));
    }
    final sBuf = _encodeSample(ts.sample);
    buf.addAll(_encodeField(2, sBuf));
    return buf;
  }

  static List<int> _encodeLabel(String name, String value) {
    final buf = <int>[];
    final nameBytes = utf8.encode(name);
    buf.addAll(_encodeField(1, nameBytes));
    final valueBytes = utf8.encode(value);
    buf.addAll(_encodeField(2, valueBytes));
    return buf;
  }

  static List<int> _encodeSample(_Sample s) {
    final buf = <int>[];
    final valueBytes = _encodeDouble(s.value);
    buf.addAll([0x09]); // field 1, wire type 1 (64-bit)
    buf.addAll(valueBytes);
    final tsBytes = _encodeVarint(s.timestampMs);
    buf.addAll([0x10]); // field 2, wire type 0 (varint)
    buf.addAll(tsBytes);
    return buf;
  }

  static List<int> _encodeField(int fieldNum, List<int> data) {
    final tag = (fieldNum << 3) | 2; // wire type 2 = length-delimited
    return [..._encodeVarint(tag), ..._encodeVarint(data.length), ...data];
  }

  static List<int> _encodeVarint(int value) {
    final result = <int>[];
    while (value > 0x7F) {
      result.add((value & 0x7F) | 0x80);
      value >>= 7;
    }
    result.add(value & 0x7F);
    return result;
  }

  static List<int> _encodeDouble(double value) {
    final bd = ByteData(8);
    bd.setFloat64(0, value, Endian.little);
    return bd.buffer.asUint8List().toList();
  }

  // Minimal raw-snappy framing (no external package)
  static List<int> _snappyCompress(List<int> input) {
    // If data is small, return uncompressed in snappy literal block
    // Prometheus accepts uncompressed snappy blocks (literal copies)
    final out = <int>[];
    // Stream identifier chunk
    out.addAll([0xff, 0x06, 0x00, 0x00, 0x73, 0x4e, 0x61, 0x50, 0x70, 0x59]);

    // Encode as literal (uncompressed chunk type = 0x01)
    const chunkType = 0x01;
    // masked CRC32C (compute 0 for simplicity — some endpoints accept it)
    const crcPlaceholder = 0x00000000;
    final dataLen = input.length + 4; // 4 bytes for CRC
    out.add(chunkType);
    out.add(dataLen & 0xFF);
    out.add((dataLen >> 8) & 0xFF);
    out.add((dataLen >> 16) & 0xFF);
    // CRC32C (4 bytes, little-endian)
    out.add(crcPlaceholder & 0xFF);
    out.add((crcPlaceholder >> 8) & 0xFF);
    out.add((crcPlaceholder >> 16) & 0xFF);
    out.add((crcPlaceholder >> 24) & 0xFF);
    out.addAll(input);

    return out;
  }
}

class _HistogramAcc {
  final Map<double, int> buckets = {};
  double sum = 0;
  int count = 0;

  void add(double value) {
    sum += value;
    count++;
    for (final bound in MetricsService._latencyBuckets) {
      if (value <= bound) {
        buckets[bound] = (buckets[bound] ?? 0) + 1;
      }
    }
  }
}

class _TimeSeries {
  final Map<String, String> labels;
  final _Sample sample;
  _TimeSeries({required this.labels, required this.sample});
}

class _Sample {
  final int timestampMs;
  final double value;
  _Sample({required this.timestampMs, required this.value});
}
