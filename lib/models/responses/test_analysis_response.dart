import 'package:mychanic/models/responses/ai_response.dart';

/// Enum representing the decision after analyzing a test result
enum TestAnalysisDecision {
  /// Results support hypothesis but more testing needed (most common path)
  continueTesting,

  /// Results strongly support hypothesis, high confidence - AI recommends but mechanic decides
  readyForDiagnosis,

  /// Results contradict hypothesis - need to pivot to different hypothesis
  pivot,
}

/// Response containing an analysis of a test result
///
/// Contains the AI's analysis of whether the test result supports or contradicts
/// the current hypothesis, and recommendations for next steps.
class TestAnalysisResponse extends AIResponse {
  /// The decision on how to proceed after analyzing the test result
  final TestAnalysisDecision decision;

  /// The reasoning behind the analysis
  final String reasoning;

  /// Amount to adjust hypothesis confidence (+/- percentage)
  final int confidenceAdjustment;

  /// Suggested next step based on the analysis (optional)
  final String? nextStepSuggestion;

  TestAnalysisResponse({
    required this.decision,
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
    'decision': decision.toString(),
    'reasoning': reasoning,
    'confidenceAdjustment': confidenceAdjustment,
    'nextStepSuggestion': nextStepSuggestion,
  };

  factory TestAnalysisResponse.fromJson(Map<String, dynamic> json) {
    final decisionStr =
        json['decision'] as String? ?? 'TestAnalysisDecision.continueTesting';
    final decision = TestAnalysisDecision.values.firstWhere(
      (d) => d.toString() == decisionStr,
      orElse: () => TestAnalysisDecision.continueTesting,
    );

    return TestAnalysisResponse(
      rawContent: json['rawContent'] ?? '',
      generatedAt: DateTime.parse(json['generatedAt'] as String),
      error: json['error'] as String?,
      decision: decision,
      reasoning: json['reasoning'] ?? '',
      confidenceAdjustment: json['confidenceAdjustment'] as int? ?? 0,
      nextStepSuggestion: json['nextStepSuggestion'] as String?,
    );
  }
}
