import 'dart:convert';

enum StepSelectionStatus {
  available,    // Step can be selected
  selected,     // Step is currently being tested
  completed,    // Step was completed successfully
  failed,       // Step failed or was not helpful
  skipped,      // Step was skipped
}

extension StepSelectionStatusExtension on StepSelectionStatus {
  String get displayName {
    switch (this) {
      case StepSelectionStatus.available:
        return 'Available';
      case StepSelectionStatus.selected:
        return 'Testing';
      case StepSelectionStatus.completed:
        return 'Completed';
      case StepSelectionStatus.failed:
        return 'Failed';
      case StepSelectionStatus.skipped:
        return 'Skipped';
    }
  }

  String get icon {
    switch (this) {
      case StepSelectionStatus.available:
        return '⚪';
      case StepSelectionStatus.selected:
        return '🔍';
      case StepSelectionStatus.completed:
        return '✅'; // Simple white checkmark instead of emoji
      case StepSelectionStatus.failed:
        return '❌';
      case StepSelectionStatus.skipped:
        return '⏭';
    }
  }

  String toJson() => name;

  static StepSelectionStatus fromJson(String json) {
    return StepSelectionStatus.values.firstWhere(
      (status) => status.name == json,
      orElse: () => StepSelectionStatus.available,
    );
  }
}

class StepSelectionState {
  final String stepId;
  final String stepTitle;
  final StepSelectionStatus status;
  final DateTime? selectedAt;
  final DateTime? completedAt;
  final String? notes;
  final Map<String, dynamic>? metadata;

  const StepSelectionState({
    required this.stepId,
    required this.stepTitle,
    this.status = StepSelectionStatus.available,
    this.selectedAt,
    this.completedAt,
    this.notes,
    this.metadata,
  });

  // Factory constructors for common states
  factory StepSelectionState.available(String stepId, String stepTitle) {
    return StepSelectionState(
      stepId: stepId,
      stepTitle: stepTitle,
      status: StepSelectionStatus.available,
    );
  }

  factory StepSelectionState.selected(String stepId, String stepTitle) {
    return StepSelectionState(
      stepId: stepId,
      stepTitle: stepTitle,
      status: StepSelectionStatus.selected,
      selectedAt: DateTime.now(),
    );
  }

  factory StepSelectionState.completed(
    String stepId,
    String stepTitle, {
    String? notes,
  }) {
    return StepSelectionState(
      stepId: stepId,
      stepTitle: stepTitle,
      status: StepSelectionStatus.completed,
      completedAt: DateTime.now(),
      notes: notes,
    );
  }

  factory StepSelectionState.failed(
    String stepId,
    String stepTitle, {
    String? notes,
  }) {
    return StepSelectionState(
      stepId: stepId,
      stepTitle: stepTitle,
      status: StepSelectionStatus.failed,
      completedAt: DateTime.now(),
      notes: notes,
    );
  }

  StepSelectionState copyWith({
    String? stepId,
    String? stepTitle,
    StepSelectionStatus? status,
    DateTime? selectedAt,
    DateTime? completedAt,
    String? notes,
    Map<String, dynamic>? metadata,
  }) {
    return StepSelectionState(
      stepId: stepId ?? this.stepId,
      stepTitle: stepTitle ?? this.stepTitle,
      status: status ?? this.status,
      selectedAt: selectedAt ?? this.selectedAt,
      completedAt: completedAt ?? this.completedAt,
      notes: notes ?? this.notes,
      metadata: metadata ?? this.metadata,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'step_id': stepId,
      'step_title': stepTitle,
      'status': status.toJson(),
      'selected_at': selectedAt?.millisecondsSinceEpoch,
      'completed_at': completedAt?.millisecondsSinceEpoch,
      'notes': notes,
      'metadata': metadata != null ? jsonEncode(metadata!) : null,
    };
  }

