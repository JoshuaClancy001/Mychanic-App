import 'package:mychanic/models/requests/ai_request.dart';

/// Request for analyzing a test result
///
/// Contains all the information about the test that was performed and its results,
/// used to determine whether to pivot to different hypotheses or continue down the current path.
class TestAnalysisRequest extends AIRequest {
  /// The name of the hypothesis currently being tested
  final String hypothesisName;

  /// The test instruction that was performed
  final String testInstruction;

  /// The actual result text from performing the test
  final String resultText;

  /// The interpretation of the result (optional)
  final String? resultInterpretation;

  /// Any additional notes from the user (optional)
  final String? userNotes;

  /// Current confidence level in the hypothesis (0-100)
  final int currentConfidence;

  TestAnalysisRequest({
    required this.hypothesisName,
    required this.testInstruction,
    required this.resultText,
    this.resultInterpretation,
    this.userNotes,
    required this.currentConfidence,
    required String model,
    double temperature = 0.5,
    int? maxTokens,
  }) : super(model: model, temperature: temperature, maxTokens: maxTokens);

  @override
  String get systemPrompt =>
      'You are an expert automotive diagnostic analyst. '
      'Analyze test results and determine if they support or contradict the current hypothesis.';

  @override
  String get userPrompt =>
      'Hypothesis: $hypothesisName\n'
      'Test: $testInstruction\n'
      'Result: $resultText\n'
      '${resultInterpretation != null ? "Interpretation: $resultInterpretation\n" : ""}'
      '${userNotes != null ? "Notes: $userNotes\n" : ""}'
      'Current confidence: $currentConfidence%\n\n'
      'Should we pivot to a different hypothesis or continue with this one?';
}
