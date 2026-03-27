import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../utils/environment_config.dart';

class LokiService {
  static final LokiService instance = LokiService._();
  LokiService._();

  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 5),
    receiveTimeout: const Duration(seconds: 5),
  ));

  void logOpenAISuccess({
    required String callType,
    required String model,
    required int responseTimeMs,
    String? finishReason,
  }) {
    _send(
      labels: {'app': 'mychanic', 'platform': 'mobile', 'call_type': callType, 'result': 'success'},
      fields: {
        'model': model,
        'response_time_ms': responseTimeMs,
        if (finishReason != null && finishReason != 'stop') 'finish_reason': finishReason,
      },
    );
  }

  void logOpenAIError({
    required String callType,
    required String sessionId,
    required String model,
    int attemptNumber = 1,
    required int responseTimeMs,
    required String errorCategory,
    required String errorMessage,
    int? httpStatus,
    String? openaiRequestId,
    String? rateLimitRemaining,
    String? rawContent,
  }) {
    _send(
      labels: {'app': 'mychanic', 'platform': 'mobile', 'call_type': callType, 'result': 'error', 'error_category': errorCategory},
      fields: {
        'session_id': sessionId,
        'model': model,
        if (attemptNumber > 1) 'attempt_number': attemptNumber,
        'response_time_ms': responseTimeMs,
        'error_message': errorMessage,
        if (httpStatus != null) 'http_status': httpStatus,
        if (openaiRequestId != null) 'openai_request_id': openaiRequestId,
        if (rateLimitRemaining != null) 'ratelimit_remaining': rateLimitRemaining,
        if (rawContent != null) 'raw_content': rawContent,
      },
    );
  }

  void logSupabaseSuccess({
    required String operation,
    required String table,
    required int responseTimeMs,
  }) {
    _send(
      labels: {'app': 'mychanic', 'platform': 'mobile', 'service': 'supabase', 'result': 'success', 'operation': operation},
      fields: {
        'table': table,
        'response_time_ms': responseTimeMs,
      },
    );
  }

  void logSupabaseError({
    required String operation,
    required String table,
    required int responseTimeMs,
    required String errorMessage,
    String? sessionId,
  }) {
    _send(
      labels: {'app': 'mychanic', 'platform': 'mobile', 'service': 'supabase', 'result': 'error', 'operation': operation},
      fields: {
        'table': table,
        'response_time_ms': responseTimeMs,
        'error_message': errorMessage,
        if (sessionId != null) 'session_id': sessionId,
      },
    );
  }

  void logVinExtraction({
    required String result,
    required int imageSizeBytes,
    required int responseTimeMs,
    String? rawModelOutput,
    String? errorMessage,
  }) {
    _send(
      labels: {'app': 'mychanic', 'platform': 'mobile', 'call_type': 'vin_vision', 'result': result},
      fields: {
        'image_size_bytes': imageSizeBytes,
        'response_time_ms': responseTimeMs,
        if (rawModelOutput != null) 'raw_model_output': rawModelOutput,
        if (errorMessage != null) 'error_message': errorMessage,
      },
    );
  }

  void _send({required Map<String, String> labels, required Map<String, dynamic> fields}) {
    _doSend(labels: {...labels, 'environment': EnvironmentConfig.environment}, fields: fields).catchError((e) {
      debugPrint('[LokiService] Failed to send log: $e');
    });
  }

  Future<void> _doSend({required Map<String, String> labels, required Map<String, dynamic> fields}) async {
    final timestampNs = DateTime.now().microsecondsSinceEpoch * 1000;

    final body = {
      'streams': [
        {
          'stream': labels,
          'values': [
            [timestampNs.toString(), jsonEncode(fields)],
          ],
        }
      ],
    };

    final credentials = base64Encode(
      utf8.encode('${EnvironmentConfig.lokiUsername}:${EnvironmentConfig.lokiApiKey}'),
    );

    await _dio.post(
      '${EnvironmentConfig.lokiHost}/loki/api/v1/push',
      data: body,
      options: Options(
        headers: {
          'Authorization': 'Basic $credentials',
          'Content-Type': 'application/json',
        },
      ),
    );
  }
}
