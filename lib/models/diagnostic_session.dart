import 'dart:convert';
import 'package:uuid/uuid.dart';
import 'vehicle.dart';
import 'diagnostic_step.dart';
import 'enums.dart';

class DiagnosticSession {
  final String id;
  final String? supabaseId; // For cloud sync
  final String? title; // Session title: "VIN: Summary" or "Summary"
  final Vehicle vehicle;
  final List<String> dtcCodes;
  final String symptoms;
  final List<DiagnosticStep> steps;
  final String? finalNotes;
  final SessionStatus status;
  final SyncStatus syncStatus;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? completedAt;

  const DiagnosticSession({
    required this.id,
    this.supabaseId,
    this.title,
    required this.vehicle,
    required this.dtcCodes,
    required this.symptoms,
    required this.steps,
    this.finalNotes,
    this.status = SessionStatus.inProgress,
    this.syncStatus = SyncStatus.localOnly,
    required this.createdAt,
    this.updatedAt,
    this.completedAt,
  });

  DiagnosticSession copyWith({
    String? id,
    String? supabaseId,
    String? title,
    Vehicle? vehicle,
    List<String>? dtcCodes,
    String? symptoms,
    List<DiagnosticStep>? steps,
    String? finalNotes,
    SessionStatus? status,
    SyncStatus? syncStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? completedAt,
  }) {
    return DiagnosticSession(
      id: id ?? this.id,
      supabaseId: supabaseId ?? this.supabaseId,
      title: title ?? this.title,
      vehicle: vehicle ?? this.vehicle,
      dtcCodes: dtcCodes ?? this.dtcCodes,
      symptoms: symptoms ?? this.symptoms,
      steps: steps ?? this.steps,
      finalNotes: finalNotes ?? this.finalNotes,
      status: status ?? this.status,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'supabase_id': supabaseId,
      'title': title,
      'vehicle_data': json.encode(vehicle.toMap()),
      'dtc_codes': json.encode(dtcCodes),
      'symptoms': symptoms,
      'steps_data': json.encode(steps.map((step) => step.toMap()).toList()),
      'final_notes': finalNotes,
      'status': status.toJson(),
      'sync_status': syncStatus.toJson(),
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt?.millisecondsSinceEpoch,
      'completed_at': completedAt?.millisecondsSinceEpoch,
    };
  }

  // Supabase-compatible map (different field names)
  Map<String, dynamic> toSupabaseMap({String? userId, String? shopId}) {
    return {
      'id': id, // Use the session ID directly
      'user_id': userId, // Required for RLS policy
      'shop_id': shopId, // Required for shop association
      'title': title, // Session title
      'vin': vehicle.vin,
      'vehicle_year': vehicle.year,
      'vehicle_make': vehicle.make,
      'vehicle_model': vehicle.model,
      'dtc_codes': dtcCodes,
      'symptoms': symptoms,
      'steps_data': steps.map((step) => step.toMap()).toList(),
      'final_notes': finalNotes,
      'status': status.toJson(),
      'created_at': createdAt.toIso8601String(),
      'updated_at':
          updatedAt?.toUtc().toIso8601String() ??
          DateTime.now().toUtc().toIso8601String(),
    };
  }

