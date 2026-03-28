import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../utils/environment_config.dart';

/// Pushes OpenAI API metrics to Grafana Cloud Mimir (or any Prometheus-compatible
/// remote-write endpoint) using the Prometheus remote write protocol
/// (protobuf + raw-snappy, no extra packages required).
///
/// Five signals:
///   1. openai_requests_total      — counter, by model/call_type/result
///   2. openai_response_latency_ms — histogram, by model/call_type
///   3. openai_tokens_total        — counter, by model/call_type/token_type
///   4. openai_errors_total        — counter, by model/call_type/error_category
///   5. openai_retries_total       — counter, by model/call_type
///
/// Counters are cumulative in-memory for the app's lifetime (correct Prometheus
/// semantics; Grafana handles resets via increase()).
///
/// Configure via dart-define:
///   PROMETHEUS_REMOTE_WRITE_URL  — e.g. https://prometheus-prod-XX.grafana.net/api/prom/push
///   PROMETHEUS_USERNAME          — Grafana Cloud instance ID
///   PROMETHEUS_PASSWORD          — Grafana Cloud API key (MetricsPublisher role)
class MetricsService {
  static final MetricsService instance = MetricsService._();
  MetricsService._();

  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 5),
    receiveTimeout: const Duration(seconds: 5),
  ));

  static const List<double> _latencyBuckets = [
    100, 250, 500, 1000, 2500, 5000, 10000, 30000, 60000,
  ];

  // Cumulative counter state: "metric_name{k="v",...}" → total
  final Map<String, int> _counters = {};
  // Histogram state: "metric_name{k="v",...}" → accumulator
  final Map<String, _HistogramAcc> _histograms = {};

  /// Record a completed Supabase operation and push metrics fire-and-forget.
  ///
  /// Metrics emitted:
  ///   supabase_operations_total     — counter, by operation/table/result
  ///   supabase_operation_latency_ms — histogram, by operation/table
  ///   supabase_errors_total         — counter, by operation/table (seeded to 0)
  void recordOperation({
    required String operation,
    required String table,
    required String result, // 'success' | 'error'
    required int responseTimeMs,
  }) {
    _inc('supabase_operations_total{operation="$operation",result="$result",table="$table"}');

    _histAdd('supabase_operation_latency_ms{operation="$operation",table="$table"}',
        responseTimeMs.toDouble());

    // Seed error counter to 0 so it always appears in Grafana
    _counters.putIfAbsent(
        'supabase_errors_total{operation="$operation",table="$table"}', () => 0);
    if (result == 'error') {
      _inc('supabase_errors_total{operation="$operation",table="$table"}');
    }

    _push().catchError((Object e) {
      debugPrint('[MetricsService] remote-write failed: $e');
    });
  }

  /// Record a completed OpenAI API call and push metrics fire-and-forget.
  /// [retryAttempt] is 1-based; > 1 increments openai_retries_total.
  void recordRequest({
    required String model,
    required String callType,
    required String result, // 'success' | 'error'
    required int responseTimeMs,
    int tokensPrompt = 0,
    int tokensCompletion = 0,
    String? errorCategory,
    int retryAttempt = 1,
  }) {
    // 1. Request rate
    _inc('openai_requests_total{call_type="$callType",model="$model",result="$result"}');

    // 2. Response latency
    _histAdd('openai_response_latency_ms{call_type="$callType",model="$model"}',
        responseTimeMs.toDouble());

    // 3. Token consumption
    if (tokensPrompt > 0) {
      _inc('openai_tokens_total{call_type="$callType",model="$model",token_type="prompt"}',
          tokensPrompt);
    }
    if (tokensCompletion > 0) {
      _inc('openai_tokens_total{call_type="$callType",model="$model",token_type="completion"}',
          tokensCompletion);
    }

    // 4. Error rate — seed to 0 on first request so the series always exists in Grafana
    _counters.putIfAbsent('openai_errors_total{call_type="$callType",model="$model"}', () => 0);
    if (result == 'error' && errorCategory != null) {
      _inc('openai_errors_total{call_type="$callType",model="$model"}');
      _inc('openai_errors_total{call_type="$callType",error_category="$errorCategory",model="$model"}');
    }

    // 5. Retry count — same seeding pattern
    _counters.putIfAbsent('openai_retries_total{call_type="$callType",model="$model"}', () => 0);
    if (retryAttempt > 1) {
      _inc('openai_retries_total{call_type="$callType",model="$model"}');
    }

    _push().catchError((Object e) {
      debugPrint('[MetricsService] remote-write failed: $e');
    });
  }

  void _inc(String key, [int delta = 1]) =>
      _counters[key] = (_counters[key] ?? 0) + delta;

  void _histAdd(String key, double value) {
    _histograms.putIfAbsent(key, () => _HistogramAcc(_latencyBuckets));
    _histograms[key]!.observe(value);
  }

  // ---------------------------------------------------------------------------
  // Remote write
  // ---------------------------------------------------------------------------

  Future<void> _push() async {
    if (!EnvironmentConfig.isMetricsConfigured) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final series = <_TimeSeries>[];

    for (final entry in _counters.entries) {
      final (name, labels) = _parseKey(entry.key);
      series.add(_TimeSeries(
        labels: _sorted([_Label('__name__', name), ...labels]),
        samples: [_Sample(entry.value.toDouble(), now)],
      ));
    }

    for (final entry in _histograms.entries) {
      final (name, labels) = _parseKey(entry.key);
      final acc = entry.value;

      for (int i = 0; i < _latencyBuckets.length; i++) {
        final le = _fmtDouble(_latencyBuckets[i]);
        series.add(_TimeSeries(
          labels: _sorted([_Label('__name__', '${name}_bucket'), ...labels, _Label('le', le)]),
          samples: [_Sample(acc.cumulativeBucketCount(i).toDouble(), now)],
        ));
      }
      series.add(_TimeSeries(
        labels: _sorted([_Label('__name__', '${name}_bucket'), ...labels, _Label('le', '+Inf')]),
        samples: [_Sample(acc.count.toDouble(), now)],
      ));
      series.add(_TimeSeries(
        labels: _sorted([_Label('__name__', '${name}_sum'), ...labels]),
        samples: [_Sample(acc.sum, now)],
      ));
      series.add(_TimeSeries(
        labels: _sorted([_Label('__name__', '${name}_count'), ...labels]),
        samples: [_Sample(acc.count.toDouble(), now)],
      ));
    }

    if (series.isEmpty) return;

    final proto = _encodeWriteRequest(series);
    final compressed = _snappyEncode(proto);

    final username = EnvironmentConfig.prometheusUsername;
    final password = EnvironmentConfig.prometheusPassword;

    await _dio.post(
      EnvironmentConfig.prometheusRemoteWriteUrl,
      data: Stream.fromIterable([compressed]),
      options: Options(
        headers: {
          'Content-Type': 'application/x-protobuf',
          'Content-Encoding': 'snappy',
          'X-Prometheus-Remote-Write-Version': '0.1.0',
          if (username.isNotEmpty)
            'Authorization':
                'Basic ${base64Encode(utf8.encode('$username:$password'))}',
        },
        // Dio needs the raw length since we're streaming bytes
        contentType: 'application/x-protobuf',
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Key parsing  "metric_name{k="v",...}"  →  (name, [Label,...])
  // ---------------------------------------------------------------------------

  (String, List<_Label>) _parseKey(String key) {
    final brace = key.indexOf('{');
    if (brace < 0) return (key, []);
    final name = key.substring(0, brace);
    final inner = key.substring(brace + 1, key.length - 1);
    final labels = <_Label>[];
    for (final part in inner.split(',')) {
      final eq = part.indexOf('=');
      if (eq < 0) continue;
      final k = part.substring(0, eq);
      final v = part.substring(eq + 2, part.length - 1); // strip surrounding quotes
      labels.add(_Label(k, v));
    }
    return (name, labels);
  }

  List<_Label> _sorted(List<_Label> labels) =>
      labels..sort((a, b) => a.name.compareTo(b.name));

  String _fmtDouble(double v) =>
      v == v.truncateToDouble() ? v.toInt().toString() : v.toString();

  // ---------------------------------------------------------------------------
  // Protobuf encoding (WriteRequest / TimeSeries / Label / Sample)
  // ---------------------------------------------------------------------------
  //
  // proto schema (prometheus/prometheus prompb):
  //   WriteRequest  { repeated TimeSeries timeseries = 1; }
  //   TimeSeries    { repeated Label labels = 1; repeated Sample samples = 2; }
  //   Label         { string name = 1; string value = 2; }
  //   Sample        { double value = 1; int64 timestamp = 2; }

  Uint8List _encodeWriteRequest(List<_TimeSeries> series) {
    final buf = BytesBuilder();
    for (final ts in series) {
      _appendLengthDelimited(buf, 1, _encodeTimeSeries(ts));
    }
    return buf.toBytes();
  }

  Uint8List _encodeTimeSeries(_TimeSeries ts) {
    final buf = BytesBuilder();
    for (final lbl in ts.labels) {
      _appendLengthDelimited(buf, 1, _encodeLabel(lbl));
    }
    for (final s in ts.samples) {
      _appendLengthDelimited(buf, 2, _encodeSample(s));
    }
    return buf.toBytes();
  }

  Uint8List _encodeLabel(_Label lbl) {
    final buf = BytesBuilder();
    _appendString(buf, 1, lbl.name);
    _appendString(buf, 2, lbl.value);
    return buf.toBytes();
  }

  Uint8List _encodeSample(_Sample s) {
    final buf = BytesBuilder();
    // field 1: double (wire type 1 = 64-bit fixed)
    _appendTag(buf, 1, 1);
    final dBytes = ByteData(8)..setFloat64(0, s.value, Endian.little);
    buf.add(dBytes.buffer.asUint8List());
    // field 2: int64 timestamp in ms (wire type 0 = varint)
    _appendTag(buf, 2, 0);
    _appendVarint(buf, s.timestamp);
    return buf.toBytes();
  }

  void _appendTag(BytesBuilder buf, int field, int wireType) =>
      _appendVarint(buf, (field << 3) | wireType);

  void _appendString(BytesBuilder buf, int field, String value) {
    _appendLengthDelimited(buf, field, Uint8List.fromList(utf8.encode(value)));
  }

  void _appendLengthDelimited(BytesBuilder buf, int field, Uint8List bytes) {
    _appendTag(buf, field, 2);
    _appendVarint(buf, bytes.length);
    buf.add(bytes);
  }

  void _appendVarint(BytesBuilder buf, int value) {
    while (value > 0x7F) {
      buf.addByte((value & 0x7F) | 0x80);
      value >>= 7;
    }
    buf.addByte(value & 0x7F);
  }

  // ---------------------------------------------------------------------------
  // Raw Snappy encoding (uncompressed literal blocks — valid snappy, no libs)
  // ---------------------------------------------------------------------------
  //
  // Format: varint(uncompressed_length) | repeat( tag_byte | literal_bytes )
  // Tag byte for literal of N bytes (N ≤ 60):  (N-1) << 2
  // Tag + 1 extra byte for N 61-256:           (60<<2) | (N-1 byte)
  // Tag + 2 extra bytes for N 257-65535:       (61<<2) | (N-1 as 2-byte LE)

  Uint8List _snappyEncode(Uint8List input) {
    final buf = BytesBuilder();
    _appendSnappyVarint(buf, input.length);

    int offset = 0;
    while (offset < input.length) {
      final remaining = input.length - offset;
      final chunkLen = min(60, remaining);
      buf.addByte((chunkLen - 1) << 2); // literal tag
      buf.add(input.sublist(offset, offset + chunkLen));
      offset += chunkLen;
    }

    return buf.toBytes();
  }

  // Snappy uses the same unsigned varint as protobuf.
  void _appendSnappyVarint(BytesBuilder buf, int value) =>
      _appendVarint(buf, value);
}

// ---------------------------------------------------------------------------
// Internal data classes
// ---------------------------------------------------------------------------

class _Label {
  final String name;
  final String value;
  const _Label(this.name, this.value);
}

class _Sample {
  final double value;
  final int timestamp; // milliseconds since epoch
  const _Sample(this.value, this.timestamp);
}

class _TimeSeries {
  final List<_Label> labels;
  final List<_Sample> samples;
  const _TimeSeries({required this.labels, required this.samples});
}

class _HistogramAcc {
  final List<double> bounds;
  // buckets[i] = count of observations ≤ bounds[i] (NOT cumulative yet,
  // individual bucket; cumulativeBucketCount computes the running sum).
  final List<int> _individual;
  int count = 0;
  double sum = 0;

  _HistogramAcc(this.bounds) : _individual = List.filled(bounds.length, 0);

  void observe(double value) {
    count++;
    sum += value;
    for (int i = 0; i < bounds.length; i++) {
      if (value <= bounds[i]) {
        _individual[i]++;
        break;
      }
    }
  }

  /// Returns the cumulative (≤ bound) count for bucket index [i].
  int cumulativeBucketCount(int i) {
    int cum = 0;
    for (int j = 0; j <= i; j++) cum += _individual[j];
    return cum;
  }
}
