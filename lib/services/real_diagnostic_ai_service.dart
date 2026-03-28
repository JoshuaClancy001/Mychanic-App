import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'package:mychanic/models/decision_tree/diagnosis_node.dart';
import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';
import 'package:mychanic/models/requests/ai_general_question_request.dart';
import 'package:mychanic/models/requests/follow_up_questions_request.dart';
import 'package:mychanic/models/requests/generate_diagnosis_request.dart';
import 'package:mychanic/models/requests/generate_hypothesis_request.dart';
import 'package:mychanic/models/requests/generate_pivot_hypothesis_request.dart';
import 'package:mychanic/models/requests/generate_pivot_test_request.dart';
import 'package:mychanic/models/requests/generate_test_request.dart';
import 'package:mychanic/models/requests/initial_hypotheses_request.dart';
import 'package:mychanic/models/requests/test_analysis_request.dart';
import 'package:mychanic/models/requests/tsb_request.dart';
import 'package:mychanic/models/responses/ai_general_question_response.dart';
import 'package:mychanic/models/responses/follow_up_questions_response.dart';
import 'package:mychanic/models/responses/generate_diagnosis_response.dart';
import 'package:mychanic/models/responses/generate_hypothesis_response.dart';
import 'package:mychanic/models/responses/generate_pivot_hypothesis_response.dart';
import 'package:mychanic/models/responses/generate_pivot_test_response.dart';
import 'package:mychanic/models/responses/generate_test_response.dart';
import 'package:mychanic/models/responses/initial_hypotheses_response.dart';
import 'package:mychanic/models/responses/test_analysis_response.dart';
import 'package:mychanic/models/responses/tsb_response.dart';
import 'package:mychanic/services/diagnostic_ai_service.dart';
import 'package:mychanic/services/loki_service.dart';
import 'package:mychanic/services/metrics_service.dart';
import 'package:mychanic/utils/environment_config.dart';

class RealDiagnosticAIService implements DiagnosticAIService {
  static const String _baseUrl = 'https://api.openai.com/v1/chat/completions';
  static const String _responsesUrl = 'https://api.openai.com/v1/responses';
  static const _uuid = Uuid();

  String get _apiKey => EnvironmentConfig.openAIApiKey;

  static final http.Client _client = http.Client();

  // ---------------------------------------------------------------------------
  // Core OpenAI caller
  // ---------------------------------------------------------------------------

