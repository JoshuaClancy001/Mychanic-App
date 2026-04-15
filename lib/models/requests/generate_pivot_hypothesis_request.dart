import 'package:mychanic/models/requests/ai_request.dart';
import 'package:mychanic/models/vehicle.dart';

/// Request to generate alternative hypotheses when initial diagnosis path failed
///
/// Used when the initially generated hypotheses didn't lead to a solution.
/// Generates new hypotheses based on the failed hypothesis and test results.
class GeneratePivotHypothesisRequest extends AIRequest {
  /// The vehicle being diagnosed
  final Vehicle vehicle;

  /// Symptoms described by the user
  final String symptoms;

  /// DTC codes reported by the vehicle
  final List<String> dtcCodes;

  /// The hypothesis that failed to lead to a solution
  final String failedHypothesis;

  /// Tests that were performed
  final List<String> testsPerformed;

  /// Results of the tests performed
  final List<String> testResults;

  /// Additional context provided by the user about the vehicle or situation
  final String? additionalContext;

  GeneratePivotHypothesisRequest({
    required this.vehicle,
    required this.symptoms,
    required this.dtcCodes,
    required this.failedHypothesis,
    required this.testsPerformed,
    required this.testResults,
    this.additionalContext,
    required super.model,
    super.temperature = 0.7,
    super.maxTokens,
    super.sessionId,
  });

  @override
  String get systemPrompt =>
      'You are an expert automotive diagnostic AI. Your task is to generate alternative diagnostic hypotheses '
      'when the initial diagnosis path has not resolved the issue. Consider that the previous hypothesis did not '
      'lead to a solution and provide new possibilities that account for the test results already gathered. '
      'Provide practical, specific diagnostic possibilities that a mechanic could investigate next. '
      'IMPORTANT: If the user has provided a suggestion in "Additional Context", you MUST include that suggestion '
      'as one of the hypotheses (first, with high confidence) even if you think other causes are more likely. '
      'The mechanic may have physical observations that are not captured in the data.';

  @override
  String get userPrompt {
    final buffer = StringBuffer();
    buffer.writeln('Vehicle: ${vehicle.year} ${vehicle.make} ${vehicle.model}');
    if (vehicle.engine != null) {
      buffer.writeln('Engine: ${vehicle.engine}');
    }
    buffer.writeln(
      'DTC Codes: ${dtcCodes.isEmpty ? "None" : dtcCodes.join(", ")}',
    );
    buffer.writeln('Symptoms: $symptoms');
    buffer.writeln('');
    buffer.writeln('Previous Investigation:');
    buffer.writeln('Failed Hypothesis: $failedHypothesis');
    buffer.writeln('Tests Performed: ${testsPerformed.join(", ")}');
    buffer.writeln('Test Results: ${testResults.join(", ")}');

    if (additionalContext != null && additionalContext!.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('Mechanic\'s Suggestion (MUST be included as a hypothesis): $additionalContext');
    }


    return buffer.toString();
  }
}
