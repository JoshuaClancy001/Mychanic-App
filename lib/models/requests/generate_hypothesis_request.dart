import 'package:mychanic/models/requests/ai_request.dart';
import 'package:mychanic/models/vehicle.dart';

/// Request to generate diagnostic hypotheses
///
/// Used to generate potential diagnoses based on vehicle info, symptoms, and DTCs.
class GenerateHypothesisRequest extends AIRequest {
  /// The vehicle being diagnosed
  final Vehicle vehicle;

  /// Symptoms described by the user
  final String symptoms;

  /// DTC codes reported by the vehicle
  final List<String> dtcCodes;

  /// Optional follow-up question answers for additional context
  final Map<String, String>? followUpAnswers;

  GenerateHypothesisRequest({
    required this.vehicle,
    required this.symptoms,
    required this.dtcCodes,
    this.followUpAnswers,
    required super.model,
    super.temperature = 0.7,
    super.maxTokens,
  });

  @override
  String get systemPrompt =>
      'You are an expert automotive diagnostic AI. Your task is to generate the most likely diagnostic hypotheses '
      'for the given vehicle symptoms and fault codes. Provide practical, specific diagnostic possibilities that a mechanic '
      'could investigate. Rank them by likelihood based on the provided information.';

  @override
  String get userPrompt {
    final buffer = StringBuffer();
    buffer.writeln('Generate diagnostic hypotheses for this vehicle:');
    buffer.writeln('');
    buffer.writeln('Vehicle: ${vehicle.year} ${vehicle.make} ${vehicle.model}');
    if (vehicle.engine != null) {
      buffer.writeln('Engine: ${vehicle.engine}');
    }
    buffer.writeln(
      'DTC Codes: ${dtcCodes.isEmpty ? "None" : dtcCodes.join(", ")}',
    );
    buffer.writeln('Symptoms: $symptoms');

    if (followUpAnswers != null && followUpAnswers!.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('Additional diagnostic context:');
      followUpAnswers!.forEach((key, value) {
        buffer.writeln('  - $key: $value');
      });
    }

    buffer.writeln('');
    buffer.writeln(
      'Generate exactly 3 diagnostic hypotheses ranked by likelihood. '
      'Return as a JSON array with this structure:\n'
      '[\n'
      '  {\n'
      '    "name": "Hypothesis name",\n'
      '    "description": "Brief description of what could be wrong and why these codes/symptoms point to it. Maximum 100 characters."'
      '  }\n'
      ']',
    );

    return buffer.toString();
  }
}
