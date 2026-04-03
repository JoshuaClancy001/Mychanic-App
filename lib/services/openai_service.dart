import 'dart:convert';
import 'dart:io';
import '../models/api_response.dart';
import '../models/diagnostic_step.dart';
import '../models/vehicle.dart';
import 'api_client.dart';
import 'conversation_tracker.dart';
import 'loki_service.dart';
import 'metrics_service.dart';

class OpenAIService {
  static const String _model = 'gpt-4o';

  final ConversationTracker _conversationTracker;

  OpenAIService({required ConversationTracker conversationTracker})
      : _conversationTracker = conversationTracker;

  /// Extract VIN from image — proxied through /api/mobile/ai/vin
  Future<String?> extractVinFromImage(String imagePath) async {
    final stopwatch = Stopwatch()..start();
    int imageSizeBytes = 0;

    try {
      final imageBytes = await File(imagePath).readAsBytes();
      imageSizeBytes = imageBytes.length;
      final base64Image = base64Encode(imageBytes);

      final data = await ApiClient.instance.post(
        '/api/mobile/ai/vin',
        body: {'imageBase64': base64Image},
      );

      stopwatch.stop();
      final vin = data['vin'] as String?;

      LokiService.instance.logVinExtraction(
        result: vin != null ? 'success' : 'no_match',
        imageSizeBytes: imageSizeBytes,
        responseTimeMs: stopwatch.elapsedMilliseconds,
      );

      return vin;
    } catch (e) {
      stopwatch.stop();
      LokiService.instance.logVinExtraction(
        result: 'error',
        imageSizeBytes: imageSizeBytes,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorMessage: e.toString(),
      );
      return null;
    }
  }

  /// Generate diagnostic steps — proxied through /api/mobile/ai/diagnostic-steps
  Future<OpenAIResponse> generateDiagnosticSteps({
    required String sessionId,
    required Vehicle? vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    int attemptNumber = 1,
  }) async {
    final stopwatch = Stopwatch()..start();

    final request = OpenAIRequest(
      sessionId: sessionId,
      vin: vehicle?.vin,
      vehicleYear: vehicle?.year,
      vehicleMake: vehicle?.make,
      vehicleModel: vehicle?.model,
      dtcCodes: dtcCodes,
      symptoms: symptoms,
      timestamp: DateTime.now(),
    );

    try {
      final data = await ApiClient.instance.post(
        '/api/mobile/ai/diagnostic-steps',
        body: {
          'sessionId': sessionId,
          'vehicle': vehicle != null
              ? {'vin': vehicle.vin, 'year': vehicle.year, 'make': vehicle.make, 'model': vehicle.model}
              : null,
          'dtcCodes': dtcCodes,
          'symptoms': symptoms,
        },
      );

      stopwatch.stop();

      final usage = data['usage'] as Map<String, dynamic>?;
      final tokensPrompt = (usage?['prompt_tokens'] as int?) ?? 0;
      final tokensCompletion = (usage?['completion_tokens'] as int?) ?? 0;

      final explanationsJson = data['dtcExplanations'] as List<dynamic>? ?? [];
      final explanations = explanationsJson
          .map((exp) => DtcExplanation.fromJson(exp as Map<String, dynamic>))
          .toList();

      final stepsJson = data['diagnosticSteps'] as List<dynamic>? ?? [];
      final steps = stepsJson
          .map((step) => DiagnosticStep.fromJson(step as Map<String, dynamic>))
          .toList();

      LokiService.instance.logOpenAISuccess(
        callType: 'diagnostic',
        model: _model,
        responseTimeMs: stopwatch.elapsedMilliseconds,
      );
      MetricsService.instance.recordRequest(
        model: _model,
        callType: 'diagnostic',
        result: 'success',
        responseTimeMs: stopwatch.elapsedMilliseconds,
        tokensPrompt: tokensPrompt,
        tokensCompletion: tokensCompletion,
        retryAttempt: attemptNumber,
      );

      final conversationData = await _conversationTracker.trackConversation(
        sessionId: sessionId,
        request: request,
        aiResponse: data,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        tokensUsed: tokensPrompt + tokensCompletion,
      );

      return OpenAIResponse.success(
        steps: steps,
        dtcExplanations: explanations,
        conversationData: conversationData,
        tokensUsed: tokensPrompt + tokensCompletion,
        responseTimeMs: stopwatch.elapsedMilliseconds,
      );
    } catch (e) {
      stopwatch.stop();

      LokiService.instance.logOpenAIError(
        callType: 'diagnostic',
        sessionId: sessionId,
        model: _model,
        attemptNumber: attemptNumber,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: 'api_proxy',
        errorMessage: e.toString(),
      );
      MetricsService.instance.recordRequest(
        model: _model,
        callType: 'diagnostic',
        result: 'error',
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: 'api_proxy',
        retryAttempt: attemptNumber,
      );

      final conversationData = await _conversationTracker.trackConversation(
        sessionId: sessionId,
        request: request,
        aiResponse: {},
        responseTimeMs: stopwatch.elapsedMilliseconds,
        tokensUsed: 0,
        errorMessage: e.toString(),
      );

      return OpenAIResponse.error(
        error: e.toString(),
        conversationData: conversationData,
        responseTimeMs: stopwatch.elapsedMilliseconds,
      );
    }
  }