  factory StepSelectionState.fromMap(Map<String, dynamic> map) {
    return StepSelectionState(
      stepId: map['step_id'] ?? '',
      stepTitle: map['step_title'] ?? '',
      status: StepSelectionStatusExtension.fromJson(map['status'] ?? 'available'),
      selectedAt: map['selected_at'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['selected_at'])
          : null,
      completedAt: map['completed_at'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['completed_at'])
          : null,
      notes: map['notes'],
      metadata: map['metadata'] != null 
          ? jsonDecode(map['metadata']) as Map<String, dynamic>
          : null,
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory StepSelectionState.fromJson(Map<String, dynamic> json) => 
      StepSelectionState.fromMap(json);

  @override
  String toString() {
    return 'StepSelectionState(stepId: $stepId, stepTitle: $stepTitle, status: $status)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is StepSelectionState &&
        other.stepId == stepId &&
        other.stepTitle == stepTitle &&
        other.status == status &&
        other.selectedAt == selectedAt &&
        other.completedAt == completedAt &&
        other.notes == notes;
  }

  @override
  int get hashCode {
    return stepId.hashCode ^
        stepTitle.hashCode ^
        status.hashCode ^
        selectedAt.hashCode ^
        completedAt.hashCode ^
        notes.hashCode;
  }

  // Helper getters
  bool get isActive => status == StepSelectionStatus.selected;
  bool get isCompleted => 
      status == StepSelectionStatus.completed || 
      status == StepSelectionStatus.failed ||
      status == StepSelectionStatus.skipped;
  bool get canBeSelected => status == StepSelectionStatus.available;
  bool get needsCompletion => status == StepSelectionStatus.selected;

  Duration? get timeSinceSelected {
    if (selectedAt == null) return null;
    return DateTime.now().difference(selectedAt!);
  }

  String get formattedDuration {
    final duration = timeSinceSelected;
    if (duration == null) return '';
    
    if (duration.inMinutes < 1) {
      return '${duration.inSeconds}s';
    } else if (duration.inHours < 1) {
      return '${duration.inMinutes}m';
    } else {
      return '${duration.inHours}h ${duration.inMinutes % 60}m';
    }
  }
}

/// Manages the overall state of step selection for a diagnostic session
class DiagnosticStepSelections {
  final String sessionId;
  final List<StepSelectionState> steps;
  final DateTime createdAt;
  final DateTime? lastUpdated;

  const DiagnosticStepSelections({
    required this.sessionId,
    required this.steps,
    required this.createdAt,
    this.lastUpdated,
  });

  factory DiagnosticStepSelections.empty(String sessionId) {
    return DiagnosticStepSelections(
      sessionId: sessionId,
      steps: [],
      createdAt: DateTime.now(),
    );
  }

  DiagnosticStepSelections copyWith({
    String? sessionId,
    List<StepSelectionState>? steps,
    DateTime? createdAt,
    DateTime? lastUpdated,
  }) {
    return DiagnosticStepSelections(
      sessionId: sessionId ?? this.sessionId,
      steps: steps ?? this.steps,
      createdAt: createdAt ?? this.createdAt,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  DiagnosticStepSelections updateStep(StepSelectionState updatedStep) {
    final updatedSteps = steps.map((step) {
      return step.stepId == updatedStep.stepId ? updatedStep : step;
    }).toList();

    return copyWith(
      steps: updatedSteps,
      lastUpdated: DateTime.now(),
    );
  }

  DiagnosticStepSelections addStep(StepSelectionState newStep) {
    if (steps.any((step) => step.stepId == newStep.stepId)) {
      return updateStep(newStep);
    }

    return copyWith(
      steps: [...steps, newStep],
      lastUpdated: DateTime.now(),
    );
  }

  DiagnosticStepSelections removeStep(String stepId) {
    final filteredSteps = steps.where((step) => step.stepId != stepId).toList();
    return copyWith(
      steps: filteredSteps,
      lastUpdated: DateTime.now(),
    );
  }

  // Helper getters
  List<StepSelectionState> get activeSteps => 
      steps.where((step) => step.isActive).toList();

  List<StepSelectionState> get completedSteps => 
      steps.where((step) => step.isCompleted).toList();

  List<StepSelectionState> get availableSteps => 
      steps.where((step) => step.canBeSelected).toList();

  int get activeCount => activeSteps.length;
  int get completedCount => completedSteps.length;
  int get totalCount => steps.length;

  bool get hasActiveSteps => activeSteps.isNotEmpty;
  bool get hasCompletedSteps => completedSteps.isNotEmpty;

  StepSelectionState? getStep(String stepId) {
    try {
      return steps.firstWhere((step) => step.stepId == stepId);
    } catch (e) {
      return null;
    }
  }

  bool isStepActive(String stepId) {
    final step = getStep(stepId);
    return step?.isActive ?? false;
  }

  bool isStepCompleted(String stepId) {
    final step = getStep(stepId);
    return step?.isCompleted ?? false;
  }

  Map<String, dynamic> toMap() {
    return {
      'session_id': sessionId,
      'steps': steps.map((step) => step.toMap()).toList(),
      'created_at': createdAt.millisecondsSinceEpoch,
      'last_updated': lastUpdated?.millisecondsSinceEpoch,
    };
  }

  factory DiagnosticStepSelections.fromMap(Map<String, dynamic> map) {
    return DiagnosticStepSelections(
      sessionId: map['session_id'] ?? '',
      steps: List<StepSelectionState>.from(
        map['steps']?.map((x) => StepSelectionState.fromMap(x)) ?? [],
      ),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] ?? 0),
      lastUpdated: map['last_updated'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['last_updated'])
          : null,
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory DiagnosticStepSelections.fromJson(Map<String, dynamic> json) => 
      DiagnosticStepSelections.fromMap(json);

  @override
  String toString() {
    return 'DiagnosticStepSelections(sessionId: $sessionId, steps: ${steps.length}, active: $activeCount)';
  }
}
