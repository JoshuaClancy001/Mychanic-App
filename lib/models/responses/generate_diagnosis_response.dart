import 'package:mychanic/models/responses/ai_response.dart';
import 'package:mychanic/models/decision_tree/diagnosis_node.dart';

/// Response containing a fully built [DiagnosisNode] with repair steps,
/// reasoning, and cost estimate.
class GenerateDiagnosisResponse extends AIResponse {
  /// The generated diagnosis node ready to be inserted into the decision tree
  final DiagnosisNode diagnosis;

  GenerateDiagnosisResponse({
    required this.diagnosis,
    required super.rawContent,
    required super.generatedAt,
    super.error,
  });

  Map<String, dynamic> toJson() => {
        'rawContent': rawContent,
        'generatedAt': generatedAt.toIso8601String(),
        'error': error,
        'diagnosis': diagnosis.toJson(),
      };
}
