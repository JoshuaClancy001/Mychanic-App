import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/enums.dart';

class AIGeneratedOptionsNode extends DecisionNode {
  final String prompt;
  final List<String> options;
  final bool isDiagnosisRecommendation;

  AIGeneratedOptionsNode({
    required super.id,
    required super.sessionId,
    super.parentId,
    required this.prompt,
    required this.options,
    required super.createdAt,
    super.children,
    this.isDiagnosisRecommendation = false,
  }) : super(type: NodeType.aiGeneratedOptions);

  @override
  String getLabel() => prompt;

  @override
  bool canBranchFrom() => false;

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'sessionId': sessionId,
    'parentId': parentId,
    'type': type.toJsonString(),
    'prompt': prompt,
    'options': options,
    'isDiagnosisRecommendation': isDiagnosisRecommendation,
    'children': children,
    'createdAt': createdAt.toIso8601String(),
  };

  factory AIGeneratedOptionsNode.fromJson(Map<String, dynamic> json) =>
      AIGeneratedOptionsNode(
        id: json['id'],
        sessionId: json['sessionId'],
        parentId: json['parentId'],
        prompt: json['prompt'],
        options: List<String>.from(json['options']),
        isDiagnosisRecommendation: json['isDiagnosisRecommendation'] ?? false,
        createdAt: DateTime.parse(json['createdAt']),
        children: List<DecisionNode>.from(json['children'] ?? []),
      );
}
