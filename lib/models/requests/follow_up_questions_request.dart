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
  });

  @override
  String get systemPrompt =>
      'You are an expert automotive diagnostic AI. Your task is to generate targeted follow-up questions '
      'to gather additional diagnostic context from the mechanic. These questions should help narrow down '
      'the possible causes and guide the diagnostic process. Ask for observations, timing, conditions, '
      'and any other relevant information that could affect diagnosis.';

  @override
  String get userPrompt {
    final buffer = StringBuffer();
    buffer.writeln('Generate follow-up diagnostic questions for this vehicle:');
    buffer.writeln('');
    buffer.writeln('Vehicle: ${vehicle.year} ${vehicle.make} ${vehicle.model}');
    if (vehicle.engine != null) {
      buffer.writeln('Engine: ${vehicle.engine}');
    }
    buffer.writeln(
      'DTC Codes: ${dtcCodes.isEmpty ? "None" : dtcCodes.join(", ")}',
    );
    buffer.writeln('Symptoms: $symptoms');
    buffer.writeln('');
    buffer.writeln(
      'Generate 3 targeted questions to gather additional diagnostic context. '
      'Return the response as a JSON array with this structure:',
    );
    buffer.writeln('[');
    buffer.writeln('  {');
    buffer.writeln('    "question": "string - the question to ask",');
    buffer.writeln('    "options": ["option1", "option2", "option3", ...],');
    buffer.writeln(
      '    "answerKey": "string - snake_case key for storing the answer"',
    );
    buffer.writeln('  },');
    buffer.writeln('  ...more questions');
    buffer.writeln(']');

    return buffer.toString();
  }
}
