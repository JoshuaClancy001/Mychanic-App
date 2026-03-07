import 'package:mychanic/models/responses/ai_response.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';

/// Response containing a generated diagnostic test
///
/// Contains the TestNode with all the information needed to perform
/// the diagnostic test (instructions, tools, possible outcomes, etc.)
class GenerateTestResponse extends AIResponse {
  /// The generated test node with all diagnostic information
  final TestNode test;

  GenerateTestResponse({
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

  factory GenerateTestResponse.fromJson(Map<String, dynamic> json) {
    return GenerateTestResponse(
      rawContent: json['rawContent'] ?? '',
      generatedAt: DateTime.parse(json['generatedAt'] as String),
      error: json['error'] as String?,
      test: TestNode.fromJson(json['test']),
    );
  }
}
