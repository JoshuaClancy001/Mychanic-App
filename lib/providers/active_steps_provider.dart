import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/step_selection_state.dart';
import '../models/diagnostic_step.dart';
import '../models/diagnostic_session.dart';
import '../models/enums.dart';
import '../services/database_service.dart';
import 'database_provider.dart';

class ActiveStepsNotifier extends StateNotifier<DiagnosticStepSelections> {
  final Ref ref;
  
  ActiveStepsNotifier(this.ref) : super(DiagnosticStepSelections.empty(''));

  /// Initialize step selections for a new diagnostic session
  void initializeSession(String sessionId, List<DiagnosticStep> diagnosticSteps) {
    final stepSelections = diagnosticSteps.map((step) {
      // Restore the actual status from the diagnostic step
      StepSelectionStatus selectionStatus;
      switch (step.status) {
        case StepStatus.passed:
          selectionStatus = StepSelectionStatus.completed;
          break;
        case StepStatus.failed:
          selectionStatus = StepSelectionStatus.failed;
          break;
        case StepStatus.skipped:
          selectionStatus = StepSelectionStatus.skipped;
          break;
        case StepStatus.pending:
        default:
          selectionStatus = StepSelectionStatus.available;
      }
      
      return StepSelectionState(
        stepId: step.id,
        stepTitle: step.title,
        status: selectionStatus,
        completedAt: step.updatedAt ?? (step.isCompleted ? step.createdAt : null),
        notes: step.notes,
      );
    }).toList();

    state = DiagnosticStepSelections(
      sessionId: sessionId,
      steps: stepSelections,
      createdAt: DateTime.now(),
    );
  }

  /// Restore step selections from a saved session (without triggering database saves)
  void restoreStepSelections(List<StepSelectionState> savedSelections) {
    // Merge saved selections with current state
    final updatedSteps = state.steps.map((currentStep) {
      // Find matching saved selection
      final savedSelection = savedSelections.where((s) => s.stepId == currentStep.stepId).firstOrNull;
      
      // If we have a saved selection for this step, use it; otherwise keep current
      return savedSelection ?? currentStep;
    }).toList();
    
    state = state.copyWith(
      steps: updatedSteps,
      lastUpdated: DateTime.now(),
    );
  }

  /// Select a step for testing
  void selectStep(String stepId) async {
    final currentStep = state.getStep(stepId);
    if (currentStep == null || !currentStep.canBeSelected) {
      return; // Can't select this step
    }

    final selectedStep = currentStep.copyWith(
      status: StepSelectionStatus.selected,
      selectedAt: DateTime.now(),
    );

    state = state.updateStep(selectedStep);
    
    // Update session with current step selections
    await _updateSessionStepSelections();
  }
  
  /// Update the session's step selections (all active, completed, failed steps)
  /// NOTE: Step selections are now tracked separately in Supabase step_ratings table
  /// This method is kept for local state tracking but no longer saves to session model
  Future<void> _updateSessionStepSelections() async {
    // Step selections are now saved directly to Supabase in chat_screen.dart
    // No need to update the session model anymore
    return;
  }

  /// Deselect a step (return to available)
  void deselectStep(String stepId) async {
    final currentStep = state.getStep(stepId);
    if (currentStep == null) {
      return; // Step not found
    }

    // Allow resetting completed, failed, or skipped steps back to available
    if (currentStep.status == StepSelectionStatus.available) {
      return; // Already available, nothing to do
    }

    final deselectedStep = currentStep.copyWith(
      status: StepSelectionStatus.available,
      selectedAt: null,
      completedAt: null,
      notes: null, // Clear notes when resetting
    );

    state = state.updateStep(deselectedStep);
    
    // Update the actual diagnostic step in the database
    await _updateStepInDatabase(stepId, StepStatus.pending, null);
    
    // Update session with new step selections
    await _updateSessionStepSelections();
  }

