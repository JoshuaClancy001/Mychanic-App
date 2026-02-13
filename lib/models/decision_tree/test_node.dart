import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/enums.dart';

class TestResult {
  final String id;
  final String text;
  final String? interpretation;

  TestResult({
    required this.id,
    required this.text,
    this.interpretation,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'interpretation': interpretation,
      };

  factory TestResult.fromJson(Map<String, dynamic> json) => TestResult(
        id: json['id'],
        text: json['text'],
        interpretation: json['interpretation'],
      );
}

class TestNode extends DecisionNode {
  final String instruction;
  final String details;
  final List<String> toolsRequired;
  final List<String> safetyWarnings;
  final List<TestResult> possibleResults;
  final int estimatedTimeMinutes;

  DateTime? startedAt;
  DateTime? completedAt;
  bool skipped;
  String? skipReason;

  TestNode({
    required super.id,
    required super.sessionId,
    super.parentId,
    required this.instruction,
    required this.details,
    this.toolsRequired = const [],
    this.safetyWarnings = const [],
    required this.possibleResults,
    this.estimatedTimeMinutes = 10,
    this.startedAt,
    this.completedAt,
    this.skipped = false,
    this.skipReason,
    required super.createdAt,
    List<DecisionNode>? children,
  }) : super(
          type: NodeType.test,
          children: children,
        );

  @override
  String getLabel() {
    final shortInstruction = instruction.length > 30
        ? '${instruction.substring(0, 30)}...'
        : instruction;
    return 'Test: $shortInstruction';
  }

  @override
  bool canBranchFrom() => true;

  void markStarted() {
    startedAt = DateTime.now();
  }

  void markCompleted() {
    completedAt = DateTime.now();
  }

  int? getDuration() {
    if (startedAt == null || completedAt == null) return null;
    return completedAt!.difference(startedAt!).inSeconds;
  }

  void skip(String reason) {
    skipped = true;
    skipReason = reason;
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'sessionId': sessionId,
        'parentId': parentId,
        'type': type.toJsonString(),
        'instruction': instruction,
        'details': details,
        'toolsRequired': toolsRequired,
        'safetyWarnings': safetyWarnings,
        'possibleResults': possibleResults.map((r) => r.toJson()).toList(),
        'estimatedTimeMinutes': estimatedTimeMinutes,
        'startedAt': startedAt?.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'skipped': skipped,
        'skipReason': skipReason,
        'children': children,
        'createdAt': createdAt.toIso8601String(),
      };

  factory TestNode.fromJson(Map<String, dynamic> json) => TestNode(
        id: json['id'],
        sessionId: json['sessionId'],
        parentId: json['parentId'],
        instruction: json['instruction'],
        details: json['details'],
        toolsRequired: List<String>.from(json['toolsRequired'] ?? []),
        safetyWarnings: List<String>.from(json['safetyWarnings'] ?? []),
        possibleResults: (json['possibleResults'] as List)
            .map((r) => TestResult.fromJson(r))
            .toList(),
        estimatedTimeMinutes: json['estimatedTimeMinutes'] ?? 10,
        startedAt: json['startedAt'] != null
            ? DateTime.parse(json['startedAt'])
            : null,
        completedAt: json['completedAt'] != null
            ? DateTime.parse(json['completedAt'])
            : null,
        skipped: json['skipped'] ?? false,
        skipReason: json['skipReason'],
        createdAt: DateTime.parse(json['createdAt']),
        children: List<DecisionNode>.from(json['children'] ?? []),
      );
}