  Future<String> _callOpenAI({
    required String systemPrompt,
    required String userPrompt,
    required String model,
    required String callType,
    String sessionId = '',
    double temperature = 0.7,
    int? maxTokens,
    List<Map<String, String>> conversationHistory = const [],
  }) async {
    final stopwatch = Stopwatch()..start();

    final body = <String, dynamic>{
      'model': model,
      'messages': [
        {'role': 'system', 'content': systemPrompt},
        for (final m in conversationHistory) m,
        {'role': 'user', 'content': userPrompt},
      ],
      'temperature': temperature,
      'response_format': {'type': 'json_object'},
      if (maxTokens != null) 'max_tokens': maxTokens,
    };

    if (kDebugMode) {
      debugPrint('[RealAI] POST $_baseUrl model=$model');
    }

    http.Response response;
    try {
      response = await _client.post(
        Uri.parse(_baseUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode(body),
      );
    } catch (e) {
      stopwatch.stop();
      LokiService.instance.logOpenAIError(
        callType: callType,
        sessionId: sessionId,
        model: model,
        attemptNumber: 1,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: 'network',
        errorMessage: e.toString(),
      );
      MetricsService.instance.recordRequest(
        model: model,
        callType: callType,
        result: 'error',
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: 'network',
      );
      rethrow;
    }

    if (response.statusCode != 200) {
      stopwatch.stop();
      final error = jsonDecode(response.body) as Map<String, dynamic>;
      final message =
          (error['error'] as Map<String, dynamic>?)?['message'] as String? ??
          response.body;
      final statusCode = response.statusCode;
      final errorCategory = statusCode == 401 ? 'auth' : statusCode == 429 ? 'rate_limit' : 'server_error';
      LokiService.instance.logOpenAIError(
        callType: callType,
        sessionId: sessionId,
        model: model,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: errorCategory,
        errorMessage: message,
        httpStatus: statusCode,
        openaiRequestId: response.headers['x-request-id'],
        rateLimitRemaining: response.headers['x-ratelimit-remaining-requests'],
      );
      MetricsService.instance.recordRequest(
        model: model,
        callType: callType,
        result: 'error',
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: errorCategory,
      );
      throw Exception('OpenAI API error $statusCode: $message');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final choice = (data['choices'] as List)[0] as Map<String, dynamic>;
    final content = choice['message']['content'] as String;
    final finishReason = choice['finish_reason'] as String? ?? 'unknown';
    final usage = data['usage'] as Map<String, dynamic>?;
    final tokensPrompt = (usage?['prompt_tokens'] as int?) ?? 0;
    final tokensCompletion = (usage?['completion_tokens'] as int?) ?? 0;

    stopwatch.stop();
    LokiService.instance.logOpenAISuccess(
      callType: callType,
      model: model,
      responseTimeMs: stopwatch.elapsedMilliseconds,
      finishReason: finishReason,
    );
    MetricsService.instance.recordRequest(
      model: model,
      callType: callType,
      result: 'success',
      responseTimeMs: stopwatch.elapsedMilliseconds,
      tokensPrompt: tokensPrompt,
      tokensCompletion: tokensCompletion,
    );

    if (kDebugMode) {
      debugPrint('[RealAI] finish_reason=$finishReason length=${content.length}');
      debugPrint('[RealAI] Response: $content');
    }

    return content;
  }

  /// Calls the OpenAI Responses API with the web_search_preview tool enabled,
  /// allowing the model to look up real, current information (e.g. TSBs).
  Future<String> _callOpenAIWithSearch({
    required String systemPrompt,
    required String userPrompt,
    required String model,
    required String callType,
    String sessionId = '',
    double temperature = 0.5,
    int? maxTokens,
  }) async {
    final stopwatch = Stopwatch()..start();

    final body = <String, dynamic>{
      'model': model,
      'tools': [
        {'type': 'web_search_preview'},
      ],
      'input': [
        {'role': 'system', 'content': systemPrompt},
        {'role': 'user', 'content': userPrompt},
      ],
      if (maxTokens != null) 'max_output_tokens': maxTokens,
    };

    if (kDebugMode) {
      debugPrint('[RealAI] POST $_responsesUrl (web search) model=$model');
    }

    http.Response response;
    try {
      response = await _client.post(
        Uri.parse(_responsesUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode(body),
      );
    } catch (e) {
      stopwatch.stop();
      LokiService.instance.logOpenAIError(
        callType: callType,
        sessionId: sessionId,
        model: model,
        attemptNumber: 1,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: 'network',
        errorMessage: e.toString(),
      );
      MetricsService.instance.recordRequest(
        model: model,
        callType: callType,
        result: 'error',
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: 'network',
      );
      rethrow;
    }

    if (response.statusCode != 200) {
      stopwatch.stop();
      final error = jsonDecode(response.body) as Map<String, dynamic>;
      final message =
          (error['error'] as Map<String, dynamic>?)?['message'] as String? ??
          response.body;
      final statusCode = response.statusCode;
      final errorCategory = statusCode == 401 ? 'auth' : statusCode == 429 ? 'rate_limit' : 'server_error';
      LokiService.instance.logOpenAIError(
        callType: callType,
        sessionId: sessionId,
        model: model,
        attemptNumber: 1,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: errorCategory,
        errorMessage: message,
        httpStatus: statusCode,
      );
      MetricsService.instance.recordRequest(
        model: model,
        callType: callType,
        result: 'error',
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: errorCategory,
      );
      throw Exception('OpenAI API error $statusCode: $message');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final output = data['output'] as List;

    for (final item in output) {
      final itemMap = item as Map<String, dynamic>;
      if (itemMap['type'] == 'message') {
        final content = itemMap['content'] as List;
        for (final c in content) {
          final cMap = c as Map<String, dynamic>;
          if (cMap['type'] == 'output_text') {
            final text = cMap['text'] as String;
            stopwatch.stop();
            // Responses API usage is at the top-level usage object
            final usage = data['usage'] as Map<String, dynamic>?;
            final tokensPrompt = (usage?['input_tokens'] as int?) ?? 0;
            final tokensCompletion = (usage?['output_tokens'] as int?) ?? 0;
            LokiService.instance.logOpenAISuccess(
              callType: callType,
              model: model,
              responseTimeMs: stopwatch.elapsedMilliseconds,
            );
            MetricsService.instance.recordRequest(
              model: model,
              callType: callType,
              result: 'success',
              responseTimeMs: stopwatch.elapsedMilliseconds,
              tokensPrompt: tokensPrompt,
              tokensCompletion: tokensCompletion,
            );
            if (kDebugMode) {
              debugPrint('[RealAI] Web search response: ${text.substring(0, text.length.clamp(0, 200))}');
            }
            return text;
          }
        }
      }
    }

    stopwatch.stop();
    LokiService.instance.logOpenAIError(
      callType: callType,
      sessionId: sessionId,
      model: model,
      attemptNumber: 1,
      responseTimeMs: stopwatch.elapsedMilliseconds,
      errorCategory: 'parse',
      errorMessage: 'No message content in OpenAI Responses API response',
    );
    MetricsService.instance.recordRequest(
      model: model,
      callType: callType,
      result: 'error',
      responseTimeMs: stopwatch.elapsedMilliseconds,
      errorCategory: 'parse',
    );
    throw Exception('No message content in OpenAI Responses API response');
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  void _logParseError({
    required String callType,
    required String sessionId,
    required String model,
    required Object error,
    required String rawContent,
  }) {
    LokiService.instance.logOpenAIError(
      callType: callType,
      sessionId: sessionId,
      model: model,
      responseTimeMs: 0,
      errorCategory: 'parse',
      errorMessage: error.toString(),
      rawContent: rawContent,
    );
  }

  Map<String, dynamic> _parseJsonObject(String content) {
    var cleaned = content.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned
          .replaceFirst(RegExp(r'^```(?:json)?\n?'), '')
          .replaceFirst(RegExp(r'\n?```\s*$'), '');
    }
    return jsonDecode(cleaned) as Map<String, dynamic>;
  }

  List<Map<String, dynamic>> _toList(dynamic value) {
    if (value is List) return value.cast<Map<String, dynamic>>();
    return [];
  }

  /// Normalises a raw hypothesis map so Hypothesis.fromJson never gets null fields.
  Map<String, dynamic> _normaliseHypothesis(Map<String, dynamic> h) => {
    'id': (h['id'] as String?)?.isNotEmpty == true ? h['id'] : _uuid.v4(),
    'name': h['name'] ?? '',
    'confidence': (h['confidence'] as num?)?.toInt() ?? 60,
    'reasoning': h['reasoning'] ?? h['description'] ?? '',
    'estimatedTimeMinutes':
        (h['estimatedTimeMinutes'] as num?)?.toInt() ?? 30,
    'difficulty': h['difficulty'] ?? 'moderate',
  };

  /// Normalises a raw TestResult map so TestResult.fromJson never gets null fields.
  Map<String, dynamic> _normaliseResult(Map<String, dynamic> r) => {
    'id': (r['id'] as String?)?.isNotEmpty == true ? r['id'] : _uuid.v4(),
    'text': r['text'] ?? '',
    'interpretation': r['interpretation'],
  };

  /// Normalises the `details` field, which the model sometimes returns as a
  /// plain string and sometimes as an array of step strings.
  String _normaliseDetails(dynamic raw) {
    if (raw == null) return '';
    if (raw is String) return raw;
    if (raw is List) {
      return raw
          .asMap()
          .entries
          .map((e) {
            final text = e.value.toString().trim();
            // Strip any existing leading numbering ("1. ", "1) ", etc.) before adding our own
            final stripped = text.replaceFirst(RegExp(r'^\d+[.)]\s*'), '');
            return '${e.key + 1}. $stripped';
          })
          .join('\n');
    }
    return raw.toString();
  }

  /// Builds a TestNode from raw API JSON, injecting the tree IDs.
  TestNode _buildTestNode({
    required Map<String, dynamic> raw,
    required String sessionId,
    required String parentId,
  }) {
    final results = _toList(raw['possibleResults'])
        .map(_normaliseResult)
        .toList();

    return TestNode.fromJson({
      'id': _uuid.v4(),
      'sessionId': sessionId,
      'parentId': parentId,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'instruction': raw['instruction'] ?? '',
      'details': _normaliseDetails(raw['details']),
      'toolsRequired': raw['toolsRequired'] ?? <dynamic>[],
      'safetyWarnings': raw['safetyWarnings'] ?? <dynamic>[],
      'estimatedTimeMinutes': (raw['estimatedTimeMinutes'] as num?)?.toInt() ?? 15,
      'possibleResults': results,
      'children': <dynamic>[],
    });
  }

  // ---------------------------------------------------------------------------
  // System-prompt suffixes for each endpoint
  // ---------------------------------------------------------------------------

  static const String _hypothesesSuffix =
      '\n\nRespond with a JSON object containing a "hypotheses" array of EXACTLY 3 items — no more, no fewer. '
      'Each element must have: id (UUID string), name, confidence (0–100 integer), '
      'reasoning (1 sentence max), estimatedTimeMinutes (integer), difficulty ("easy"|"moderate"|"complex"). '
      'Be concise — do not add any explanation outside the JSON.';

  static const String _testSuffix =
      '\n\nRespond with a JSON object with a single "test" key containing:\n'
      '{\n'
      '  "instruction": "Short imperative title (≤10 words)",\n'
      '  "details": "Step-by-step procedure, 3-5 steps max",\n'
      '  "toolsRequired": ["tool1", ...],\n'
      '  "safetyWarnings": ["warning1", ...],\n'
      '  "estimatedTimeMinutes": <integer>,\n'
      '  "possibleResults": [\n'
      '    {"id": "<uuid>", "text": "Result label", "interpretation": "What this means"}\n'
      '  ]\n'
      '}';

  static const String _analysisSuffix =
      '\n\nRespond with a JSON object:\n'
      '{\n'
      '  "decision": "continueTesting" | "readyForDiagnosis" | "pivot",\n'
      '  "reasoning": "Explanation of your analysis",\n'
      '  "confidenceAdjustment": <integer, −40 to +30>,\n'
      '  "nextStepSuggestion": "Optional next step hint"\n'
      '}\n'
      'Decision rules — read carefully:\n'
      '- "readyForDiagnosis": ONLY when results CONFIRM the CURRENT hypothesis with high confidence. The evidence must support THIS specific hypothesis, not a different one.\n'
      '- "pivot": when results CONTRADICT the current hypothesis OR point toward a DIFFERENT cause. If the test result suggests the problem is something other than the current hypothesis, always use "pivot".\n'
      '- "continueTesting": when results are inconclusive, partially supportive, or more data is needed.\n'
      'CRITICAL: Never use "readyForDiagnosis" when the evidence points away from the current hypothesis. Use "pivot" instead.';

  static const String _diagnosisSuffix =
      '\n\nRespond with a JSON object with a single "diagnosis" key containing:\n'
      '{\n'
      '  "diagnosis": "Confirmed diagnosis name",\n'
      '  "confidence": <0–100 integer>,\n'
      '  "reasoning": ["reason1", "reason2", ...],\n'
      '  "repairRecommendation": "One-paragraph repair recommendation",\n'
      '  "repairSteps": [\n'
      '    {"step": 1, "description": "Step text", "estimatedTimeMinutes": <integer>}\n'
      '  ],\n'
      '  "costEstimate": {\n'
      '    "partsMin": <number>, "partsMax": <number>,\n'
      '    "laborHours": <number>, "laborRate": <number>\n'
      '  }\n'
      '}';

  // ---------------------------------------------------------------------------
  // Interface implementations
  // ---------------------------------------------------------------------------

  @override
  Future<InitialHypothesesResponse> generateInitialHypothesesFromRequest(
    InitialHypothesesRequest request,
  ) async {
    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + _hypothesesSuffix,
      userPrompt: request.userPrompt,
      model: request.model,
      callType: 'initial_hypotheses',
      sessionId: request.sessionId,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

    try {
      final json = _parseJsonObject(content);
      final hypotheses = _toList(json['hypotheses'])
          .map(_normaliseHypothesis)
          .map(Hypothesis.fromJson)
          .toList()
        ..sort((a, b) => b.confidence.compareTo(a.confidence));

      return InitialHypothesesResponse(
        rawContent: content,
        hypotheses: hypotheses,
        generatedAt: DateTime.now().toUtc(),
      );
    } catch (e) {
      _logParseError(callType: 'initial_hypotheses', sessionId: request.sessionId, model: request.model, error: e, rawContent: content);
      rethrow;
    }
  }

  @override
  Future<FollowUpQuestionsResponse> generateFollowUpQuestionsFromRequest(
    FollowUpQuestionsRequest request,
  ) async {
    const suffix =
        '\n\nRespond with a JSON object containing a "questions" array of EXACTLY 3 items. '
        'Each element must have: question (string — a genuine question about observable state, not an instruction), '
        'options (3–4 strings describing specific observable values or conditions), answerKey (snake_case string). '
        'No explanation outside the JSON.';

    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + suffix,
      userPrompt: request.userPrompt,
      model: request.model,
      callType: 'follow_up_questions',
      sessionId: request.sessionId,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

    try {
      final json = _parseJsonObject(content);
      final questions = _toList(json['questions']).map((q) {
        return FollowUpQuestion(
          question: q['question']?.toString() ?? '',
          options: List<String>.from(q['options'] as List? ?? []),
          answerKey: q['answerKey']?.toString() ?? '',
        );
      }).toList();

      return FollowUpQuestionsResponse(
        rawContent: content,
        questions: questions,
        generatedAt: DateTime.now().toUtc(),
      );
    } catch (e) {
      _logParseError(callType: 'follow_up_questions', sessionId: request.sessionId, model: request.model, error: e, rawContent: content);
      rethrow;
    }
  }

  @override
  Future<GenerateHypothesisResponse> generateHypothesisFromRequest(
    GenerateHypothesisRequest request,
  ) async {
    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + _hypothesesSuffix,
      userPrompt: request.userPrompt,
      model: request.model,
      callType: 'hypothesis',
      sessionId: request.sessionId,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

    try {
      final json = _parseJsonObject(content);
      final hypotheses = _toList(json['hypotheses'])
          .map(_normaliseHypothesis)
          .map(Hypothesis.fromJson)
          .toList()
        ..sort((a, b) => b.confidence.compareTo(a.confidence));

      return GenerateHypothesisResponse(
        rawContent: content,
        hypotheses: hypotheses,
        generatedAt: DateTime.now().toUtc(),
      );
    } catch (e) {
      _logParseError(callType: 'hypothesis', sessionId: request.sessionId, model: request.model, error: e, rawContent: content);
      rethrow;
    }
  }

  @override
  Future<GenerateTestResponse> generateTestFromRequest(
    GenerateTestRequest request, {
    required String sessionId,
    required String parentId,
  }) async {
    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + _testSuffix,
      userPrompt: request.userPrompt,
      model: request.model,
      callType: 'test',
      sessionId: sessionId,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

    try {
      final json = _parseJsonObject(content);
      final raw = json['test'] as Map<String, dynamic>? ?? json;
      final test = _buildTestNode(
        raw: raw,
        sessionId: sessionId,
        parentId: parentId,
      );

      return GenerateTestResponse(
        test: test,
        rawContent: content,
        generatedAt: DateTime.now().toUtc(),
      );
    } catch (e) {
      _logParseError(callType: 'test', sessionId: sessionId, model: request.model, error: e, rawContent: content);
      rethrow;
    }
  }

  @override
  Future<TestAnalysisResponse> generateTestAnalysisFromRequest(
    TestAnalysisRequest request,
  ) async {
    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + _analysisSuffix,
      userPrompt: request.userPrompt,
      model: request.model,
      callType: 'test_analysis',
      sessionId: request.sessionId,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

    try {
      final json = _parseJsonObject(content);
      final decisionStr = json['decision']?.toString() ?? 'continueTesting';
      final decision = TestAnalysisDecision.values.firstWhere(
        (d) => d.toString().split('.').last == decisionStr,
        orElse: () => TestAnalysisDecision.continueTesting,
      );

      return TestAnalysisResponse(
        rawContent: content,
        generatedAt: DateTime.now().toUtc(),
        decision: decision,
        reasoning: json['reasoning']?.toString() ?? '',
        confidenceAdjustment:
            (json['confidenceAdjustment'] as num?)?.toInt() ?? 0,
        nextStepSuggestion: json['nextStepSuggestion']?.toString(),
      );
    } catch (e) {
      _logParseError(callType: 'test_analysis', sessionId: request.sessionId, model: request.model, error: e, rawContent: content);
      rethrow;
    }
  }

  @override
  Future<GeneratePivotHypothesisResponse> generatePivotHypothesisFromRequest(
    GeneratePivotHypothesisRequest request,
  ) async {
    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + _hypothesesSuffix,
      userPrompt: request.userPrompt,
      model: request.model,
      callType: 'pivot_hypothesis',
      sessionId: request.sessionId,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

    try {
      final json = _parseJsonObject(content);
      final hypotheses = _toList(json['hypotheses'])
          .map(_normaliseHypothesis)
          .map(Hypothesis.fromJson)
          .toList()
        ..sort((a, b) => b.confidence.compareTo(a.confidence));

      return GeneratePivotHypothesisResponse(
        rawContent: content,
        hypotheses: hypotheses,
        generatedAt: DateTime.now().toUtc(),
      );
    } catch (e) {
      _logParseError(callType: 'pivot_hypothesis', sessionId: request.sessionId, model: request.model, error: e, rawContent: content);
      rethrow;
    }
  }

  @override
  Future<AIGeneralQuestionResponse> generateAIGeneralQuestionAnswerFromRequest(
    AIGeneralQuestionRequest request,
  ) async {
    const suffix =
        '\n\nRespond with a JSON object: {"answer": "<concise answer, 1–3 sentences>"}';

    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + suffix,
      userPrompt: request.userPrompt,
      model: request.model,
      callType: 'general_question',
      sessionId: request.sessionId,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
      conversationHistory: request.conversationHistory,
    );

    try {
      final json = _parseJsonObject(content);

      return AIGeneralQuestionResponse(
        answer: json['answer']?.toString() ?? '',
        rawContent: content,
        generatedAt: DateTime.now().toUtc(),
      );
    } catch (e) {
      _logParseError(callType: 'general_question', sessionId: request.sessionId, model: request.model, error: e, rawContent: content);
      rethrow;
    }
  }

  @override
  Future<TSBResponse> getTechnicalServiceBulletinsFromRequest(
    TSBRequest request,
  ) async {
    final year = request.vehicle.year?.toString() ?? '';
    final suffix =
        '\n\nSearch the web for real Technical Service Bulletins for this exact vehicle. '
        'IMPORTANT: Only include TSBs that explicitly apply to the $year model year — exclude any TSBs for other years. '
        'Perform multiple searches to find as many relevant TSBs as possible — aim for 3 to 5 results. '
        'Only include TSBs you actually find via search — do not invent any or hallucinate in ANY WAY. '
        'Respond with ONLY a raw JSON object (no markdown, no code fences) containing a "tsbs" array. '
        'Each element must have: title (string), number (string), url (string — a real link to the TSB or source page). '
        'If no real TSBs are found, return {"tsbs": []}.';

    final content = await _callOpenAIWithSearch(
      systemPrompt: request.systemPrompt + suffix,
      userPrompt: request.userPrompt,
      model: request.model,
      callType: 'tsb',
      sessionId: request.sessionId,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

    const blockedDomains = ['dev-website.carmd.com', 'carmd.com', 'justanswer.com'];

    try {
      final json = _parseJsonObject(content);
      final tsbs = _toList(json['tsbs'])
          .map(TechnicalServiceBulletin.fromJson)
          .where((t) => !blockedDomains.any((d) => t.url.contains(d)))
          .toList();

      return TSBResponse(
        rawContent: content,
        tsbs: tsbs,
        generatedAt: DateTime.now().toUtc(),
      );
    } catch (e) {
      _logParseError(callType: 'tsb', sessionId: request.sessionId, model: request.model, error: e, rawContent: content);
      rethrow;
    }
  }

  @override
  Future<GeneratePivotTestResponse> generatePivotTestFromRequest(
    GeneratePivotTestRequest request, {
    required String sessionId,
    required String parentId,
  }) async {
    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + _testSuffix,
      userPrompt: request.userPrompt,
      model: request.model,
      callType: 'pivot_test',
      sessionId: sessionId,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

    try {
      final json = _parseJsonObject(content);
      final raw = json['test'] as Map<String, dynamic>? ?? json;
      final test = _buildTestNode(
        raw: raw,
        sessionId: sessionId,
        parentId: parentId,
      );

      return GeneratePivotTestResponse(
        test: test,
        rawContent: content,
        generatedAt: DateTime.now().toUtc(),
      );
    } catch (e) {
      _logParseError(callType: 'pivot_test', sessionId: sessionId, model: request.model, error: e, rawContent: content);
      rethrow;
    }
  }

  @override
  Future<GenerateDiagnosisResponse> generateDiagnosisFromRequest(
    GenerateDiagnosisRequest request, {
    required String sessionId,
    required String parentId,
  }) async {
    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + _diagnosisSuffix,
      userPrompt: request.userPrompt,
      model: request.model,
      callType: 'diagnosis',
      sessionId: sessionId,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

    try {
      final json = _parseJsonObject(content);
      final rawDiagnosis = json['diagnosis'];
      final d = rawDiagnosis is Map<String, dynamic> ? rawDiagnosis : json;

      final diagnosis = DiagnosisNode.fromJson({
        'id': _uuid.v4(),
        'sessionId': sessionId,
        'parentId': parentId,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'type': 'diagnosis',
        'diagnosis': d['diagnosis'] ?? '',
        'confidence': (d['confidence'] as num?)?.toInt() ?? request.currentConfidence,
        'reasoning': d['reasoning'] ?? <dynamic>[],
        'repairRecommendation': d['repairRecommendation'] ?? '',
        'repairSteps': d['repairSteps'] ?? <dynamic>[],
        'costEstimate': d['costEstimate'] ?? {
          'partsMin': 0.0,
          'partsMax': 0.0,
          'laborHours': 0.0,
          'laborRate': 125.0,
        },
        'confirmed': false,
        'repairCompleted': false,
        'children': <dynamic>[],
      });

      return GenerateDiagnosisResponse(
        diagnosis: diagnosis,
        rawContent: content,
        generatedAt: DateTime.now().toUtc(),
      );
    } catch (e) {
      _logParseError(callType: 'diagnosis', sessionId: sessionId, model: request.model, error: e, rawContent: content);
      rethrow;
    }
  }

}