  /// Mark a step as completed successfully
  void completeStep(String stepId, {String? notes}) async {
    final currentStep = state.getStep(stepId);
    if (currentStep == null) return;

    final completedStep = currentStep.copyWith(
      status: StepSelectionStatus.completed,
      completedAt: DateTime.now(),
      notes: notes,
    );

    state = state.updateStep(completedStep);
    
    // Update the actual diagnostic step in the database
    await _updateStepInDatabase(stepId, StepStatus.passed, notes);
    
    // Update session with new step selections
    await _updateSessionStepSelections();
  }

  /// Mark a step as failed or not helpful
  void failStep(String stepId, {String? notes}) async {
    final currentStep = state.getStep(stepId);
    if (currentStep == null) return;

    final failedStep = currentStep.copyWith(
      status: StepSelectionStatus.failed,
      completedAt: DateTime.now(),
      notes: notes,
    );

    state = state.updateStep(failedStep);
    
    // Update the actual diagnostic step in the database
    await _updateStepInDatabase(stepId, StepStatus.failed, notes);
    
    // Update session with new step selections
    await _updateSessionStepSelections();
  }

  /// Skip a step entirely
  void skipStep(String stepId, {String? notes}) async {
    final currentStep = state.getStep(stepId);
    if (currentStep == null) return;

    final skippedStep = currentStep.copyWith(
      status: StepSelectionStatus.skipped,
      completedAt: DateTime.now(),
      notes: notes,
    );

    state = state.updateStep(skippedStep);
    
    // Update the actual diagnostic step in the database
    await _updateStepInDatabase(stepId, StepStatus.skipped, notes);
    
    // Update session with new step selections
    await _updateSessionStepSelections();
  }

  /// Add notes to a step
  void addNotes(String stepId, String notes) async {
    final currentStep = state.getStep(stepId);
    if (currentStep == null) return;

    final updatedStep = currentStep.copyWith(notes: notes);
    state = state.updateStep(updatedStep);
    
    // Update session with new step selections
    await _updateSessionStepSelections();
  }

  /// Reset all ACTIVE steps to available state (don't touch completed/failed/skipped)
  void resetAllSteps() async {
    final resetSteps = state.steps.map((step) {
      // Only reset steps that are currently selected (active/testing)
      if (step.status == StepSelectionStatus.selected) {
        return step.copyWith(
          status: StepSelectionStatus.available,
          selectedAt: null,
          completedAt: null,
          notes: null,
        );
      }
      // Keep completed, failed, and skipped steps as they are
      return step;
    }).toList();

    state = state.copyWith(
      steps: resetSteps,
      lastUpdated: DateTime.now(),
    );
    
    // Update session with new step selections
    await _updateSessionStepSelections();
  }

  /// Clear the entire session
  void clearSession() {
    state = DiagnosticStepSelections.empty('');
  }

  /// Toggle step selection (select if available, deselect if selected)
  void toggleStepSelection(String stepId) {
    final currentStep = state.getStep(stepId);
    if (currentStep == null) return;

    if (currentStep.canBeSelected) {
      selectStep(stepId);
    } else if (currentStep.isActive) {
      deselectStep(stepId);
    }
  }

  /// Get formatted context for AI about active steps
  Map<String, dynamic> getActiveStepsContext() {
    final activeSteps = state.activeSteps;
    
    if (activeSteps.isEmpty) {
      return {
        'has_active_steps': false,
        'active_steps_count': 0,
        'active_steps': [],
        'context_message': 'No diagnostic steps are currently being tested.',
      };
    }

    return {
      'has_active_steps': true,
      'active_steps_count': activeSteps.length,
      'active_steps': activeSteps.map((step) => {
        'step_id': step.stepId,
        'step_title': step.stepTitle,
        'status': step.status.displayName,
        'duration': step.formattedDuration,
        'selected_at': step.selectedAt?.toIso8601String(),
        'notes': step.notes,
      }).toList(),
      'context_message': activeSteps.length == 1
          ? 'User is currently testing: ${activeSteps.first.stepTitle}'
          : 'User is currently testing ${activeSteps.length} steps: ${activeSteps.map((s) => s.stepTitle).join(", ")}',
    };
  }

