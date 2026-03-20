import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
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

class RealDiagnosticAIService implements DiagnosticAIService {
  static const String _baseUrl = 'https://api.openai.com/v1/chat/completions';
  static const _uuid = Uuid();

  String get _apiKey => dotenv.env['OPENAI_API_KEY'] ?? '';

  // ---------------------------------------------------------------------------
  // Core OpenAI caller
  // ---------------------------------------------------------------------------

  Future<String> _callOpenAI({
    required String systemPrompt,
    required String userPrompt,
    required String model,
    double temperature = 0.7,
    int? maxTokens,
    List<Map<String, String>> conversationHistory = const [],
  }) async {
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

    final response = await http.post(
      Uri.parse(_baseUrl),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_apiKey',
      },
      body: jsonEncode(body),
    );

    if (response.statusCode != 200) {
      final error = jsonDecode(response.body) as Map<String, dynamic>;
      final message =
          (error['error'] as Map<String, dynamic>?)?['message'] as String? ??
          response.body;
      throw Exception('OpenAI API error ${response.statusCode}: $message');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final content =
        ((data['choices'] as List)[0] as Map<String, dynamic>)['message']
            ['content'] as String;

    if (kDebugMode) {
      debugPrint('[RealAI] Response: ${content.substring(0, content.length.clamp(0, 200))}');
    }

    return content;
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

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
      'details': raw['details'] ?? '',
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
      '  "details": "Full step-by-step procedure",\n'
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
      'Use "pivot" only when results clearly contradict the hypothesis.\n'
      'Use "readyForDiagnosis" when accumulated evidence is strong (confidence > 70%).\n'
      'Use "continueTesting" in most other cases.';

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
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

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
  }

  @override
  Future<FollowUpQuestionsResponse> generateFollowUpQuestionsFromRequest(
    FollowUpQuestionsRequest request,
  ) async {
    const suffix =
        '\n\nRespond with a JSON object containing a "questions" array of EXACTLY 3 items. '
        'Each element must have: question (string, ≤10 words), options (3–4 short strings, ≤5 words each), answerKey (snake_case string). '
        'Be concise — no explanation outside the JSON.';

    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + suffix,
      userPrompt: request.userPrompt,
      model: request.model,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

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
  }

  @override
  Future<GenerateHypothesisResponse> generateHypothesisFromRequest(
    GenerateHypothesisRequest request,
  ) async {
    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + _hypothesesSuffix,
      userPrompt: request.userPrompt,
      model: request.model,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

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
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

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
  }

  @override
  Future<TestAnalysisResponse> generateTestAnalysisFromRequest(
    TestAnalysisRequest request,
  ) async {
    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + _analysisSuffix,
      userPrompt: request.userPrompt,
      model: request.model,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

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
  }

  @override
  Future<GeneratePivotHypothesisResponse> generatePivotHypothesisFromRequest(
    GeneratePivotHypothesisRequest request,
  ) async {
    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + _hypothesesSuffix,
      userPrompt: request.userPrompt,
      model: request.model,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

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
  }

  @override
  Future<AIGeneralQuestionResponse> generateAIGeneralQuestionAnswerFromRequest(
    AIGeneralQuestionRequest request,
  ) async {
    const suffix =
        '\n\nRespond with a JSON object: {"answer": "<your response text>"}';

    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + suffix,
      userPrompt: request.userPrompt,
      model: request.model,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
      conversationHistory: request.conversationHistory,
    );

    final json = _parseJsonObject(content);

    return AIGeneralQuestionResponse(
      answer: json['answer']?.toString() ?? '',
      rawContent: content,
      generatedAt: DateTime.now().toUtc(),
    );
  }

  @override
  Future<TSBResponse> getTechnicalServiceBulletinsFromRequest(
    TSBRequest request,
  ) async {
    const suffix =
        '\n\nRespond with a JSON object containing a "tsbs" array. '
        'Each element must have: title (string), number (string, e.g. "TSB-2019-042"), url (string).';

    final content = await _callOpenAI(
      systemPrompt: request.systemPrompt + suffix,
      userPrompt: request.userPrompt,
      model: request.model,
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

    final json = _parseJsonObject(content);
    final tsbs = _toList(json['tsbs'])
        .map(TechnicalServiceBulletin.fromJson)
        .toList();

    return TSBResponse(
      rawContent: content,
      tsbs: tsbs,
      generatedAt: DateTime.now().toUtc(),
    );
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
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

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
      temperature: request.temperature,
      maxTokens: request.maxTokens,
    );

    final json = _parseJsonObject(content);
    final d = json['diagnosis'] as Map<String, dynamic>? ?? json;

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
  }

}
