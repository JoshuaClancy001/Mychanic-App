import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/enums.dart';

/// Node representing the initial follow-up questions shown at the start of a diagnostic session
///
/// These questions gather additional context before generating the initial hypotheses.
/// Users can answer all questions, skip some, or skip all to proceed.
class InitialQuestionsNode extends DecisionNode {
  InitialQuestionsNode({
    required super.id,
    required super.sessionId,
    super.parentId,
    required super.createdAt,
    super.children,
  }) : super(type: NodeType.initialQuestions);

  @override
  String getLabel() => "Initial Questions";

  @override
  bool canBranchFrom() => false;

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'sessionId': sessionId,
    'parentId': parentId,
    'type': type.toJsonString(),
    'createdAt': createdAt.toIso8601String(),
    'children': children.map((c) => c.toJson()).toList(),
  };

  factory InitialQuestionsNode.fromJson(Map<String, dynamic> json) =>
      InitialQuestionsNode(
        id: json['id'],
        sessionId: json['sessionId'],
        parentId: json['parentId'],
        createdAt: DateTime.parse(json['createdAt']),
      );
}