  /// Get summary of all step progress
  Map<String, dynamic> getProgressSummary() {
    return {
      'total_steps': state.totalCount,
      'active_steps': state.activeCount,
      'completed_steps': state.completedCount,
      'available_steps': state.availableSteps.length,
      'completion_percentage': state.totalCount > 0 
          ? (state.completedCount / state.totalCount * 100).round()
          : 0,
      'has_active_work': state.hasActiveSteps,
      'session_id': state.sessionId,
      'last_updated': state.lastUpdated?.toIso8601String(),
    };
  }

  /// Check if any steps need attention (selected for too long)
  List<StepSelectionState> getStepsNeedingAttention({
    Duration maxDuration = const Duration(minutes: 30),
  }) {
    return state.activeSteps.where((step) {
      final duration = step.timeSinceSelected;
      return duration != null && duration > maxDuration;
    }).toList();
  }
  
  /// Update a step's status in the database
  Future<void> _updateStepInDatabase(String stepId, StepStatus newStatus, String? notes) async {
    if (state.sessionId.isEmpty) return;
    
    try {
      final databaseService = ref.read(databaseServiceProvider);
      
      // Get the current session from database
      final sessions = await databaseService.getAllSessions();
      final session = sessions.firstWhere(
        (s) => s.id == state.sessionId,
        orElse: () => throw Exception('Session not found'),
      );
      
      // Update the specific step in the steps list
      final updatedSteps = session.steps.map((step) {
        if (step.id == stepId) {
          return step.copyWith(
            status: newStatus,
            notes: notes,
            updatedAt: DateTime.now(),
          );
        }
        return step;
      }).toList();
      
      // Save the updated session back to database
      final updatedSession = session.copyWith(
        steps: updatedSteps,
        updatedAt: DateTime.now(),
      );
      
      await databaseService.upsertSession(updatedSession);
    } catch (e) {
      // Error updating step
    }
  }
}

// Provider instances
final activeStepsProvider = StateNotifierProvider<ActiveStepsNotifier, DiagnosticStepSelections>((ref) {
  return ActiveStepsNotifier(ref);
});

// Convenience providers for specific data
final activeStepsListProvider = Provider<List<StepSelectionState>>((ref) {
  return ref.watch(activeStepsProvider).activeSteps;
});

final completedStepsListProvider = Provider<List<StepSelectionState>>((ref) {
  return ref.watch(activeStepsProvider).completedSteps;
});

final availableStepsListProvider = Provider<List<StepSelectionState>>((ref) {
  return ref.watch(activeStepsProvider).availableSteps;
});

final hasActiveStepsProvider = Provider<bool>((ref) {
  return ref.watch(activeStepsProvider).hasActiveSteps;
});

final stepProgressSummaryProvider = Provider<Map<String, dynamic>>((ref) {
  return ref.watch(activeStepsProvider.notifier).getProgressSummary();
});

final activeStepsContextProvider = Provider<Map<String, dynamic>>((ref) {
  return ref.watch(activeStepsProvider.notifier).getActiveStepsContext();
});

// Provider for getting a specific step's state
final stepSelectionStateProvider = Provider.family<StepSelectionState?, String>((ref, stepId) {
  return ref.watch(activeStepsProvider).getStep(stepId);
});

// Provider for checking if a specific step is active
final isStepActiveProvider = Provider.family<bool, String>((ref, stepId) {
  return ref.watch(activeStepsProvider).isStepActive(stepId);
});

// Provider for checking if a specific step is completed
final isStepCompletedProvider = Provider.family<bool, String>((ref, stepId) {
  return ref.watch(activeStepsProvider).isStepCompleted(stepId);
});
