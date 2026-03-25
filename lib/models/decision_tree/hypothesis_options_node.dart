import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/enums.dart';

enum DifficultyLevel { easy, moderate, complex }

class Hypothesis {
  final String id;
  final String name;
  final int confidence;
  final String reasoning;
  final int estimatedTimeMinutes;
  final DifficultyLevel difficulty;

  Hypothesis({
    required this.id,
    required this.name,
    required this.confidence,
    required this.reasoning,
    required this.estimatedTimeMinutes,
    required this.difficulty,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'confidence': confidence,
    'reasoning': reasoning,
    'estimatedTimeMinutes': estimatedTimeMinutes,
    'difficulty': difficulty.toString().split('.').last,
  };

  factory Hypothesis.fromJson(Map<String, dynamic> json) => Hypothesis(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    confidence: (json['confidence'] as num?)?.toInt() ?? 0,
    reasoning: json['reasoning']?.toString() ?? '',
    estimatedTimeMinutes: (json['estimatedTimeMinutes'] as num?)?.toInt() ?? 0,
    difficulty: DifficultyLevel.values.firstWhere(
      (d) => d.toString().split('.').last == json['difficulty'],
      orElse: () => DifficultyLevel.moderate,
    ),
  );
}

enum HypothesisSource { aiInitial, aiPivot, userPromptResponse }

class HypothesisOptionsNode extends DecisionNode {
  final List<Hypothesis> options;
  final HypothesisSource source;

  HypothesisOptionsNode({
    required super.id,
    required super.sessionId,
    super.parentId,
    required this.options,
    this.source = HypothesisSource.aiInitial,
    required super.createdAt,
    super.children,
  }) : super(type: NodeType.hypothesisOptions);

  Hypothesis? getHypothesis(String id) {
    try {
      return options.firstWhere((h) => h.id == id);
    } catch (e) {
      return null;
    }
  }

  @override
  String getLabel() => "Choose Path";

  @override
  bool canBranchFrom() => true;

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'sessionId': sessionId,
    'parentId': parentId,
    'type': type.toJsonString(),
    'options': options.map((o) => o.toJson()).toList(),
    'source': source.toString().split('.').last,
    'children': children,
    'createdAt': createdAt.toIso8601String(),
  };

  factory HypothesisOptionsNode.fromJson(Map<String, dynamic> json) =>
      HypothesisOptionsNode(
        id: json['id'],
        sessionId: json['sessionId'],
        parentId: json['parentId'],
        options: (json['options'] as List)
            .map((o) => Hypothesis.fromJson(o))
            .toList(),
        source: HypothesisSource.values.firstWhere(
          (s) => s.toString().split('.').last == json['source'],
        ),
        createdAt: DateTime.parse(json['createdAt']),
        children: List<DecisionNode>.from(json['children'] ?? []),
      );
}
