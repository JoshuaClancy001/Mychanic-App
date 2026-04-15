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
    super.sessionId,
  });

  @override
  String get systemPrompt =>
      'You are an expert automotive diagnostic AI. '
      'Generate exactly 3 prioritized hypotheses based on the symptoms, DTC codes, and vehicle provided. '
      'Be concise.';

  @override
  String get userPrompt {
    final buffer = StringBuffer();
    buffer.writeln('Vehicle: ${vehicle.year} ${vehicle.make} ${vehicle.model}');
    if (vehicle.engine != null) buffer.writeln('Engine: ${vehicle.engine}');
    buffer.writeln('DTC Codes: ${dtcCodes.isEmpty ? "None" : dtcCodes.join(", ")}');
    buffer.writeln('Symptoms: $symptoms');

    if (additionalContext != null && additionalContext!.isNotEmpty) {
      buffer.writeln('Additional context:');
      additionalContext!.forEach((q, a) => buffer.writeln('- $q: $a'));
    }

    return buffer.toString();
  }
}
