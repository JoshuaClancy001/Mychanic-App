import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/enums.dart';

class TestResultNode extends DecisionNode {
  final String testNodeId;
  final String selectedResultId;
  final String selectedText;
  final String? interpretation;
  final String? notes;

  TestResultNode({
    required super.id,
    required super.sessionId,
    super.parentId,
    required this.testNodeId,
    required this.selectedResultId,
    required this.selectedText,
    this.interpretation,
    this.notes,
    required super.createdAt,
    super.children,
  }) : super(
          type: NodeType.testResult,
        );

  @override
  String getLabel() => '✓ $selectedText';

  @override
  bool canBranchFrom() => false;

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'sessionId': sessionId,
        'parentId': parentId,
        'type': type.toJsonString(),
        'testNodeId': testNodeId,
        'selectedResultId': selectedResultId,
        'selectedText': selectedText,
        'interpretation': interpretation,
        'notes': notes,
        'children': children,
        'createdAt': createdAt.toIso8601String(),
      };

  factory TestResultNode.fromJson(Map<String, dynamic> json) =>
      TestResultNode(
        id: json['id'],
        sessionId: json['sessionId'],
        parentId: json['parentId'],
        testNodeId: json['testNodeId'],
        selectedResultId: json['selectedResultId'],
        selectedText: json['selectedText'],
        interpretation: json['interpretation'],
        notes: json['notes'],
        createdAt: DateTime.parse(json['createdAt']),
        children: List<DecisionNode>.from(json['children'] ?? []),
      );
}