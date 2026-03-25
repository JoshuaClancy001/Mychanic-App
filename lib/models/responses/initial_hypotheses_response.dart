import 'package:mychanic/models/responses/ai_response.dart';
import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';

/// Response containing initial hypotheses for a diagnostic session
class InitialHypothesesResponse extends AIResponse {
  /// List of generated hypotheses, sorted by confidence (highest first)
  final List<Hypothesis> hypotheses;

  InitialHypothesesResponse({
    required super.rawContent,
    required this.hypotheses,
    required super.generatedAt,
    super.error,
  });

  /// Create from JSON array (for API response parsing)
  factory InitialHypothesesResponse.fromJson(Map<String, dynamic> json) {
    final hypothesesList =
        (json['hypotheses'] as List<dynamic>?)
            ?.map((item) => Hypothesis.fromJson(item as Map<String, dynamic>))
            .toList() ??
        [];

    return InitialHypothesesResponse(
      rawContent: json['rawContent'] as String? ?? '',
      hypotheses: hypothesesList,
      generatedAt: DateTime.parse(
        json['generatedAt'] as String? ??
            DateTime.now().toUtc().toIso8601String(),
      ),
      error: json['error'] as String?,
    );
  }

  /// Convert to JSON map
  Map<String, dynamic> toJson() => {
    'rawContent': rawContent,
    'hypotheses': hypotheses.map((h) => h.toJson()).toList(),
    'generatedAt': generatedAt.toIso8601String(),
    if (error != null) 'error': error,
  };
}
