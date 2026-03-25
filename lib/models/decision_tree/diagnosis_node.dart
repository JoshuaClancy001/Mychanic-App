import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/enums.dart';

class RepairStep {
  final int step;
  final String description;
  final int? estimatedTimeMinutes;

  RepairStep({
    required this.step,
    required this.description,
    this.estimatedTimeMinutes,
  });

  Map<String, dynamic> toJson() => {
    'step': step,
    'description': description,
    'estimatedTimeMinutes': estimatedTimeMinutes,
  };

  factory RepairStep.fromJson(Map<String, dynamic> json) => RepairStep(
    step: (json['step'] as num?)?.toInt() ?? 0,
    description: json['description']?.toString() ?? '',
    estimatedTimeMinutes: (json['estimatedTimeMinutes'] as num?)?.toInt(),
  );
}

class CostEstimate {
  final double partsMin;
  final double partsMax;
  final double laborHours;
  final double laborRate;

  CostEstimate({
    required this.partsMin,
    required this.partsMax,
    required this.laborHours,
    required this.laborRate,
  });

  double get totalMin => partsMin + (laborHours * laborRate);
  double get totalMax => partsMax + (laborHours * laborRate);

  Map<String, dynamic> toJson() => {
    'partsMin': partsMin,
    'partsMax': partsMax,
    'laborHours': laborHours,
    'laborRate': laborRate,
  };

  factory CostEstimate.fromJson(Map<String, dynamic> json) => CostEstimate(
    partsMin: (json['partsMin'] as num?)?.toDouble() ?? 0.0,
    partsMax: (json['partsMax'] as num?)?.toDouble() ?? 0.0,
    laborHours: (json['laborHours'] as num?)?.toDouble() ?? 0.0,
    laborRate: (json['laborRate'] as num?)?.toDouble() ?? 0.0,
  );
}

class DiagnosisNode extends DecisionNode {
  final String diagnosis;
  final int confidence;
  final List<String> reasoning;
  final String repairRecommendation;
  final List<RepairStep> repairSteps;
  final CostEstimate costEstimate;

  bool confirmed;
  bool repairCompleted;

  DiagnosisNode({
    required super.id,
    required super.sessionId,
    super.parentId,
    required this.diagnosis,
    required this.confidence,
    required this.reasoning,
    required this.repairRecommendation,
    required this.repairSteps,
    required this.costEstimate,
    this.confirmed = false,
    this.repairCompleted = false,
    required super.createdAt,
    List<DecisionNode>? children,
  }) : super(type: NodeType.diagnosis, children: children);

  @override
  String getLabel() => '✓ $diagnosis';

  @override
  bool canBranchFrom() => true;

  void confirm() {
    confirmed = true;
  }

  void markRepairCompleted() {
    repairCompleted = true;
  }

  @override
  bool isTerminal() => confirmed;

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'sessionId': sessionId,
    'parentId': parentId,
    'type': type.toJsonString(),
    'diagnosis': diagnosis,
    'confidence': confidence,
    'reasoning': reasoning,
    'repairRecommendation': repairRecommendation,
    'repairSteps': repairSteps.map((s) => s.toJson()).toList(),
    'costEstimate': costEstimate.toJson(),
    'confirmed': confirmed,
    'repairCompleted': repairCompleted,
    'children': children,
    'createdAt': createdAt.toIso8601String(),
  };

  factory DiagnosisNode.fromJson(Map<String, dynamic> json) => DiagnosisNode(
    id: json['id']?.toString() ?? '',
    sessionId: json['sessionId']?.toString() ?? '',
    parentId: json['parentId'],
    diagnosis: json['diagnosis']?.toString() ?? '',
    confidence: (json['confidence'] as num?)?.toInt() ?? 0,
    reasoning: List<String>.from(json['reasoning'] ?? const []),
    repairRecommendation: json['repairRecommendation']?.toString() ?? '',
    repairSteps: (json['repairSteps'] as List? ?? const [])
        .map((s) => RepairStep.fromJson(s))
        .toList(),
    costEstimate: CostEstimate.fromJson(
      Map<String, dynamic>.from(json['costEstimate'] ?? const {}),
    ),
    confirmed: json['confirmed'] ?? false,
    repairCompleted: json['repairCompleted'] ?? false,
    createdAt: DateTime.parse(json['createdAt']),
    children: List<DecisionNode>.from(json['children'] ?? []),
  );
}