  factory DiagnosticSession.fromMap(Map<String, dynamic> map) {
    return DiagnosticSession(
      id: map['id'] ?? '',
      supabaseId: map['supabase_id'],
      title: map['title'],
      vehicle: map['vehicle_data'] != null
          ? Vehicle.fromMap(
              Map<String, dynamic>.from(
                map['vehicle_data'] is String
                    ? json.decode(map['vehicle_data'])
                    : map['vehicle_data'],
              ),
            )
          : const Vehicle(),
      dtcCodes: map['dtc_codes'] != null
          ? List<String>.from(
              map['dtc_codes'] is String
                  ? json.decode(map['dtc_codes'])
                  : map['dtc_codes'],
            )
          : [],
      symptoms: map['symptoms'] ?? '',
      steps: map['steps_data'] != null
          ? (map['steps_data'] is String
                    ? json.decode(map['steps_data']) as List
                    : map['steps_data'] as List)
                .map(
                  (stepMap) => DiagnosticStep.fromMap(
                    Map<String, dynamic>.from(stepMap),
                  ),
                )
                .toList()
          : [],
      finalNotes: map['final_notes'],
      status: map['status'] != null
          ? SessionStatus.fromJson(map['status'])
          : SessionStatus.inProgress,
      syncStatus: map['sync_status'] != null
          ? SyncStatus.fromJson(map['sync_status'])
          : SyncStatus.localOnly,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        map['created_at'] ?? 0,
      ).toLocal(),
      updatedAt: map['updated_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['updated_at']).toLocal()
          : null,
      completedAt: map['completed_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['completed_at']).toLocal()
          : null,
    );
  }

  // From Supabase response
  factory DiagnosticSession.fromSupabaseMap(
    Map<String, dynamic> map, {
    String? localId,
  }) {
    try {
      // Parse steps_data - could be JSON string or already decoded
      List<DiagnosticStep> parsedSteps = [];
      if (map['steps_data'] != null) {
        final stepsData = map['steps_data'];
        if (stepsData is String) {
          // If it's a JSON string, decode it
          final decodedSteps = json.decode(stepsData) as List;
          parsedSteps = decodedSteps
              .map(
                (stepMap) =>
                    DiagnosticStep.fromMap(Map<String, dynamic>.from(stepMap)),
              )
              .toList();
        } else if (stepsData is List) {
          // If it's already a list
          parsedSteps = stepsData
              .map(
                (stepMap) =>
                    DiagnosticStep.fromMap(Map<String, dynamic>.from(stepMap)),
              )
              .toList();
        }
      }

      // Parse created_at - Supabase returns it as ISO 8601 string (UTC)
      DateTime createdAt;
      final createdAtValue = map['created_at'];
      if (createdAtValue is int) {
        createdAt = DateTime.fromMillisecondsSinceEpoch(
          createdAtValue,
        ).toLocal();
      } else if (createdAtValue is String) {
        createdAt = DateTime.parse(createdAtValue).toLocal();
      } else {
        createdAt = DateTime.now();
      }

      // Parse updated_at
      DateTime? updatedAt;
      if (map['updated_at'] != null) {
        final updatedAtValue = map['updated_at'];
        if (updatedAtValue is int) {
          updatedAt = DateTime.fromMillisecondsSinceEpoch(
            updatedAtValue,
          ).toLocal();
        } else if (updatedAtValue is String) {
          updatedAt = DateTime.parse(updatedAtValue).toLocal();
        }
      }

      return DiagnosticSession(
        id: localId ?? map['id'] ?? '',
        supabaseId: map['id'],
        title: map['title'],
        vehicle: Vehicle(
          vin: map['vin'],
          year: map['vehicle_year'],
          make: map['vehicle_make'],
          model: map['vehicle_model'],
        ),
        dtcCodes: List<String>.from(map['dtc_codes'] ?? []),
        symptoms: map['symptoms'] ?? '',
        steps: parsedSteps,
        finalNotes: map['final_notes'],
        status: map['status'] != null
            ? SessionStatus.fromJson(map['status'])
            : SessionStatus.inProgress,
        syncStatus: SyncStatus.synced,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
    } catch (e) {
      print('❌ Error parsing Supabase session: $e');
      print('📋 Map data: $map');
      rethrow;
    }
  }

  String toJson() => json.encode(toMap());

  factory DiagnosticSession.fromJson(String source) =>
      DiagnosticSession.fromMap(json.decode(source));

  @override
  String toString() {
    return 'DiagnosticSession(id: $id, vehicle: $vehicle, status: $status, steps: ${steps.length})';
  }

  // Helper getters
  bool get isCompleted => status == SessionStatus.completed;
  bool get isSynced => syncStatus == SyncStatus.synced;
  bool get needsSync => syncStatus == SyncStatus.pendingSync;

  int get completedStepsCount => steps.where((step) => step.isCompleted).length;

  double get progressPercentage =>
      steps.isEmpty ? 0.0 : (completedStepsCount / steps.length);

  String get dtcCodesString => dtcCodes.join(', ');

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is DiagnosticSession &&
        other.id == id &&
        other.supabaseId == supabaseId &&
        other.title == title &&
        other.vehicle == vehicle &&
        other.dtcCodes.toString() == dtcCodes.toString() &&
        other.symptoms == symptoms &&
        other.steps.toString() == steps.toString() &&
        other.finalNotes == finalNotes &&
        other.status == status &&
        other.syncStatus == syncStatus &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        other.completedAt == completedAt;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        supabaseId.hashCode ^
        title.hashCode ^
        vehicle.hashCode ^
        dtcCodes.hashCode ^
        symptoms.hashCode ^
        steps.hashCode ^
        finalNotes.hashCode ^
        status.hashCode ^
        syncStatus.hashCode ^
        createdAt.hashCode ^
        updatedAt.hashCode ^
        completedAt.hashCode;
  }
}
