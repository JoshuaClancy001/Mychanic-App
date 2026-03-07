import 'package:mychanic/models/requests/ai_request.dart';
import 'package:mychanic/models/vehicle.dart';

/// Request to generate a new diagnostic test after pivoting or when the user
/// requests a different test based on additional context.
class GeneratePivotTestRequest extends AIRequest {
  /// The vehicle being diagnosed
  final Vehicle vehicle;

  /// Error/fault codes reported by the vehicle's diagnostic system
  final List<String> dtcCodes;

  /// Symptoms described by the user
  final String symptoms;

  /// The hypothesis currently being investigated
  final String hypothesisName;

  /// Tests already performed in this session (to avoid repeating)
  final List<String> priorTests;

  /// Results of the prior tests
  final List<String> priorResults;

  /// Additional context or request provided by the user
  final String? userContext;

  GeneratePivotTestRequest({
    required this.vehicle,
    required this.dtcCodes,
    required this.symptoms,
    required this.hypothesisName,
    required super.model,
    this.priorTests = const [],
    this.priorResults = const [],
    this.userContext,
    super.temperature = 0.5,
    super.maxTokens,
  });

  @override
  String get systemPrompt =>
      'You are an expert automotive diagnostic AI. Your task is to generate a new, '
      'actionable diagnostic test that has NOT already been performed. '
      'Use the prior test results and any user-provided context to choose the most '
      'informative next test. Provide clear instructions, safety warnings, required tools, '
      'and possible outcomes.';

  @override
  String get userPrompt {
    final buffer = StringBuffer();
    buffer.writeln('Generate a new diagnostic test for:');
    buffer.writeln('');
    buffer.writeln('Vehicle: ${vehicle.year} ${vehicle.make} ${vehicle.model}');
    if (vehicle.engine != null) buffer.writeln('Engine: ${vehicle.engine}');
    buffer.writeln(
      'DTC Codes: ${dtcCodes.isEmpty ? "None" : dtcCodes.join(", ")}',
    );
    buffer.writeln('Symptoms: $symptoms');
    buffer.writeln('Hypothesis: $hypothesisName');

    if (priorTests.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('Tests already performed (do NOT repeat):');
      for (var i = 0; i < priorTests.length; i++) {
        buffer.writeln('  ${i + 1}. ${priorTests[i]}');
        if (i < priorResults.length) {
          buffer.writeln('     Result: ${priorResults[i]}');
        }
      }
    }

    if (userContext != null && userContext!.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('Additional context from technician: $userContext');
    }

    return buffer.toString();
  }
}
