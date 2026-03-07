import 'package:mychanic/models/responses/ai_response.dart';

/// Response containing an AI-generated answer to a general diagnostic question
///
/// Contains the text answer to the user's question about symptoms, testing,
/// hypotheses, DTCs, safety procedures, or other diagnostic topics.
class AIGeneralQuestionResponse extends AIResponse {
  /// The AI-generated answer to the user's question
  final String answer;

  AIGeneralQuestionResponse({
    required this.answer,
    required super.rawContent,
    required super.generatedAt,
    super.error,
  });

  Map<String, dynamic> toJson() => {
    'rawContent': rawContent,
    'generatedAt': generatedAt.toIso8601String(),
    'error': error,
    'answer': answer,
  };

  factory AIGeneralQuestionResponse.fromJson(Map<String, dynamic> json) {
    return AIGeneralQuestionResponse(
      rawContent: json['rawContent'] ?? '',
      generatedAt: DateTime.parse(json['generatedAt'] as String),
      error: json['error'] as String?,
      answer: json['answer'] ?? '',
    );
  }
}
