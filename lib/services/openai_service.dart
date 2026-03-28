import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import '../models/api_response.dart';
import '../models/diagnostic_step.dart';
import '../models/vehicle.dart';
import '../utils/environment_config.dart';
import 'conversation_tracker.dart';

import 'loki_service.dart';
import 'metrics_service.dart';

class OpenAIService {
  static const String _baseUrl = 'https://api.openai.com/v1';
  static const String _model = 'gpt-4o';
  static const int _maxTokens = 2000;
  static const double _temperature = 0.3;
  
  final Dio _dio;
  final ConversationTracker _conversationTracker;

  OpenAIService({
    required ConversationTracker conversationTracker,
    Dio? dio,
  }) : _conversationTracker = conversationTracker,
        _dio = dio ?? _createDio();

  static Dio _createDio() {
    final dio = Dio();
    
    dio.options = BaseOptions(
      baseUrl: _baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 60),
      headers: {
        'Content-Type': 'application/json',
      },
    );

    // Add request interceptor for API key
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          try {
            options.headers['Authorization'] = 'Bearer ${EnvironmentConfig.openAIApiKey}';
            handler.next(options);
          } catch (e) {
            handler.reject(
              DioException(
                requestOptions: options,
                error: 'OpenAI API key not configured: $e',
                type: DioExceptionType.cancel,
              ),
            );
          }
        },
        onError: (error, handler) {
          handler.next(error);
        },
      ),
    );

    return dio;
  }

  /// Extract VIN from image using OpenAI Vision API
  Future<String?> extractVinFromImage(String imagePath) async {
    final stopwatch = Stopwatch()..start();
    int imageSizeBytes = 0;

    try {
      final imageBytes = await File(imagePath).readAsBytes();
      imageSizeBytes = imageBytes.length;
      final base64Image = base64Encode(imageBytes);

      final response = await _dio.post(
        '/chat/completions',
        data: {
          'model': 'gpt-4o-mini',
          'messages': [
            {
              'role': 'user',
              'content': [
                {
                  'type': 'text',
                  'text': 'Find and extract the VIN (Vehicle Identification Number) from this image. The VIN is a 17-character code made of uppercase letters (A-Z, excluding I, O, Q) and numbers (0-9). It may appear on a sticker, plate, or label. Return ONLY the 17-character VIN with no spaces or extra text. If you cannot find it, return "NONE".'
                },
                {
                  'type': 'image_url',
                  'image_url': {
                    'url': 'data:image/jpeg;base64,$base64Image',
                    'detail': 'auto'
                  }
                }
              ]
            }
          ],
          'max_tokens': 50,
          'temperature': 0.0,
        },
      );

      stopwatch.stop();
      final content = response.data['choices'][0]['message']['content'] as String;

      final cleanedVin = content
          .trim()
          .toUpperCase()
          .replaceAll(RegExp(r'[\s\-_]'), '');

      if (cleanedVin == 'NONE' || cleanedVin.isEmpty) {
        LokiService.instance.logVinExtraction(
          result: 'none_response',
          imageSizeBytes: imageSizeBytes,
          responseTimeMs: stopwatch.elapsedMilliseconds,
          rawModelOutput: content,
        );
        return null;
      }

      final vinPattern = RegExp(r'[A-HJ-NPR-Z0-9]{17}');
      final match = vinPattern.firstMatch(cleanedVin);

      if (match != null) {
        LokiService.instance.logVinExtraction(
          result: 'success',
          imageSizeBytes: imageSizeBytes,
          responseTimeMs: stopwatch.elapsedMilliseconds,
        );
        return match.group(0)!;
      }

      LokiService.instance.logVinExtraction(
        result: 'no_match',
        imageSizeBytes: imageSizeBytes,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        rawModelOutput: content,
      );
      return null;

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

  /// Generate diagnostic steps from DTC codes and symptoms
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
      final prompt = _buildPrompt(request);

      final response = await _callOpenAI(prompt);
      stopwatch.stop();

      final parsedResponse = _parseResponse(response.data);
      final usage = response.data['usage'] as Map<String, dynamic>?;
      final tokensPrompt = (usage?['prompt_tokens'] as int?) ?? 0;
      final tokensCompletion = (usage?['completion_tokens'] as int?) ?? 0;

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

      // Track conversation data
      final conversationData = await _conversationTracker.trackConversation(
        sessionId: sessionId,
        request: request,
        aiResponse: response.data,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        tokensUsed: tokensPrompt + tokensCompletion,
      );

      return OpenAIResponse.success(
        steps: parsedResponse['steps'],
        dtcExplanations: parsedResponse['explanations'],
        conversationData: conversationData,
        tokensUsed: tokensPrompt + tokensCompletion,
        responseTimeMs: stopwatch.elapsedMilliseconds,
      );

    } catch (e) {
      stopwatch.stop();

      final errorMessage = _extractErrorMessage(e);
      final errorDetails = _extractErrorDetails(e);
      final isParsError = e is! DioException;

      LokiService.instance.logOpenAIError(
        callType: 'diagnostic',
        sessionId: sessionId,
        model: _model,
        attemptNumber: attemptNumber,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: errorDetails['error_category'] as String,
        errorMessage: errorMessage,
        httpStatus: errorDetails['http_status'] as int?,
        openaiRequestId: errorDetails['openai_request_id'] as String?,
        rateLimitRemaining: errorDetails['ratelimit_remaining'] as String?,
        rawContent: isParsError ? e.toString() : null,
      );
      MetricsService.instance.recordRequest(
        model: _model,
        callType: 'diagnostic',
        result: 'error',
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: errorDetails['error_category'] as String,
        retryAttempt: attemptNumber,
      );

      // Track failed conversation
      final conversationData = await _conversationTracker.trackConversation(
        sessionId: sessionId,
        request: request,
        aiResponse: {},
        responseTimeMs: stopwatch.elapsedMilliseconds,
        tokensUsed: 0,
        errorMessage: errorMessage,
      );

      return OpenAIResponse.error(
        error: errorMessage,
        conversationData: conversationData,
        responseTimeMs: stopwatch.elapsedMilliseconds,
      );
    }
  }

  /// Build the prompt for OpenAI
  String _buildPrompt(OpenAIRequest request) {
    final vehicleInfo = request.hasVehicleInfo 
        ? request.vehicleInfo 
        : 'Vehicle information not available';

    // Build dynamic prompt based on available data
    final dtcSection = request.dtcCodes.isNotEmpty
        ? 'DTC Codes: ${request.dtcCodesText}'
        : 'No DTC codes provided - diagnosis based on symptoms only';
        
    return '''
You are an expert automotive diagnostic assistant. Analyze the provided information (DTC code and/or symptoms) to generate diagnostic steps.

Vehicle: $vehicleInfo
$dtcSection
Symptoms: ${request.symptoms}

Instructions:
1. If DTC codes are provided, explain what each means and list common causes
2. If no DTC codes are provided, analyze the symptoms and suggest possible causes
3. Provide exactly 3-4 diagnostic steps to address the issues
4. Focus on the most likely causes based on available information
5. Prioritize steps from easiest/safest to more complex
6. Keep descriptions concise and actionable

Format your response as JSON:
{
  "dtc_explanations": [
    {
      "code": "P0301",
      "meaning": "Cylinder 1 Misfire Detected",
      "common_causes": ["Faulty spark plug", "Ignition coil failure", "Fuel injector issues"],
      "severity": "moderate",
      "category": "ignition"
    }
  ],
  "diagnostic_steps": [
    {
      "title": "Visual Inspection",
      "description": "Perform a visual inspection of the engine bay looking for obvious issues",
      "expected_result": "Identify any visible damage, loose connections, or obvious problems",
      "safety_note": "Ensure engine is cool before inspection",
      "estimated_time": "5-10 minutes"
    }
  ]
}

Important: Return ONLY valid JSON. Do not include any text before or after the JSON.''';
  }

  /// Call the OpenAI API
  Future<Response> _callOpenAI(String prompt) async {
    final data = {
      'model': _model,
      'messages': [
        {
          'role': 'system',
          'content': 'You are an expert automotive diagnostic assistant. Always respond with valid JSON only.',
        },
        {
          'role': 'user',
          'content': prompt,
        },
      ],
      'max_tokens': _maxTokens,
      'temperature': _temperature,
      'response_format': {
        'type': 'json_object',
      },
    };

    return await _dio.post('/chat/completions', data: data);
  }

  /// Parse the OpenAI response
  Map<String, dynamic> _parseResponse(Map<String, dynamic> response) {
    try {
      final choices = response['choices'] as List<dynamic>?;
      if (choices == null || choices.isEmpty) {
        throw Exception('No choices in OpenAI response');
      }

      final message = choices.first['message'] as Map<String, dynamic>?;
      if (message == null) {
        throw Exception('No message in OpenAI response');
      }

      final content = message['content'] as String?;
      if (content == null || content.isEmpty) {
        throw Exception('No content in OpenAI response');
      }

      final parsedContent = jsonDecode(content) as Map<String, dynamic>;
      
      // Parse DTC explanations
      final explanationsJson = parsedContent['dtc_explanations'] as List<dynamic>? ?? [];
      final explanations = explanationsJson
          .map((exp) => DtcExplanation.fromJson(exp as Map<String, dynamic>))
          .toList();

      // Parse diagnostic steps
      final stepsJson = parsedContent['diagnostic_steps'] as List<dynamic>? ?? [];
      final steps = stepsJson
          .map((step) => DiagnosticStep.fromJson(step as Map<String, dynamic>))
          .toList();

      return {
        'explanations': explanations,
        'steps': steps,
        'raw_content': parsedContent,
      };

    } catch (e) {
      throw Exception('Failed to parse OpenAI response: $e');
    }
  }

  /// Extract loggable error details from an exception
  Map<String, dynamic> _extractErrorDetails(dynamic error) {
    if (error is DioException) {
      final httpStatus = error.response?.statusCode;
      String errorCategory;
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.receiveTimeout:
          errorCategory = 'timeout';
          break;
        case DioExceptionType.connectionError:
          errorCategory = 'network';
          break;
        case DioExceptionType.badResponse:
          if (httpStatus == 401) errorCategory = 'auth';
          else if (httpStatus == 429) errorCategory = 'rate_limit';
          else errorCategory = 'server_error';
          break;
        default:
          errorCategory = 'unknown';
      }
      return {
        'error_category': errorCategory,
        'http_status': httpStatus,
        'openai_request_id': error.response?.headers.value('x-request-id'),
        'ratelimit_remaining': error.response?.headers.value('x-ratelimit-remaining-requests'),
      };
    }
    return {'error_category': 'parse'};
  }

  /// Extract error message from exception
  String _extractErrorMessage(dynamic error) {
    if (error is DioException) {
      if (error.response != null) {
        final responseData = error.response!.data;
        if (responseData is Map<String, dynamic>) {
          final errorData = responseData['error'] as Map<String, dynamic>?;
          if (errorData != null) {
            final message = errorData['message'] as String?;
            final type = errorData['type'] as String?;
            
            if (message != null) {
              return type != null ? '$type: $message' : message;
            }
          }
        }
      }
      
      // Handle different DioException types
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
          return 'Connection timeout - please check your internet connection';
        case DioExceptionType.receiveTimeout:
          return 'Request timeout - the server took too long to respond';
        case DioExceptionType.connectionError:
          return 'Connection error - unable to reach OpenAI servers';
        case DioExceptionType.badResponse:
          final statusCode = error.response?.statusCode;
          if (statusCode == 401) {
            return 'Authentication failed - please check your OpenAI API key';
          } else if (statusCode == 429) {
            return 'Rate limit exceeded - please try again later';
          } else if (statusCode == 500) {
            return 'OpenAI server error - please try again later';
          }
          return 'HTTP error $statusCode: ${error.message}';
        case DioExceptionType.cancel:
          return 'Request was cancelled';
        default:
          return error.message ?? 'Unknown network error';
      }
    }
    
    if (error is SocketException) {
      return 'Network connection error - please check your internet connection';
    }
    
    if (error is FormatException) {
      return 'Invalid response format from OpenAI';
    }
    
    return error.toString();
  }

  /// Check if the OpenAI service is properly configured
  bool get isConfigured {
    return EnvironmentConfig.isOpenAIConfigured;
  }

  /// Get service status for debugging
  Future<ServiceStatus> getServiceStatus() async {
    try {
      if (!isConfigured) {
        return ServiceStatus(
          isAvailable: false,
          error: 'OpenAI API key not configured',
          details: {
            'configured': false,
            'api_key_present': false,
          },
        );
      }

      // Test connection with a minimal request
      final testResponse = await _dio.get('/models');
      
      return ServiceStatus(
        isAvailable: true,
        details: {
          'configured': true,
          'api_key_present': true,
          'connection_test': 'successful',
          'available_models': (testResponse.data['data'] as List<dynamic>?)?.length ?? 0,
        },
      );

    } catch (e) {
      return ServiceStatus(
        isAvailable: false,
        error: _extractErrorMessage(e),
        details: {
          'configured': isConfigured,
          'api_key_present': EnvironmentConfig.isOpenAIConfigured,
          'connection_test': 'failed',
          'error_type': e.runtimeType.toString(),
        },
      );
    }
  }

  /// Retry a failed request with exponential backoff
  Future<OpenAIResponse> retryRequest({
    required String sessionId,
    required Vehicle? vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    int maxRetries = 3,
  }) async {
    OpenAIResponse? lastResponse;
    
    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        final response = await generateDiagnosticSteps(
          sessionId: sessionId,
          vehicle: vehicle,
          dtcCodes: dtcCodes,
          symptoms: symptoms,
          attemptNumber: attempt,
        );
        
        if (response.success) {
          return response;
        }
        
        lastResponse = response;
        
        // Wait before retry with exponential backoff
        if (attempt < maxRetries) {
          final delay = Duration(seconds: attempt * 2);
          await Future.delayed(delay);
        }
        
      } catch (e) {
        if (attempt == maxRetries) {
          rethrow;
        }
        
        // Wait before retry
        final delay = Duration(seconds: attempt * 2);
        await Future.delayed(delay);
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

  Map<String, dynamic> toJson() {
    return {
      'is_available': isAvailable,
      'error': error,
      'details': details,
    };
  }
}

