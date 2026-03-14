import 'package:mychanic/models/requests/ai_request.dart';
import 'package:mychanic/models/vehicle.dart';

/// Request to get Technical Service Bulletins (TSBs) relevant to the initial diagnostic info
/// 
/// This request is made after the user has entered:
/// - Vehicle information (VIN/year/make/model)
/// - DTC codes
/// - Symptoms (optional)
/// - Answers to follow-up questions (if any)
/// 
/// The response will return relevant manufacturer TSBs that apply to the reported issues.
class TSBRequest extends AIRequest {
  /// The vehicle being diagnosed
  final Vehicle vehicle;

  /// Error/fault codes reported by the vehicle's diagnostic system
  final List<String> dtcCodes;

  /// Symptoms described by the user (optional)
  final String symptoms;

  /// Answers to follow-up questions (additional context from the user)
  final Map<String, String> followUpAnswers;

  TSBRequest({
    required this.vehicle,
    required this.dtcCodes,
    this.symptoms = '',
    required super.model,
    this.followUpAnswers = const {},
    super.temperature = 0.5, // Lower temperature for more focused results
    super.maxTokens,
  });

  @override
  String get systemPrompt =>
      'You are an expert automotive technician AI assistant. '
      'Your task is to identify relevant Technical Service Bulletins (TSBs) that '
      'apply to the vehicle being diagnosed. TSBs are manufacturer-issued bulletins '
      'that document known issues, service procedures, and solutions. '
      'Return ONLY valid, realistic TSBs that would be relevant to the symptoms and DTC codes provided. '
      'Focus on bulletins that directly address the diagnostic issues at hand.';

  @override
  String get userPrompt {
    final buffer = StringBuffer();
    buffer.writeln('Find relevant Technical Service Bulletins for this vehicle:');
    buffer.writeln('');
    buffer.writeln('Vehicle: ${vehicle.year} ${vehicle.make} ${vehicle.model}');
    buffer.writeln('DTC Codes: ${dtcCodes.join(", ")}');
    buffer.writeln('Symptoms: $symptoms');

    if (followUpAnswers.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('Additional Context:');
      followUpAnswers.forEach((question, answer) {
        buffer.writeln('- $question: $answer');
      });
    }

    buffer.writeln('');
    buffer.writeln('Return a JSON array of TSBs with this structure for each:');
    buffer.writeln('{');
    buffer.writeln('  "title": "string - TSB title",');
    buffer.writeln('  "number": "string - TSB identifier (e.g., TSB-2024-001)",');
    buffer.writeln('  "url": "string - URL to the bulletin (use valid example URLs)"');
    buffer.writeln('}');

    return buffer.toString();
  }
}
