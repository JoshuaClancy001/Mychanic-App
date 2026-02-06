import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mychanic/models/step_selection_state.dart';
import 'package:mychanic/models/diagnostic_step.dart';
import 'package:mychanic/providers/active_steps_provider.dart';

void main() {
  group('Step 6 Button Actions - Individual Card Tests', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    test('should handle button actions for individual steps with unique IDs', () {
      // Create steps with guaranteed unique IDs
      final diagnosticSteps = <DiagnosticStep>[
        DiagnosticStep(
          id: 'unique_step_001',
          index: 1,
          title: 'Check Battery',
          description: 'Test battery voltage',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'unique_step_002',
          index: 2,
          title: 'Check Alternator',
          description: 'Test alternator output',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'unique_step_003',
          index: 3,
          title: 'Check Starter',
          description: 'Test starter draw',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      // Initialize session
      container.read(activeStepsProvider.notifier).initializeSession('session_1', diagnosticSteps);
      
      // Verify all steps start as available
      var selections = container.read(activeStepsProvider);
      expect(selections.steps.length, equals(3));
      expect(selections.availableSteps.length, equals(3));
      expect(selections.activeSteps.length, equals(0));
      expect(selections.completedSteps.length, equals(0));

      // Test selecting step 1 only
      container.read(activeStepsProvider.notifier).selectStep('unique_step_001');
      selections = container.read(activeStepsProvider);
      
      expect(selections.isStepActive('unique_step_001'), isTrue);
      expect(selections.isStepActive('unique_step_002'), isFalse);
      expect(selections.isStepActive('unique_step_003'), isFalse);
      expect(selections.activeSteps.length, equals(1));

      // Test selecting step 2 (multiple active steps)
      container.read(activeStepsProvider.notifier).selectStep('unique_step_002');
      selections = container.read(activeStepsProvider);
      
      expect(selections.isStepActive('unique_step_001'), isTrue);
      expect(selections.isStepActive('unique_step_002'), isTrue);
      expect(selections.isStepActive('unique_step_003'), isFalse);
      expect(selections.activeSteps.length, equals(2));

      // Test completing step 1 only
      container.read(activeStepsProvider.notifier).completeStep('unique_step_001', notes: 'Battery is good');
      selections = container.read(activeStepsProvider);
      
      expect(selections.isStepCompleted('unique_step_001'), isTrue);
      expect(selections.isStepActive('unique_step_002'), isTrue);
      expect(selections.isStepActive('unique_step_003'), isFalse);
      expect(selections.activeSteps.length, equals(1));
      expect(selections.completedSteps.length, equals(1));
      expect(selections.getStep('unique_step_001')?.notes, equals('Battery is good'));

      // Test failing step 2 only
      container.read(activeStepsProvider.notifier).failStep('unique_step_002', notes: 'Alternator not working');
      selections = container.read(activeStepsProvider);
      
      expect(selections.isStepCompleted('unique_step_001'), isTrue);
      expect(selections.isStepCompleted('unique_step_002'), isTrue);
      expect(selections.isStepActive('unique_step_003'), isFalse);
      expect(selections.getStep('unique_step_002')?.status, equals(StepSelectionStatus.failed));
      expect(selections.getStep('unique_step_002')?.notes, equals('Alternator not working'));
      expect(selections.activeSteps.length, equals(0));
      expect(selections.completedSteps.length, equals(2));

      // Test skipping step 3
      container.read(activeStepsProvider.notifier).skipStep('unique_step_003', notes: 'Not needed for this issue');
      selections = container.read(activeStepsProvider);
      
      expect(selections.getStep('unique_step_003')?.status, equals(StepSelectionStatus.skipped));
      expect(selections.getStep('unique_step_003')?.notes, equals('Not needed for this issue'));
      expect(selections.completedSteps.length, equals(3));
      expect(selections.availableSteps.length, equals(0));

      // Verify individual step states are correct
      expect(selections.getStep('unique_step_001')?.status, equals(StepSelectionStatus.completed));
      expect(selections.getStep('unique_step_002')?.status, equals(StepSelectionStatus.failed));
      expect(selections.getStep('unique_step_003')?.status, equals(StepSelectionStatus.skipped));
    });

    test('should handle button actions independently when steps have similar names', () {
      // Create steps with similar names but unique IDs
      final diagnosticSteps = <DiagnosticStep>[
        DiagnosticStep(
          id: 'step_battery_check_1',
          index: 1,
          title: 'Check Battery Voltage',
          description: 'Test battery voltage at rest',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'step_battery_check_2',
          index: 2,
          title: 'Check Battery Load',
          description: 'Test battery under load',
          tools: ['Load Tester'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_2', diagnosticSteps);
      
      // Select both steps
      container.read(activeStepsProvider.notifier).selectStep('step_battery_check_1');
      container.read(activeStepsProvider.notifier).selectStep('step_battery_check_2');
      
      var selections = container.read(activeStepsProvider);
      expect(selections.activeSteps.length, equals(2));

      // Complete only the first step
      container.read(activeStepsProvider.notifier).completeStep('step_battery_check_1');
      selections = container.read(activeStepsProvider);
      
      expect(selections.isStepCompleted('step_battery_check_1'), isTrue);
      expect(selections.isStepActive('step_battery_check_2'), isTrue);
      expect(selections.activeSteps.length, equals(1));
      expect(selections.completedSteps.length, equals(1));
    });

    test('should handle deselection correctly for individual steps', () {
      final diagnosticSteps = <DiagnosticStep>[
        DiagnosticStep(
          id: 'deselect_test_1',
          index: 1,
          title: 'First Test',
          description: 'First test step',
          tools: ['Tool1'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'deselect_test_2',
          index: 2,
          title: 'Second Test',
          description: 'Second test step',
          tools: ['Tool2'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_3', diagnosticSteps);
      
      // Select both steps
      container.read(activeStepsProvider.notifier).selectStep('deselect_test_1');
      container.read(activeStepsProvider.notifier).selectStep('deselect_test_2');
      
      var selections = container.read(activeStepsProvider);
      expect(selections.activeSteps.length, equals(2));

      // Deselect only the first step
      container.read(activeStepsProvider.notifier).deselectStep('deselect_test_1');
      selections = container.read(activeStepsProvider);
      
      expect(selections.isStepActive('deselect_test_1'), isFalse);
      expect(selections.isStepActive('deselect_test_2'), isTrue);
      expect(selections.activeSteps.length, equals(1));
      expect(selections.getStep('deselect_test_1')?.status, equals(StepSelectionStatus.available));
    });

    test('should handle toggle selection correctly for individual steps', () {
      final diagnosticSteps = <DiagnosticStep>[
        DiagnosticStep(
          id: 'toggle_test_1',
          index: 1,
          title: 'Toggle Test 1',
          description: 'First toggle test',
          tools: ['Tool1'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'toggle_test_2',
          index: 2,
          title: 'Toggle Test 2',
          description: 'Second toggle test',
          tools: ['Tool2'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_4', diagnosticSteps);
      
      // Toggle step 1 on
      container.read(activeStepsProvider.notifier).toggleStepSelection('toggle_test_1');
      var selections = container.read(activeStepsProvider);
      expect(selections.isStepActive('toggle_test_1'), isTrue);
      expect(selections.isStepActive('toggle_test_2'), isFalse);

      // Toggle step 2 on (both should be active)
      container.read(activeStepsProvider.notifier).toggleStepSelection('toggle_test_2');
      selections = container.read(activeStepsProvider);
      expect(selections.isStepActive('toggle_test_1'), isTrue);
      expect(selections.isStepActive('toggle_test_2'), isTrue);

      // Toggle step 1 off (only step 2 should be active)
      container.read(activeStepsProvider.notifier).toggleStepSelection('toggle_test_1');
      selections = container.read(activeStepsProvider);
      expect(selections.isStepActive('toggle_test_1'), isFalse);
      expect(selections.isStepActive('toggle_test_2'), isTrue);
      expect(selections.activeSteps.length, equals(1));
    });

    test('should handle notes addition for individual steps', () {
      final diagnosticSteps = <DiagnosticStep>[
        DiagnosticStep(
          id: 'notes_test_1',
          index: 1,
          title: 'Notes Test 1',
          description: 'First notes test',
          tools: ['Tool1'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'notes_test_2',
          index: 2,
          title: 'Notes Test 2',
          description: 'Second notes test',
          tools: ['Tool2'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_5', diagnosticSteps);
      
      // Add notes to step 1 only
      container.read(activeStepsProvider.notifier).addNotes('notes_test_1', 'Notes for step 1');
      var selections = container.read(activeStepsProvider);
      
      expect(selections.getStep('notes_test_1')?.notes, equals('Notes for step 1'));
      expect(selections.getStep('notes_test_2')?.notes, isNull);

      // Add different notes to step 2
      container.read(activeStepsProvider.notifier).addNotes('notes_test_2', 'Notes for step 2');
      selections = container.read(activeStepsProvider);
      
      expect(selections.getStep('notes_test_1')?.notes, equals('Notes for step 1'));
      expect(selections.getStep('notes_test_2')?.notes, equals('Notes for step 2'));
    });

    test('should maintain correct state when mixing different actions on different steps', () {
      final diagnosticSteps = <DiagnosticStep>[
        DiagnosticStep(
          id: 'mixed_test_1',
          index: 1,
          title: 'Mixed Test 1',
          description: 'First mixed test',
          tools: ['Tool1'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'mixed_test_2',
          index: 2,
          title: 'Mixed Test 2',
          description: 'Second mixed test',
          tools: ['Tool2'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'mixed_test_3',
          index: 3,
          title: 'Mixed Test 3',
          description: 'Third mixed test',
          tools: ['Tool3'],
          createdAt: DateTime.now(),
        ),
      ];

      container.read(activeStepsProvider.notifier).initializeSession('session_6', diagnosticSteps);
      
      // Complex sequence of actions
      container.read(activeStepsProvider.notifier).selectStep('mixed_test_1');
      container.read(activeStepsProvider.notifier).selectStep('mixed_test_2');
      container.read(activeStepsProvider.notifier).addNotes('mixed_test_1', 'Working on step 1');
      container.read(activeStepsProvider.notifier).completeStep('mixed_test_1');
      container.read(activeStepsProvider.notifier).failStep('mixed_test_2', notes: 'Step 2 failed');
      container.read(activeStepsProvider.notifier).skipStep('mixed_test_3', notes: 'Not needed');
      
      final selections = container.read(activeStepsProvider);
      
      // Verify final states
      expect(selections.getStep('mixed_test_1')?.status, equals(StepSelectionStatus.completed));
      expect(selections.getStep('mixed_test_1')?.notes, equals('Working on step 1'));
      
      expect(selections.getStep('mixed_test_2')?.status, equals(StepSelectionStatus.failed));
      expect(selections.getStep('mixed_test_2')?.notes, equals('Step 2 failed'));
      
      expect(selections.getStep('mixed_test_3')?.status, equals(StepSelectionStatus.skipped));
      expect(selections.getStep('mixed_test_3')?.notes, equals('Not needed'));
      
      expect(selections.activeSteps.length, equals(0));
      expect(selections.completedSteps.length, equals(3));
    });
  });
}
