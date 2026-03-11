import 'package:mychanic/models/requests/ai_request.dart';
import 'package:mychanic/models/vehicle.dart';

/// Request to generate initial hypotheses based on vehicle info, DTC codes, and symptoms
///
/// Used at the beginning of a diagnostic session to generate a list of possible
/// causes/issues that could explain the vehicle's symptoms and error codes.
class InitialHypothesesRequest extends AIRequest {
  /// The vehicle being diagnosed
  final Vehicle vehicle;

  /// Error/fault codes reported by the vehicle's diagnostic system
  final List<String> dtcCodes;

  /// Symptoms described by the user
  final String symptoms;

  /// Additional context from follow-up questions (optional)
  final Map<String, String>? additionalContext;

  InitialHypothesesRequest({
    required this.vehicle,
    required this.dtcCodes,
    required this.symptoms,
    required super.model,
    this.additionalContext,
    super.temperature = 0.6, // Moderate temperature for balanced responses
    super.maxTokens,
  });

  @override
  String get systemPrompt =>
      'You are an expert automotive diagnostic AI. Your task is to generate a prioritized list '
      'of hypotheses (possible causes) for vehicle diagnostic issues. Each hypothesis should be '
      'based on the symptoms, DTC codes, and vehicle information provided. '
      'Consider the most likely causes first, based on common failure patterns for this vehicle make/model. '
      'Provide realistic difficulty levels and time estimates. Be thorough but practical.';

  @override
  String get userPrompt {
    final buffer = StringBuffer();
    buffer.writeln('Generate diagnostic hypotheses for this vehicle:');
    buffer.writeln('');
    buffer.writeln('Vehicle: ${vehicle.year} ${vehicle.make} ${vehicle.model}');
    if (vehicle.engine != null) {
      buffer.writeln('Engine: ${vehicle.engine}');
    }
    buffer.writeln('DTC Codes: ${dtcCodes.join(", ")}');
    buffer.writeln('Symptoms: $symptoms');

    if (additionalContext != null && additionalContext!.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('Additional Context:');
      additionalContext!.forEach((question, answer) {
        buffer.writeln('- $question: $answer');
      });
    }

    buffer.writeln('');
    buffer.writeln(
      'Return a JSON array of hypotheses with this structure for each:',
    );
    buffer.writeln('{');
    buffer.writeln('  "id": "string - unique identifier",');
    buffer.writeln(
      '  "name": "string - hypothesis name (e.g., \'Faulty O2 Sensor\')",',
    );
    buffer.writeln(
      '  "confidence": "number - 0-100, likelihood of this being the cause",',
    );
    buffer.writeln(
      '  "reasoning": "string - explanation of why this is likely",',
    );
    buffer.writeln(
      '  "estimatedTimeMinutes": "number - estimated time to diagnose and fix",',
    );
    buffer.writeln(
      '  "difficulty": "string - one of: easy, moderate, complex"',
    );
    buffer.writeln('}');

    return buffer.toString();
  }
}
