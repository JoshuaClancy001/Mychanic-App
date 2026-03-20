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
      'You are an expert automotive diagnostic AI assisting a professional mechanic. '
      'Your task is to generate targeted follow-up questions that a mechanic can answer '
      'by inspecting the vehicle in the shop right now — things they can observe, measure, '
      'or test with standard tools. '
      'NEVER ask about driving history, owner behaviour, when the problem started, '
      'warranty status, or anything the mechanic would have to ask the customer to find out. '
      'Focus on observable vehicle state: scan data, live readings, visual inspections, '
      'fluid conditions, component behaviour under test, and recent shop findings.';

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
      'Generate 3 questions the mechanic can answer right now by inspecting or '
      'testing the vehicle — no customer knowledge required. '
      'Each question must have 3–5 short, specific answer options. '
      'Return the response as a JSON array with this structure:',
    );
    buffer.writeln('[');
    buffer.writeln('  {');
    buffer.writeln('    "question": "string - the question to ask the mechanic",');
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
