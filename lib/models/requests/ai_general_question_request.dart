import 'package:mychanic/models/requests/ai_request.dart';

/// Request for generating an AI response to a general diagnostic question
///
/// Used when the user asks general questions about symptoms, testing,
/// hypotheses, DTCs, safety, etc. without needing to navigate the decision tree.
class AIGeneralQuestionRequest extends AIRequest {
  /// The user's question
  final String userQuestion;

  /// Context about the current diagnostic state
  /// (e.g., current hypothesis, number of tests completed)
  final String diagnosticContext;

  AIGeneralQuestionRequest({
    required this.userQuestion,
    required this.diagnosticContext,
    required String model,
    double temperature = 0.7,
    int? maxTokens,
  }) : super(model: model, temperature: temperature, maxTokens: maxTokens);

  @override
  String get systemPrompt =>
      'You are an expert automotive diagnostic assistant. '
      'Provide clear, accurate answers to diagnostic questions.';

  @override
  String get userPrompt => userQuestion;
}
