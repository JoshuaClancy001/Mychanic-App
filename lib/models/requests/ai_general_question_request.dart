import 'package:mychanic/models/requests/ai_request.dart';

/// Request for generating an AI response to a general diagnostic question
///
/// Used when the user asks general questions about symptoms, testing,
/// hypotheses, DTCs, safety, etc. without needing to navigate the decision tree.
class AIGeneralQuestionRequest extends AIRequest {
  /// The user's question (latest message)
  final String userQuestion;

  /// Context about the current diagnostic state
  /// (e.g., current hypothesis, number of tests completed)
  final String diagnosticContext;

  /// Prior conversation turns: alternating user/assistant messages
  /// Each map has 'role' ('user' or 'assistant') and 'content'
  final List<Map<String, String>> conversationHistory;

  AIGeneralQuestionRequest({
    required this.userQuestion,
    required this.diagnosticContext,
    this.conversationHistory = const [],
    required String model,
    double temperature = 0.7,
    int? maxTokens,
    String sessionId = '',
  }) : super(model: model, temperature: temperature, maxTokens: maxTokens, sessionId: sessionId);

  @override
  String get systemPrompt =>
      'You are an expert automotive diagnostic assistant. '
      'Answer questions briefly and directly — 1 to 3 sentences max. '
      'No preamble, no restating the question, no trailing summaries. '
      'Context: $diagnosticContext';

  @override
  String get userPrompt => userQuestion;
}