  bool get isConfigured => ApiClient.instance.hasToken;

  Future<OpenAIResponse> retryRequest({
    required String sessionId,
    required Vehicle? vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    int maxRetries = 3,
  }) async {
    OpenAIResponse? lastResponse;

    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      final response = await generateDiagnosticSteps(
        sessionId: sessionId,
        vehicle: vehicle,
        dtcCodes: dtcCodes,
        symptoms: symptoms,
        attemptNumber: attempt,
      );

      if (response.success) return response;
      lastResponse = response;

      if (attempt < maxRetries) {
        await Future.delayed(Duration(seconds: attempt * 2));
      }
    }

    return lastResponse ?? OpenAIResponse.error(
      error: 'All retry attempts failed',
      conversationData: await _conversationTracker.trackConversation(
        sessionId: sessionId,
        request: OpenAIRequest(
          sessionId: sessionId,
          dtcCodes: dtcCodes,
          symptoms: symptoms,
          timestamp: DateTime.now(),
        ),
        aiResponse: {},
        responseTimeMs: 0,
        tokensUsed: 0,
        errorMessage: 'All retry attempts failed',
      ),
    );
  }
}

class ServiceStatus {
  final bool isAvailable;
  final String? error;
  final Map<String, dynamic> details;

  const ServiceStatus({
    required this.isAvailable,
    this.error,
    required this.details,
  });

  Map<String, dynamic> toJson() => {
    'is_available': isAvailable,
    'error': error,
    'details': details,
  };
}

/// Extension for chat completion
extension ChatCompletion on OpenAIService {
  Future<String> getChatCompletion({
    required String prompt,
    required String sessionId,
    Vehicle? vehicle,
    List<String> dtcCodes = const [],
    String symptoms = '',
    String model = 'gpt-4o',
    double temperature = 0.7,
    int maxTokens = 500,
  }) async {
    final stopwatch = Stopwatch()..start();

    try {
      final data = await ApiClient.instance.post(
        '/api/mobile/ai/chat',
        body: {
          'messages': [
            {
              'role': 'system',
              'content': 'You are an expert automotive diagnostic assistant. Provide helpful, specific guidance for mechanics.',
            },
            {'role': 'user', 'content': prompt},
          ],
          'model': model,
          'temperature': temperature,
          'maxTokens': maxTokens,
        },
      );

      stopwatch.stop();
      final content = data['content'] as String;
      final usage = data['usage'] as Map<String, dynamic>?;
      final tokensPrompt = (usage?['prompt_tokens'] as int?) ?? 0;
      final tokensCompletion = (usage?['completion_tokens'] as int?) ?? 0;

      LokiService.instance.logOpenAISuccess(
        callType: 'chat',
        model: model,
        responseTimeMs: stopwatch.elapsedMilliseconds,
      );
      MetricsService.instance.recordRequest(
        model: model,
        callType: 'chat',
        result: 'success',
        responseTimeMs: stopwatch.elapsedMilliseconds,
        tokensPrompt: tokensPrompt,
        tokensCompletion: tokensCompletion,
      );

      final request = OpenAIRequest(
        sessionId: sessionId,
        vin: vehicle?.vin,
        vehicleYear: vehicle?.year,
        vehicleMake: vehicle?.make,
        vehicleModel: vehicle?.model,
        dtcCodes: dtcCodes,
        symptoms: symptoms.isNotEmpty ? symptoms : 'Chat conversation',
        timestamp: DateTime.now(),
      );

      await _conversationTracker.trackConversation(
        sessionId: sessionId,
        request: request,
        aiResponse: {'content': content},
        responseTimeMs: stopwatch.elapsedMilliseconds,
        tokensUsed: tokensPrompt + tokensCompletion,
      );

      return content;
    } catch (e) {
      stopwatch.stop();

      LokiService.instance.logOpenAIError(
        callType: 'chat',
        sessionId: sessionId,
        model: model,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: 'api_proxy',
        errorMessage: e.toString(),
      );
      MetricsService.instance.recordRequest(
        model: model,
        callType: 'chat',
        result: 'error',
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: 'api_proxy',
      );

      rethrow;
    }
  }
}
