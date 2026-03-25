import 'package:mychanic/models/responses/ai_response.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';

/// Response containing a newly generated diagnostic test after a pivot or
/// user-requested test change.
class GeneratePivotTestResponse extends AIResponse {
  /// The generated test node
  final TestNode test;

  GeneratePivotTestResponse({
    required this.test,
    required super.rawContent,
    required super.generatedAt,
    super.error,
  });

  Map<String, dynamic> toJson() => {
    'rawContent': rawContent,
    'generatedAt': generatedAt.toIso8601String(),
    'error': error,
    'test': test.toJson(),
  };

  factory GeneratePivotTestResponse.fromJson(Map<String, dynamic> json) {
    return GeneratePivotTestResponse(
      rawContent: json['rawContent'] ?? '',
      generatedAt: DateTime.parse(json['generatedAt'] as String),
      error: json['error'] as String?,
      test: TestNode.fromJson(json['test']),
    );
  }
}
