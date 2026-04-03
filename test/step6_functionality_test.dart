import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mychanic/models/step_selection_state.dart';
import 'package:mychanic/models/diagnostic_step.dart';
import 'package:mychanic/providers/active_steps_provider.dart';

void main() {
  group('Step Selection State Model Tests', () {
    test('should create available step correctly', () {
      final step = StepSelectionState.available('step_1', 'Check Battery');
      
      expect(step.stepId, equals('step_1'));
      expect(step.stepTitle, equals('Check Battery'));
      expect(step.status, equals(StepSelectionStatus.available));
      expect(step.canBeSelected, isTrue);
      expect(step.isActive, isFalse);
      expect(step.isCompleted, isFalse);
    });

    test('should create selected step correctly', () {
      final step = StepSelectionState.selected('step_1', 'Check Battery');
      
      expect(step.stepId, equals('step_1'));
      expect(step.stepTitle, equals('Check Battery'));
      expect(step.status, equals(StepSelectionStatus.selected));
      expect(step.canBeSelected, isFalse);
      expect(step.isActive, isTrue);
      expect(step.isCompleted, isFalse);
      expect(step.selectedAt, isNotNull);
    });

    test('should create completed step correctly', () {
      final step = StepSelectionState.completed('step_1', 'Check Battery', notes: 'Battery voltage good');
      
      expect(step.stepId, equals('step_1'));
      expect(step.stepTitle, equals('Check Battery'));
      expect(step.status, equals(StepSelectionStatus.completed));
      expect(step.canBeSelected, isFalse);
      expect(step.isActive, isFalse);
      expect(step.isCompleted, isTrue);
      expect(step.notes, equals('Battery voltage good'));
      expect(step.completedAt, isNotNull);
    });

    test('should create failed step correctly', () {
      final step = StepSelectionState.failed('step_1', 'Check Battery', notes: 'Battery dead');
      
      expect(step.stepId, equals('step_1'));
      expect(step.stepTitle, equals('Check Battery'));
      expect(step.status, equals(StepSelectionStatus.failed));
      expect(step.canBeSelected, isFalse);
      expect(step.isActive, isFalse);
      expect(step.isCompleted, isTrue);
      expect(step.notes, equals('Battery dead'));
      expect(step.completedAt, isNotNull);
    });

    test('should handle step serialization correctly', () {
      final step = StepSelectionState.selected('step_1', 'Check Battery');
      final map = step.toMap();
      final restored = StepSelectionState.fromMap(map);
      
      expect(restored.stepId, equals(step.stepId));
      expect(restored.stepTitle, equals(step.stepTitle));
      expect(restored.status, equals(step.status));
      expect(restored.selectedAt?.millisecondsSinceEpoch, equals(step.selectedAt?.millisecondsSinceEpoch));
    });

    test('should calculate time since selected correctly', () {
      final step = StepSelectionState.selected('step_1', 'Check Battery');
      
      // Wait a small amount to ensure duration is measurable
      expect(step.timeSinceSelected, isNotNull);
      expect(step.formattedDuration, isNotEmpty);
    });

    test('should handle status enum correctly', () {
      expect(StepSelectionStatus.available.displayName, equals('Available'));
      expect(StepSelectionStatus.selected.displayName, equals('Testing'));
      expect(StepSelectionStatus.completed.displayName, equals('Completed'));
      expect(StepSelectionStatus.failed.displayName, equals('Failed'));
      expect(StepSelectionStatus.skipped.displayName, equals('Skipped'));
      
      expect(StepSelectionStatus.available.icon, equals('⚪'));
      expect(StepSelectionStatus.selected.icon, equals('🔍'));
      expect(StepSelectionStatus.completed.icon, equals('✅'));
      expect(StepSelectionStatus.failed.icon, equals('❌'));
      expect(StepSelectionStatus.skipped.icon, equals('⏭'));
    });
  });

  group('Diagnostic Step Selections Collection Tests', () {
    test('should create empty selections correctly', () {
      final selections = DiagnosticStepSelections.empty('session_1');
      
      expect(selections.sessionId, equals('session_1'));
      expect(selections.steps, isEmpty);
      expect(selections.totalCount, equals(0));
      expect(selections.activeCount, equals(0));
      expect(selections.completedCount, equals(0));
      expect(selections.hasActiveSteps, isFalse);
      expect(selections.hasCompletedSteps, isFalse);
    });

    test('should add steps correctly', () {
      var selections = DiagnosticStepSelections.empty('session_1');
      final step = StepSelectionState.available('step_1', 'Check Battery');
      
      selections = selections.addStep(step);
      
      expect(selections.steps.length, equals(1));
      expect(selections.getStep('step_1'), equals(step));
    });

    test('should update existing steps correctly', () {
      var selections = DiagnosticStepSelections.empty('session_1');
      final step = StepSelectionState.available('step_1', 'Check Battery');
      selections = selections.addStep(step);
      
      final updatedStep = step.copyWith(status: StepSelectionStatus.selected);
      selections = selections.updateStep(updatedStep);
      
      expect(selections.steps.length, equals(1));
      expect(selections.getStep('step_1')?.status, equals(StepSelectionStatus.selected));
    });

    test('should remove steps correctly', () {
      var selections = DiagnosticStepSelections.empty('session_1');
      final step = StepSelectionState.available('step_1', 'Check Battery');
      selections = selections.addStep(step);
      
      selections = selections.removeStep('step_1');
      
      expect(selections.steps, isEmpty);
      expect(selections.getStep('step_1'), isNull);
    });

    test('should track active and completed steps correctly', () {
      var selections = DiagnosticStepSelections.empty('session_1');
      
      final step1 = StepSelectionState.selected('step_1', 'Check Battery');
      final step2 = StepSelectionState.completed('step_2', 'Check Alternator');
      final step3 = StepSelectionState.available('step_3', 'Check Starter');
      
      selections = selections.addStep(step1);
      selections = selections.addStep(step2);
      selections = selections.addStep(step3);
      
      expect(selections.activeSteps.length, equals(1));
      expect(selections.completedSteps.length, equals(1));
      expect(selections.availableSteps.length, equals(1));
      expect(selections.activeCount, equals(1));
      expect(selections.completedCount, equals(1));
      expect(selections.hasActiveSteps, isTrue);
      expect(selections.hasCompletedSteps, isTrue);
    });

    test('should handle step status checks correctly', () {
      var selections = DiagnosticStepSelections.empty('session_1');
      final step = StepSelectionState.selected('step_1', 'Check Battery');
      selections = selections.addStep(step);
      
      expect(selections.isStepActive('step_1'), isTrue);
      expect(selections.isStepCompleted('step_1'), isFalse);
      expect(selections.isStepActive('nonexistent'), isFalse);
    });
  });

  group('Active Steps Provider Tests', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    test('should initialize with empty state', () {
      final selections = container.read(activeStepsProvider);
      
      expect(selections.sessionId, isEmpty);
      expect(selections.steps, isEmpty);
      expect(selections.totalCount, equals(0));
    });

    test('should initialize session with diagnostic steps', () {
      final diagnosticSteps = <DiagnosticStep>[
        DiagnosticStep(
          id: 'step_1',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'step_2',
          index: 2,
          title: 'Check Alternator',
          description: 'Test alternator output',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_1', diagnosticSteps);
      final selections = container.read(activeStepsProvider);
      
      expect(selections.sessionId, equals('session_1'));
      expect(selections.steps.length, equals(2));
      expect(selections.availableSteps.length, equals(2));
    });

    test('should select and deselect steps correctly', () {
      final diagnosticSteps = [
        DiagnosticStep(
          id: 'step_1',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_1', diagnosticSteps);
      
      // Select step
      container.read(activeStepsProvider.notifier).selectStep('step_1');
      var selections = container.read(activeStepsProvider);
      expect(selections.isStepActive('step_1'), isTrue);
      expect(selections.activeCount, equals(1));
      
      // Deselect step
      container.read(activeStepsProvider.notifier).deselectStep('step_1');
      selections = container.read(activeStepsProvider);
      expect(selections.isStepActive('step_1'), isFalse);
      expect(selections.activeCount, equals(0));
    });

    test('should complete steps correctly', () {
      final diagnosticSteps = [
        DiagnosticStep(
          id: 'step_1',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_1', diagnosticSteps);
      container.read(activeStepsProvider.notifier).selectStep('step_1');
      container.read(activeStepsProvider.notifier).completeStep('step_1', notes: 'Battery good');
      
      final selections = container.read(activeStepsProvider);
      expect(selections.isStepCompleted('step_1'), isTrue);
      expect(selections.completedCount, equals(1));
      expect(selections.getStep('step_1')?.notes, equals('Battery good'));
    });

    test('should fail steps correctly', () {
      final diagnosticSteps = [
        DiagnosticStep(
          id: 'step_1',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_1', diagnosticSteps);
      container.read(activeStepsProvider.notifier).selectStep('step_1');
      container.read(activeStepsProvider.notifier).failStep('step_1', notes: 'Battery dead');
      
      final selections = container.read(activeStepsProvider);
      expect(selections.isStepCompleted('step_1'), isTrue);
      expect(selections.getStep('step_1')?.status, equals(StepSelectionStatus.failed));
      expect(selections.getStep('step_1')?.notes, equals('Battery dead'));
    });

    test('should skip steps correctly', () {
      final diagnosticSteps = [
        DiagnosticStep(
          id: 'step_1',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_1', diagnosticSteps);
      container.read(activeStepsProvider.notifier).skipStep('step_1', notes: 'Already checked');
      
      final selections = container.read(activeStepsProvider);
      expect(selections.getStep('step_1')?.status, equals(StepSelectionStatus.skipped));
      expect(selections.getStep('step_1')?.notes, equals('Already checked'));
    });

    test('should toggle step selection correctly', () {
      final diagnosticSteps = [
        DiagnosticStep(
          id: 'step_1',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_1', diagnosticSteps);
      
      // Toggle from available to selected
      container.read(activeStepsProvider.notifier).toggleStepSelection('step_1');
      var selections = container.read(activeStepsProvider);
      expect(selections.isStepActive('step_1'), isTrue);
      
      // Toggle from selected to available
      container.read(activeStepsProvider.notifier).toggleStepSelection('step_1');
      selections = container.read(activeStepsProvider);
      expect(selections.isStepActive('step_1'), isFalse);
    });

    test('should provide active steps context correctly', () {
      final diagnosticSteps = <DiagnosticStep>[
        DiagnosticStep(
          id: 'step_1',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'step_2',
          index: 2,
          title: 'Check Alternator',
          description: 'Test alternator output',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_1', diagnosticSteps);
      container.read(activeStepsProvider.notifier).selectStep('step_1');
      
      final context = container.read(activeStepsProvider.notifier).getActiveStepsContext();
      
      expect(context['has_active_steps'], isTrue);
      expect(context['active_steps_count'], equals(1));
      expect(context['active_steps'], hasLength(1));
      expect(context['context_message'], contains('Check Battery'));
    });

    test('should provide progress summary correctly', () {
      final diagnosticSteps = <DiagnosticStep>[
        DiagnosticStep(
          id: 'step_1',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'step_2',
          index: 2,
          title: 'Check Alternator',
          description: 'Test alternator output',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_1', diagnosticSteps);
      container.read(activeStepsProvider.notifier).selectStep('step_1');
      container.read(activeStepsProvider.notifier).completeStep('step_2');
      
      final summary = container.read(activeStepsProvider.notifier).getProgressSummary();
      
      expect(summary['total_steps'], equals(2));
      expect(summary['active_steps'], equals(1));
      expect(summary['completed_steps'], equals(1));
      expect(summary['completion_percentage'], equals(50));
      expect(summary['has_active_work'], isTrue);
    });

    test('should reset all steps correctly', () {
      final diagnosticSteps = [
        DiagnosticStep(
          id: 'step_1',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_1', diagnosticSteps);
      container.read(activeStepsProvider.notifier).selectStep('step_1');
      container.read(activeStepsProvider.notifier).resetAllSteps();
      
      final selections = container.read(activeStepsProvider);
      expect(selections.activeCount, equals(0));
      expect(selections.availableSteps.length, equals(1));
    });

    test('should clear session correctly', () {
      final diagnosticSteps = [
        DiagnosticStep(
          id: 'step_1',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_1', diagnosticSteps);
      container.read(activeStepsProvider.notifier).clearSession();
      
      final selections = container.read(activeStepsProvider);
      expect(selections.sessionId, isEmpty);
      expect(selections.steps, isEmpty);
    });
  });

  group('Step Context Service Tests', () {
    late List<DiagnosticStep> diagnosticSteps;
    late List<StepSelectionState> activeSteps;
    late List<StepSelectionState> completedSteps;

    setUp(() {
      diagnosticSteps = <DiagnosticStep>[
        DiagnosticStep(
          id: 'step_1',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          expectedResult: '12.6V at rest',
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'step_2',
          index: 2,
          title: 'Check Alternator',
          description: 'Test alternator output',
          tools: ['Multimeter'],
          expectedResult: '13.5-14.5V while running',
          createdAt: DateTime.now(),
        ),
      ];

      activeSteps = [
        StepSelectionState.selected('step_1', 'Check Battery'),
      ];

      completedSteps = [
        StepSelectionState.completed('step_2', 'Check Alternator', notes: 'Output good'),
      ];
    });
  });

  group('Integration Tests', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    test('should handle complete diagnostic workflow', () {
      final diagnosticSteps = [
        DiagnosticStep(
          id: 'step_1',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'step_2',
          index: 2,
          title: 'Check Alternator',
          description: 'Test alternator output',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'step_3',
          index: 3,
          title: 'Check Starter',
          description: 'Test starter draw',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      // Initialize session
      container.read(activeStepsProvider.notifier).initializeSession('session_1', diagnosticSteps);
      var selections = container.read(activeStepsProvider);
      expect(selections.availableSteps.length, equals(3));

      // Select and work on first step
      container.read(activeStepsProvider.notifier).selectStep('step_1');
      selections = container.read(activeStepsProvider);
      expect(selections.activeCount, equals(1));

      // Complete first step
      container.read(activeStepsProvider.notifier).completeStep('step_1', notes: 'Battery good');
      selections = container.read(activeStepsProvider);
      expect(selections.completedCount, equals(1));
      expect(selections.activeCount, equals(0));

      // Select second step
      container.read(activeStepsProvider.notifier).selectStep('step_2');
      selections = container.read(activeStepsProvider);
      expect(selections.activeCount, equals(1));

      // Fail second step
      container.read(activeStepsProvider.notifier).failStep('step_2', notes: 'Alternator not charging');
      selections = container.read(activeStepsProvider);
      expect(selections.completedCount, equals(2));
      expect(selections.completedSteps.where((s) => s.status == StepSelectionStatus.failed).length, equals(1));

      // Skip third step
      container.read(activeStepsProvider.notifier).skipStep('step_3', notes: 'Not needed');
      selections = container.read(activeStepsProvider);
      expect(selections.completedCount, equals(3));
      expect(selections.availableSteps.length, equals(0));

      // Verify progress summary
      final summary = container.read(activeStepsProvider.notifier).getProgressSummary();
      expect(summary['completion_percentage'], equals(100));
      expect(summary['has_active_work'], isFalse);
    });

    test('should provide correct context throughout workflow', () {
      final diagnosticSteps = <DiagnosticStep>[
        DiagnosticStep(
          id: 'step_1',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'step_2',
          index: 2,
          title: 'Check Alternator',
          description: 'Test alternator output',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_1', diagnosticSteps);
      
      // Initially no active steps
      var context = container.read(activeStepsProvider.notifier).getActiveStepsContext();
      expect(context['has_active_steps'], isFalse);

      // Select a step
      container.read(activeStepsProvider.notifier).selectStep('step_1');
      context = container.read(activeStepsProvider.notifier).getActiveStepsContext();
      expect(context['has_active_steps'], isTrue);
      expect(context['active_steps_count'], equals(1));

      // Complete the step
      container.read(activeStepsProvider.notifier).completeStep('step_1');
      context = container.read(activeStepsProvider.notifier).getActiveStepsContext();
      expect(context['has_active_steps'], isFalse);

      // Verify progress
      final summary = container.read(activeStepsProvider.notifier).getProgressSummary();
      expect(summary['completion_percentage'], equals(50));
    });
  });
}


