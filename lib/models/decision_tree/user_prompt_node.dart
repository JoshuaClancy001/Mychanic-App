import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/enums.dart';

enum PromptSource { hypothesis, test, general }

class PromptContext {
  final String? currentHypothesis;
  final int testsCompleted;
  final List<String>? mechanicObservations;
  final PromptSource source;

  PromptContext({
    this.currentHypothesis,
    required this.testsCompleted,
    this.mechanicObservations,
    this.source = PromptSource.general,
  });

  Map<String, dynamic> toJson() => {
    'currentHypothesis': currentHypothesis,
    'testsCompleted': testsCompleted,
    'mechanicObservations': mechanicObservations,
    'source': source.name,
  };

  factory PromptContext.fromJson(Map<String, dynamic> json) => PromptContext(
    currentHypothesis: json['currentHypothesis']?.toString(),
    testsCompleted: (json['testsCompleted'] as num?)?.toInt() ?? 0,
    mechanicObservations: json['mechanicObservations'] != null
        ? List<String>.from(json['mechanicObservations'])
        : null,
    source: PromptSource.values.firstWhere(
      (e) => e.name == json['source'],
      orElse: () => PromptSource.general,
    ),
  );
}

class UserPromptNode extends DecisionNode {
  final String promptText;
  final PromptContext context;

  UserPromptNode({
    required super.id,
    required super.sessionId,
    super.parentId,
    required this.promptText,
    PromptContext? context,
    required super.createdAt,
    super.children,
  }) : context = context ?? PromptContext(testsCompleted: 0),
       super(type: NodeType.userPrompt);

  @override
  String getLabel() {
    final shortPrompt = promptText.length > 30
        ? '${promptText.substring(0, 30)}...'
        : promptText;
    return '💬 "$shortPrompt"';
  }

  @override
  bool canBranchFrom() => false;

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'sessionId': sessionId,
    'parentId': parentId,
    'type': type.toJsonString(),
    'promptText': promptText,
    'context': context.toJson(),
    'children': children,
    'createdAt': createdAt.toIso8601String(),
  };

  factory UserPromptNode.fromJson(Map<String, dynamic> json) => UserPromptNode(
    id: json['id']?.toString() ?? '',
    sessionId: json['sessionId']?.toString() ?? '',
    parentId: json['parentId'],
    promptText: json['promptText']?.toString() ?? '',
    context: PromptContext.fromJson(
      Map<String, dynamic>.from(json['context'] ?? const {}),
    ),
    createdAt: DateTime.parse(json['createdAt']),
    children: List<DecisionNode>.from(json['children'] ?? []),
  );
}
