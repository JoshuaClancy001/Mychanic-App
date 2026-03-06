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

  /// Create from JSON response with hardcoded data (for now)
  factory InitialHypothesesResponse.withHardcodedData({
    required String rawContent,
    required DateTime generatedAt,
  }) {
    final hardcodedHypotheses = [
      Hypothesis(
        id: 'hyp-001',
        name: 'Faulty Mass Airflow Sensor',
        confidence: 75,
        reasoning:
            'P0101 code indicates MAF sensor circuit range/performance issue. '
            'Symptoms of rough idle and poor acceleration align with MAF failure.',
        estimatedTimeMinutes: 30,
        difficulty: DifficultyLevel.easy,
      ),
      Hypothesis(
        id: 'hyp-002',
        name: 'Vacuum Leak in Intake System',
        confidence: 65,
        reasoning:
            'Rough idle and lean codes can indicate unmetered air entering engine. '
            'Check for cracked hoses or intake manifold gasket leak.',
        estimatedTimeMinutes: 45,
        difficulty: DifficultyLevel.moderate,
      ),
      Hypothesis(
        id: 'hyp-003',
        name: 'Dirty Throttle Body',
        confidence: 50,
        reasoning:
            'Carbon buildup on throttle body can cause idle issues and trigger MAF codes. '
            'Less likely but worth checking if other tests are negative.',
        estimatedTimeMinutes: 20,
        difficulty: DifficultyLevel.easy,
      ),
    ];

    return InitialHypothesesResponse(
      rawContent: rawContent,
      hypotheses: hardcodedHypotheses,
      generatedAt: generatedAt,
    );
  }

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
        json['generatedAt'] as String? ?? DateTime.now().toIso8601String(),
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
