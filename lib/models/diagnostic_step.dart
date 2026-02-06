import 'dart:convert';
import 'package:uuid/uuid.dart';
import 'enums.dart';

class DiagnosticStep {
  final String id;
  final int index;
  final String title;
  final String description;
  final String? expectedResult;
  final List<String> tools;
  final String? riskNote;
  final String? safetyNote;
  final String? estimatedTime;
  final StepStatus status;
  final String? notes;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const DiagnosticStep({
    required this.id,
    required this.index,
    required this.title,
    required this.description,
    this.expectedResult,
    required this.tools,
    this.riskNote,
    this.safetyNote,
    this.estimatedTime,
    this.status = StepStatus.pending,
    this.notes,
    required this.createdAt,
    this.updatedAt,
  });

  DiagnosticStep copyWith({
    String? id,
    int? index,
    String? title,
    String? description,
    String? expectedResult,
    List<String>? tools,
    String? riskNote,
    String? safetyNote,
    String? estimatedTime,
    StepStatus? status,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DiagnosticStep(
      id: id ?? this.id,
      index: index ?? this.index,
      title: title ?? this.title,
      description: description ?? this.description,
      expectedResult: expectedResult ?? this.expectedResult,
      tools: tools ?? this.tools,
      riskNote: riskNote ?? this.riskNote,
      safetyNote: safetyNote ?? this.safetyNote,
      estimatedTime: estimatedTime ?? this.estimatedTime,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'index': index,
      'title': title,
      'description': description,
      'expected_result': expectedResult,
      'tools': tools,
      'risk_note': riskNote,
      'safety_note': safetyNote,
      'estimated_time': estimatedTime,
      'status': status.toJson(),
      'notes': notes,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt?.millisecondsSinceEpoch,
    };
  }

  factory DiagnosticStep.fromMap(Map<String, dynamic> map) {
    return DiagnosticStep(
      id: map['id'] ?? '',
      index: map['index']?.toInt() ?? 0,
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      expectedResult: map['expected_result'],
      tools: List<String>.from(map['tools'] ?? []),
      riskNote: map['risk_note'],
      safetyNote: map['safety_note'],
      estimatedTime: map['estimated_time'],
      status: map['status'] != null 
          ? StepStatus.fromJson(map['status'])
          : StepStatus.pending,
      notes: map['notes'],
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] ?? 0),
      updatedAt: map['updated_at'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['updated_at'])
          : null,
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory DiagnosticStep.fromJson(dynamic source) {
    if (source is String) {
      return DiagnosticStep.fromMap(json.decode(source));
    } else if (source is Map<String, dynamic>) {
      return DiagnosticStep.fromOpenAIJson(source);
    }
    throw ArgumentError('Invalid source type for DiagnosticStep.fromJson');
  }

  // Special constructor for OpenAI response format
  factory DiagnosticStep.fromOpenAIJson(Map<String, dynamic> json) {
    // Generate a unique UUID if no ID is provided
    final stepId = json['id'] ?? const Uuid().v4();
    
    return DiagnosticStep(
      id: stepId,
      index: json['index'] ?? 0,
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      expectedResult: json['expected_result'],
      tools: [], // Simplified - no tools section
      riskNote: null, // Simplified - no risk notes
      safetyNote: null, // Simplified - no safety notes
      estimatedTime: json['estimated_time'],
      status: StepStatus.pending,
      notes: null,
      createdAt: DateTime.now(),
      updatedAt: null,
    );
  }

  @override
  String toString() {
    return 'DiagnosticStep(id: $id, index: $index, title: $title, status: $status)';
  }

  bool get isCompleted => status == StepStatus.passed || 
                          status == StepStatus.failed || 
                          status == StepStatus.skipped;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
  
    return other is DiagnosticStep &&
      other.id == id &&
      other.index == index &&
      other.title == title &&
      other.description == description &&
      other.expectedResult == expectedResult &&
      other.tools.toString() == tools.toString() &&
      other.riskNote == riskNote &&
      other.safetyNote == safetyNote &&
      other.estimatedTime == estimatedTime &&
      other.status == status &&
      other.notes == notes &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt;
  }

  @override
  int get hashCode {
    return id.hashCode ^
      index.hashCode ^
      title.hashCode ^
      description.hashCode ^
      expectedResult.hashCode ^
      tools.hashCode ^
      riskNote.hashCode ^
      safetyNote.hashCode ^
      estimatedTime.hashCode ^
      status.hashCode ^
      notes.hashCode ^
      createdAt.hashCode ^
      updatedAt.hashCode;
  }

  // Convenience getters for backward compatibility 
  String get detail => description;
  String? get expectation => expectedResult;
}
