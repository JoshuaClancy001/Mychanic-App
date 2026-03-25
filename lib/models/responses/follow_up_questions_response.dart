import 'package:mychanic/models/responses/ai_response.dart';

/// Represents a single follow-up question option
class FollowUpQuestion {
  /// The question text
  final String question;

  /// The available answer options
  final List<String> options;

  /// Key for storing the answer
  final String answerKey;

  FollowUpQuestion({
    required this.question,
    required this.options,
    required this.answerKey,
  });
}

/// Response containing follow-up questions for diagnostic context
class FollowUpQuestionsResponse extends AIResponse {
  /// List of follow-up questions
  final List<FollowUpQuestion> questions;

  FollowUpQuestionsResponse({
    required super.rawContent,
    required this.questions,
    required super.generatedAt,
    super.error,
  });

  /// Create from JSON
  factory FollowUpQuestionsResponse.fromJson(Map<String, dynamic> json) {
    final questionsList =
        (json['questions'] as List<dynamic>?)?.map((item) {
          final q = item as Map<String, dynamic>;
          return FollowUpQuestion(
            question: q['question'] as String? ?? '',
            options: List<String>.from(q['options'] as List<dynamic>? ?? []),
            answerKey: q['answerKey'] as String? ?? '',
          );
        }).toList() ??
        [];

    return FollowUpQuestionsResponse(
      rawContent: json['rawContent'] as String? ?? '',
      questions: questionsList,
      generatedAt: DateTime.parse(
        json['generatedAt'] as String? ??
            DateTime.now().toUtc().toIso8601String(),
      ),
      error: json['error'] as String?,
    );
  }
}
