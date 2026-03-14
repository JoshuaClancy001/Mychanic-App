import 'package:mychanic/models/requests/ai_request.dart';
import 'package:mychanic/models/vehicle.dart';
import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';

/// Request to generate a diagnostic test for a selected hypothesis
///
/// Used when a hypothesis has been selected to generate the next
/// diagnostic test that should be performed to validate or refute that hypothesis.
class GenerateTestRequest extends AIRequest {
  /// The vehicle being diagnosed
  final Vehicle vehicle;

  /// Error/fault codes reported by the vehicle's diagnostic system
  final List<String> dtcCodes;

  /// Symptoms described by the user
  final String symptoms;

  /// The hypothesis that was selected and needs to be tested
  final Hypothesis selectedHypothesis;

  /// Additional context from follow-up questions (optional)
  final Map<String, String>? additionalContext;

  /// Tests already performed in this session with their results (test name → result)
  final Map<String, String> priorTestsWithResults;

  GenerateTestRequest({
    required this.vehicle,
    required this.dtcCodes,
    required this.symptoms,
    required this.selectedHypothesis,
    required super.model,
    this.additionalContext,
    this.priorTestsWithResults = const {},
    super.temperature =
        0.5, // Lower temperature for more focused test generation
    super.maxTokens,
  });

  @override
  String get systemPrompt =>
      'You are an expert automotive diagnostic AI. Your task is to generate a specific, '
      'actionable diagnostic test for a vehicle issue. The test should help validate or refute '
      'the given hypothesis. Provide clear instructions, safety warnings, required tools, and '
      'possible outcomes. The test should be practical for a mechanic to perform. '
      'Avoid tests that have already been performed.';

  @override
  String get userPrompt {
    final buffer = StringBuffer();
    buffer.writeln('Generate a diagnostic test for the following:');
    buffer.writeln('');
    buffer.writeln('Vehicle: ${vehicle.year} ${vehicle.make} ${vehicle.model}');
    if (vehicle.engine != null) {
      buffer.writeln('Engine: ${vehicle.engine}');
    }
    buffer.writeln('DTC Codes: ${dtcCodes.join(", ")}');
    buffer.writeln('Symptoms: $symptoms');
    buffer.writeln('');
    buffer.writeln('Selected Hypothesis: ${selectedHypothesis.name}');
    buffer.writeln('Hypothesis Reasoning: ${selectedHypothesis.reasoning}');
    buffer.writeln('Confidence: ${selectedHypothesis.confidence}%');

    if (additionalContext != null && additionalContext!.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('Additional Context:');
      additionalContext!.forEach((key, value) {
        buffer.writeln('- $key: $value');
      });
    }

    if (priorTestsWithResults.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('Tests Already Performed (avoid repeating these):');
      priorTestsWithResults.forEach((test, result) {
        buffer.writeln('- $test: $result');
      });
    }

    buffer.writeln('');
    buffer.writeln(
      'Generate a specific test with clear instructions, safety warnings, required tools, and '
      'possible outcomes.',
    );

    return buffer.toString();
  }
}
