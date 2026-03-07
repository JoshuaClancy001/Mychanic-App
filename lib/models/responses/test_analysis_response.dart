import 'package:mychanic/models/responses/ai_response.dart';

/// Response containing an analysis of a test result
///
/// Contains the AI's analysis of whether the test result supports or contradicts
/// the current hypothesis, and recommendations for next steps.
class TestAnalysisResponse extends AIResponse {
  /// Whether the test result suggests pivoting to a different hypothesis
  final bool shouldPivot;

  /// The reasoning behind the analysis
  final String reasoning;

  /// Amount to adjust hypothesis confidence (+/- percentage)
  final int confidenceAdjustment;

  /// Suggested next step based on the analysis (optional)
  final String? nextStepSuggestion;

  TestAnalysisResponse({
    required this.shouldPivot,
    required this.reasoning,
    required this.confidenceAdjustment,
    this.nextStepSuggestion,
    required super.rawContent,
    required super.generatedAt,
    super.error,
  });

  Map<String, dynamic> toJson() => {
    'rawContent': rawContent,
    'generatedAt': generatedAt.toIso8601String(),
    'error': error,
    'shouldPivot': shouldPivot,
    'reasoning': reasoning,
    'confidenceAdjustment': confidenceAdjustment,
    'nextStepSuggestion': nextStepSuggestion,
  };

  factory TestAnalysisResponse.fromJson(Map<String, dynamic> json) {
    return TestAnalysisResponse(
      rawContent: json['rawContent'] ?? '',
      generatedAt: DateTime.parse(json['generatedAt'] as String),
      error: json['error'] as String?,
      shouldPivot: json['shouldPivot'] as bool? ?? false,
      reasoning: json['reasoning'] ?? '',
      confidenceAdjustment: json['confidenceAdjustment'] as int? ?? 0,
      nextStepSuggestion: json['nextStepSuggestion'] as String?,
    );
  }
}
