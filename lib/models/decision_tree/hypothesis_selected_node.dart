import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/enums.dart';

class HypothesisSelectedNode extends DecisionNode {
  final String selectedOptionId;
  final String selectedName;
  final int confidence;

  HypothesisSelectedNode({
    required super.id,
    required super.sessionId,
    super.parentId,
    required this.selectedOptionId,
    required this.selectedName,
    required this.confidence,
    required super.createdAt,
    super.children,
  }) : super(type: NodeType.hypothesisSelected);

  @override
  String getLabel() => selectedName;

  @override
  bool canBranchFrom() => false;

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'sessionId': sessionId,
    'parentId': parentId,
    'type': type.toJsonString(),
    'selectedOptionId': selectedOptionId,
    'selectedName': selectedName,
    'confidence': confidence,
    'children': children,
    'createdAt': createdAt.toIso8601String(),
  };

  factory HypothesisSelectedNode.fromJson(Map<String, dynamic> json) =>
      HypothesisSelectedNode(
        id: json['id']?.toString() ?? '',
        sessionId: json['sessionId']?.toString() ?? '',
        parentId: json['parentId'],
        selectedOptionId: json['selectedOptionId']?.toString() ?? '',
        selectedName: json['selectedName']?.toString() ?? '',
        confidence: (json['confidence'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.parse(json['createdAt']),
        children: List<DecisionNode>.from(json['children'] ?? []),
      );
}
