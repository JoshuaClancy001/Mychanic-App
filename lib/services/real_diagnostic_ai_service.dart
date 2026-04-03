import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'api_client.dart';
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

class RealDiagnosticAIService implements DiagnosticAIService {
  static const _uuid = Uuid();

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

    if (kDebugMode) debugPrint('[RealAI] POST /api/mobile/ai/chat model=$model');

    try {
      final messages = [
        {'role': 'system', 'content': systemPrompt},
        ...conversationHistory,
        {'role': 'user', 'content': userPrompt},
      ];

      final data = await ApiClient.instance.post(
        '/api/mobile/ai/chat',
        body: {
          'messages': messages,
          'model': model,
          'temperature': temperature,
          'responseFormat': {'type': 'json_object'},
          if (maxTokens != null) 'maxTokens': maxTokens,
        },
      );

      stopwatch.stop();
      final content = data['content'] as String;
      final usage = data['usage'] as Map<String, dynamic>?;
      final tokensPrompt = (usage?['prompt_tokens'] as int?) ?? 0;
      final tokensCompletion = (usage?['completion_tokens'] as int?) ?? 0;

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

      if (kDebugMode) debugPrint('[RealAI] Response length=${content.length}');
      return content;
    } catch (e) {
      stopwatch.stop();
      LokiService.instance.logOpenAIError(
        callType: callType,
        sessionId: sessionId,
        model: model,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: 'api_proxy',
        errorMessage: e.toString(),
      );
      MetricsService.instance.recordRequest(
        model: model,
        callType: callType,
        result: 'error',
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: 'api_proxy',
      );
      rethrow;
    }
  }

  /// Calls the OpenAI Responses API with web_search_preview via the API proxy.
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

    if (kDebugMode) debugPrint('[RealAI] POST /api/mobile/ai/search model=$model');

    try {
      final data = await ApiClient.instance.post(
        '/api/mobile/ai/search',
        body: {
          'systemPrompt': systemPrompt,
          'userPrompt': userPrompt,
          'model': model,
          if (maxTokens != null) 'maxOutputTokens': maxTokens,
        },
      );

      stopwatch.stop();
      final text = data['content'] as String;
      final usage = data['usage'] as Map<String, dynamic>?;
      final tokensPrompt = (usage?['inputTokens'] as int?) ?? 0;
      final tokensCompletion = (usage?['outputTokens'] as int?) ?? 0;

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
    } catch (e) {
      stopwatch.stop();
      LokiService.instance.logOpenAIError(
        callType: callType,
        sessionId: sessionId,
        model: model,
        attemptNumber: 1,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: 'api_proxy',
        errorMessage: e.toString(),
      );
      MetricsService.instance.recordRequest(
        model: model,
        callType: callType,
        result: 'error',
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorCategory: 'api_proxy',
      );
      rethrow;
    }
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
        'Each element must have: question (string — a genuine question about observable state without testing or a bunch of numbers), '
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