/// Extension to OpenAIService for chat completion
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
      final response = await _dio.post(
        '/chat/completions',
        data: {
          'model': model,
          'messages': [
            {
              'role': 'system',
              'content': 'You are an expert automotive diagnostic assistant. Provide helpful, specific guidance for mechanics.'
            },
            {
              'role': 'user', 
              'content': prompt
            }
          ],
          'temperature': temperature,
          'max_tokens': maxTokens,
        },
      );

      stopwatch.stop();
      final responseTimeMs = stopwatch.elapsedMilliseconds;

      final content = response.data['choices'][0]['message']['content'] as String;
      final usage = response.data['usage'] as Map<String, dynamic>?;
      final tokensPrompt = (usage?['prompt_tokens'] as int?) ?? 0;
      final tokensCompletion = (usage?['completion_tokens'] as int?) ?? 0;

      LokiService.instance.logOpenAISuccess(
        callType: 'chat',
        model: model,
        responseTimeMs: responseTimeMs,
      );
      MetricsService.instance.recordRequest(
        model: model,
        callType: 'chat',
        result: 'success',
        responseTimeMs: responseTimeMs,
        tokensPrompt: tokensPrompt,
        tokensCompletion: tokensCompletion,
      );

      // Track conversation for analytics with proper session data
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
        responseTimeMs: responseTimeMs,
        tokensUsed: tokensPrompt + tokensCompletion,
      );

      return content;
    } catch (e) {
      stopwatch.stop();

      final errorDetails = _extractErrorDetails(e);
      LokiService.instance.logOpenAIError(
        callType: 'chat',
        sessionId: sessionId,
        model: model,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: errorDetails['error_category'] as String,
        errorMessage: e.toString(),
        httpStatus: errorDetails['http_status'] as int?,
        openaiRequestId: errorDetails['openai_request_id'] as String?,
        rateLimitRemaining: errorDetails['ratelimit_remaining'] as String?,
      );
      MetricsService.instance.recordRequest(
        model: model,
        callType: 'chat',
        result: 'error',
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: errorDetails['error_category'] as String,
      );

      final errorRequest = OpenAIRequest(
        sessionId: sessionId,
        dtcCodes: [],
        symptoms: 'Chat conversation (error)',
        timestamp: DateTime.now(),
      );

      await _conversationTracker.trackConversation(
        sessionId: sessionId,
        request: errorRequest,
        aiResponse: {'error': e.toString()},
        responseTimeMs: stopwatch.elapsedMilliseconds,
        tokensUsed: 0,
        errorMessage: e.toString(),
      );
      rethrow;
    }
  }
}
