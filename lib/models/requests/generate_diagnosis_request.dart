import 'package:mychanic/models/requests/ai_request.dart';
import 'package:mychanic/models/vehicle.dart';

/// Request to generate a confirmed diagnosis along with repair steps and cost
/// estimate based on the results of diagnostic testing.
class GenerateDiagnosisRequest extends AIRequest {
  /// The vehicle being diagnosed
  final Vehicle vehicle;

  /// Error/fault codes reported by the vehicle's diagnostic system
  final List<String> dtcCodes;

  /// Symptoms described by the user
  final String symptoms;

  /// The hypothesis that was confirmed by testing
  final String hypothesisName;

  /// Current confidence level (0–100) before the diagnosis boost
  final int currentConfidence;

  /// Tests performed during the session
  final List<String> testsPerformed;

  /// Results of those tests
  final List<String> testResults;

  GenerateDiagnosisRequest({
    required this.vehicle,
    required this.dtcCodes,
    required this.symptoms,
    required this.hypothesisName,
    required this.currentConfidence,
    required super.model,
    this.testsPerformed = const [],
    this.testResults = const [],
    super.temperature = 0.3,
    super.maxTokens,
  });

  @override
  String get systemPrompt =>
      'You are an expert automotive diagnostic AI. Based on the completed diagnostic '
      'testing session, generate a confirmed diagnosis with a clear repair recommendation, '
      'step-by-step repair instructions, and a realistic cost estimate. '
      'Be specific, practical, and tailored to the vehicle and findings provided.';

  @override
  String get userPrompt {
    final buffer = StringBuffer();
    buffer.writeln('Generate a confirmed diagnosis for:');
    buffer.writeln('');
    buffer.writeln('Vehicle: ${vehicle.year} ${vehicle.make} ${vehicle.model}');
    if (vehicle.engine != null) buffer.writeln('Engine: ${vehicle.engine}');
    buffer.writeln(
      'DTC Codes: ${dtcCodes.isEmpty ? "None" : dtcCodes.join(", ")}',
    );
    buffer.writeln('Symptoms: $symptoms');
    buffer.writeln('Confirmed Hypothesis: $hypothesisName');
    buffer.writeln('Current Confidence: $currentConfidence%');

    if (testsPerformed.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('Tests performed:');
      for (var i = 0; i < testsPerformed.length; i++) {
        buffer.writeln('  ${i + 1}. ${testsPerformed[i]}');
        if (i < testResults.length) {
          buffer.writeln('     Result: ${testResults[i]}');
        }
      }
    }

    return buffer.toString();
  }
}
