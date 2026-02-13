import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/enums.dart';
import 'package:mychanic/models/vehicle.dart';


class RootNode extends DecisionNode {
  final Vehicle vehicleInfo;
  final List<String> dtcCodes;
  final String symptoms;

  RootNode({
    required super.id,
    required super.sessionId,
    required this.vehicleInfo,
    required this.dtcCodes,
    required this.symptoms,
    required super.createdAt,
    required super.children,
  }) : super(
          parentId: null,
          type: NodeType.root,
        );

  @override
  String getLabel() => "Root";

  @override
  bool canBranchFrom() => false;

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'sessionId': sessionId,
        'parentId': parentId,
        'type': type.toJsonString(),
        'vehicleInfo': vehicleInfo.toJson(),
        'dtcCodes': dtcCodes,
        'symptoms': symptoms,
        'children': children,
        'createdAt': createdAt.toIso8601String(),
      };

  factory RootNode.fromJson(Map<String, dynamic> json) => RootNode(
        id: json['id'],
        sessionId: json['sessionId'],
        vehicleInfo: Vehicle.fromJson(json['vehicleInfo']),
        dtcCodes: List<String>.from(json['dtcCodes']),
        symptoms: json['symptoms'],
        createdAt: DateTime.parse(json['createdAt']),
        children: List<DecisionNode>.from(json['children'] ?? []),
      );
}

