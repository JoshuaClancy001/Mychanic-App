import 'package:mychanic/models/decision_tree/ai_generate_options_node.dart';
import 'package:mychanic/models/decision_tree/decision_root_node.dart';
import 'package:mychanic/models/decision_tree/diagnosis_node.dart';
import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';
import 'package:mychanic/models/decision_tree/hypothesis_selected_node.dart';
import 'package:mychanic/models/decision_tree/initial_questions_node.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';
import 'package:mychanic/models/decision_tree/test_result_node.dart';
import 'package:mychanic/models/decision_tree/user_prompt_node.dart';
import 'package:mychanic/models/enums.dart';

abstract class DecisionNode {
  final String id;
  final String sessionId;
  final String? parentId;
  final NodeType type;
  final DateTime createdAt;
  List<DecisionNode> children;

  DecisionNode({
    required this.id,
    required this.sessionId,
    this.parentId,
    required this.type,
    required this.createdAt,
    List<DecisionNode>? children,
  }) : children = children ?? [];

  void addChild(DecisionNode child) {
    children.add(child);
  }

  Map<String, dynamic> toJson();

  String getLabel();

  bool canBranchFrom();

  void removeChild(String childId) {
    children.removeWhere((child) => child.id == childId);
  }

  bool isTerminal() {
    return children.isEmpty;
  }

  factory DecisionNode.fromJson(Map<String, dynamic> json) {
    final type = NodeType.values.firstWhere(
      (t) => t.toString() == 'NodeType.${json['type']}',
    );
    switch (type) {
      case NodeType.root:
        return RootNode.fromJson(json);
      case NodeType.hypothesisOptions:
        return HypothesisOptionsNode.fromJson(json);
      case NodeType.hypothesisSelected:
        return HypothesisSelectedNode.fromJson(json);
      case NodeType.test:
        return TestNode.fromJson(json);
      case NodeType.testResult:
        return TestResultNode.fromJson(json);
      case NodeType.initialQuestions:
        return InitialQuestionsNode.fromJson(json);
      case NodeType.userPrompt:
        return UserPromptNode.fromJson(json);
      case NodeType.aiGeneratedOptions:
        return AIGeneratedOptionsNode.fromJson(json);
      case NodeType.diagnosis:
        return DiagnosisNode.fromJson(json);
    }
  }
}
