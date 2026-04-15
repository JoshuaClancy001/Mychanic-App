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

  /// Current confidence level in the hypothesis (0-100)
  final int currentConfidence;

  /// The vehicle being diagnosed (optional, for enhanced context)
  final dynamic vehicle;

  /// DTC codes (optional, for enhanced context)
  final List<String> dtcCodes;

  /// Compressed history of previous tests (optional, used when > 3 tests)
  final String? testHistorySummary;

  TestAnalysisRequest({
    required this.hypothesisName,
    required this.testInstruction,
    required this.resultText,
    this.resultInterpretation,
    required this.currentConfidence,
    required String model,
    this.vehicle,
    this.dtcCodes = const [],
    this.testHistorySummary,
    double temperature = 0.5,
    int? maxTokens,
    String sessionId = '',
  }) : super(model: model, temperature: temperature, maxTokens: maxTokens, sessionId: sessionId);

  @override
  String get systemPrompt =>
      'You are an expert automotive diagnostic analyst. '
      'Analyze test results and determine if they support or contradict the current hypothesis.';

  @override
  String get userPrompt {
    final buffer = StringBuffer();
    buffer.writeln('Hypothesis: $hypothesisName\n'
        'Test: $testInstruction\n'
        'Result: $resultText\n'
        '${resultInterpretation != null ? "Interpretation: $resultInterpretation\n" : ""}'
        'Current confidence: $currentConfidence%');

    if (testHistorySummary != null && testHistorySummary!.isNotEmpty) {
      buffer.writeln('\nContext from previous tests: $testHistorySummary');
    }

    buffer.writeln(
        '\n\nDoes this result support or contradict the current hypothesis? '
        'Choose: confirm it (readyForDiagnosis), rule it out and pivot to a different cause (pivot), or gather more data (continueTesting).');

    return buffer.toString();
  }
}
