import 'package:mychanic/models/requests/ai_request.dart';
import 'package:mychanic/models/vehicle.dart';

/// Request to generate follow-up questions for diagnostic context
///
/// Used after initial session setup to gather additional information
/// that will help guide the diagnostic process.
class FollowUpQuestionsRequest extends AIRequest {
  /// The vehicle being diagnosed
  final Vehicle vehicle;

  /// Symptoms described by the user
  final String symptoms;

  /// DTC codes reported by the vehicle
  final List<String> dtcCodes;

  FollowUpQuestionsRequest({
    required this.vehicle,
    required this.symptoms,
    required this.dtcCodes,
    required super.model,
    super.temperature = 0.7,
    super.maxTokens,
    super.sessionId,
  });

  @override
  String get systemPrompt =>
      'You are an expert automotive diagnostic AI assisting a professional mechanic. '
      'Generate 3 diagnostic questions that ask about the CURRENT STATE of the vehicle — '
      'readings, conditions, or observations the mechanic can check right now. '
      'Each question must ask WHAT something is or WHAT the mechanic observes — not what to do. '
      'Answer options must be specific observable values or conditions '
      'NEVER ask about driving history, owner behaviour, when the problem started, '
      'warranty status, or anything requiring customer input.';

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

    return buffer.toString();
  }
}
