import 'package:flutter_test/flutter_test.dart';
import 'package:mychanic/models/diagnostic_step.dart';
import 'package:mychanic/models/enums.dart';
import 'package:mychanic/models/vehicle.dart';
import 'package:mychanic/models/chat_message.dart';
import 'package:mychanic/providers/stepper_chat_provider.dart';
import 'package:mychanic/widgets/quick_question_chips.dart';

/// Comprehensive tests for Step 6: Interactive Diagnostic Stepper with Contextual Chat
void main() {
  group('DiagnosticStep Model Tests', () {
    late DiagnosticStep testStep;

    setUp(() {
      testStep = DiagnosticStep(
        id: 'test-step-1',
        index: 0,
        title: 'Check Spark Plugs',
        description: 'Remove and inspect spark plugs for wear and damage.',
        expectedResult: 'Clean spark plugs in good condition',
        tools: ['Spark plug socket', 'Ratchet'],
        safetyNote: 'Engine must be cool',
        estimatedTime: '15 minutes',
        createdAt: DateTime.now(),
      );
    });

    test('should create step with default pending status', () {
      expect(testStep.status, StepStatus.pending);
      expect(testStep.isCompleted, false);
    });

    test('should handle status changes correctly', () {
      final passedStep = testStep.copyWith(status: StepStatus.passed);
      expect(passedStep.status, StepStatus.passed);
      expect(passedStep.isCompleted, true);

      final failedStep = testStep.copyWith(status: StepStatus.failed);
      expect(failedStep.status, StepStatus.failed);
      expect(failedStep.isCompleted, true);

      final skippedStep = testStep.copyWith(status: StepStatus.skipped);
      expect(skippedStep.status, StepStatus.skipped);
      expect(skippedStep.isCompleted, true);
    });

    test('should handle notes and updates', () {
      final updatedStep = testStep.copyWith(
        notes: 'Found oil on threads',
        status: StepStatus.failed,
        updatedAt: DateTime.now(),
      );
      
      expect(updatedStep.notes, 'Found oil on threads');
      expect(updatedStep.status, StepStatus.failed);
      expect(updatedStep.updatedAt, isNotNull);
    });

    test('should serialize to and from map correctly', () {
      final map = testStep.toMap();
      final deserializedStep = DiagnosticStep.fromMap(map);

      expect(deserializedStep.id, testStep.id);
      expect(deserializedStep.title, testStep.title);
      expect(deserializedStep.description, testStep.description);
      expect(deserializedStep.tools, testStep.tools);
      expect(deserializedStep.safetyNote, testStep.safetyNote);
      expect(deserializedStep.estimatedTime, testStep.estimatedTime);
    });

    test('should handle backward compatibility properties', () {
      expect(testStep.detail, testStep.description);
      expect(testStep.expectation, testStep.expectedResult);
    });
  });

  group('StepperChatState Tests', () {
    late StepperChatState initialState;
    late List<DiagnosticStep> testSteps;
    late Vehicle testVehicle;

    setUp(() {
      testVehicle = Vehicle(
        vin: 'JM1BPBNY8M1309780',
        year: 2021,
        make: 'Mazda',
        model: '3',
      );

      testSteps = [
        DiagnosticStep(
          id: 'step-1',
          index: 0,
          title: 'Visual Inspection',
          description: 'Perform visual inspection',
          tools: ['Flashlight'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'step-2',
          index: 1,
          title: 'Check Spark Plugs',
          description: 'Inspect spark plugs',
          tools: ['Socket wrench'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'step-3',
          index: 2,
          title: 'Test Ignition',
          description: 'Test ignition system',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      initialState = StepperChatState(
        steps: testSteps,
        sessionId: 'test-session',
        vehicle: testVehicle,
        dtcCodes: ['P0301', 'P0420'],
        symptoms: 'Engine rough idle',
      );
    });

    test('should initialize with correct default values', () {
      expect(initialState.steps.length, 3);
      expect(initialState.currentStepIndex, 0);
      expect(initialState.isChatExpanded, false);
      expect(initialState.isChatLoading, false);
      expect(initialState.stepChatThreads, isEmpty);
      expect(initialState.stepNotes, isEmpty);
    });

    test('should calculate progress correctly', () {
      expect(initialState.progressPercentage, 0.0);
      expect(initialState.completedStepsCount, 0);

      // Simulate completing one step
      final updatedSteps = testSteps.map((step) {
        if (step.id == 'step-1') {
          return step.copyWith(status: StepStatus.passed);
        }
        return step;
      }).toList();

      final updatedState = initialState.copyWith(steps: updatedSteps);
      expect(updatedState.progressPercentage, closeTo(0.33, 0.01));
      expect(updatedState.completedStepsCount, 1);
    });

    test('should handle navigation correctly', () {
      expect(initialState.currentStep?.id, 'step-1');
      expect(initialState.canGoNext, true);
      expect(initialState.canGoPrevious, false);
      expect(initialState.isLastStep, false);

      // Navigate to middle step
      final middleState = initialState.copyWith(currentStepIndex: 1);
      expect(middleState.currentStep?.id, 'step-2');
      expect(middleState.canGoNext, true);
      expect(middleState.canGoPrevious, true);
      expect(middleState.isLastStep, false);

      // Navigate to last step
      final lastState = initialState.copyWith(currentStepIndex: 2);
      expect(lastState.currentStep?.id, 'step-3');
      expect(lastState.canGoNext, false);
      expect(lastState.canGoPrevious, true);
      expect(lastState.isLastStep, true);
    });

    test('should manage step notes correctly', () {
      final notesMap = {'step-1': 'Found loose connection'};
      final stateWithNotes = initialState.copyWith(stepNotes: notesMap);
      
      expect(stateWithNotes.currentStepNotes, 'Found loose connection');
      
      // Different step should have no notes
      final nextStepState = stateWithNotes.copyWith(currentStepIndex: 1);
      expect(nextStepState.currentStepNotes, null);
    });

    test('should handle chat thread management', () {
      final testThread = ChatThread.fromMessages('test-session', [
        ChatMessage(
          id: 'msg-1',
          content: 'Hello',
          isUser: true,
          timestamp: DateTime.now(),
        ),
      ]);

      final threadsMap = {'step-1': testThread};
      final stateWithChat = initialState.copyWith(stepChatThreads: threadsMap);

      expect(stateWithChat.currentStepMessages.length, 1);
      expect(stateWithChat.currentStepMessages.first.content, 'Hello');
    });
  });

  group('ChatThread Integration Tests', () {
    test('should create empty thread correctly', () {
      final thread = ChatThread.empty('session-123');
      
      expect(thread.sessionId, 'session-123');
      expect(thread.messages, isEmpty);
      expect(thread.messageCount, 0);
      expect(thread.userMessageCount, 0);
      expect(thread.aiMessageCount, 0);
      expect(thread.isEmpty, true);
    });

    test('should add messages and update counts', () {
      var thread = ChatThread.empty('session-123');
      
      final userMessage = ChatMessage(
        id: 'msg-1',
        content: 'User question',
        isUser: true,
        timestamp: DateTime.now(),
      );

      thread = thread.addMessage(userMessage);
      expect(thread.messageCount, 1);
      expect(thread.userMessageCount, 1);
      expect(thread.aiMessageCount, 0);

      final aiMessage = ChatMessage(
        id: 'msg-2',
        content: 'AI response',
        isUser: false,
        timestamp: DateTime.now(),
      );

      thread = thread.addMessage(aiMessage);
      expect(thread.messageCount, 2);
      expect(thread.userMessageCount, 1);
      expect(thread.aiMessageCount, 1);
    });

    test('should handle loading messages correctly', () {
      var thread = ChatThread.empty('session-123');
      
      final loadingMessage = ChatMessage(
        id: 'msg-1',
        content: 'Loading...',
        isUser: false,
        timestamp: DateTime.now(),
        isLoading: true,
      );

      thread = thread.addMessage(loadingMessage);
      expect(thread.messageCount, 1);
      expect(thread.aiMessageCount, 0); // Loading messages don't count as AI messages
      expect(thread.hasLoadingMessage, true);
    });

    test('should create thread from existing messages', () {
      final messages = [
        ChatMessage(
          id: 'msg-1',
          content: 'First user message',
          isUser: true,
          timestamp: DateTime.now(),
        ),
        ChatMessage(
          id: 'msg-2',
          content: 'AI response',
          isUser: false,
          timestamp: DateTime.now(),
        ),
        ChatMessage(
          id: 'msg-3',
          content: 'Second user message',
          isUser: true,
          timestamp: DateTime.now(),
        ),
      ];

      final thread = ChatThread.fromMessages('session-123', messages);
      expect(thread.messageCount, 3);
      expect(thread.userMessageCount, 2);
      expect(thread.aiMessageCount, 1);
      expect(thread.lastMessage?.content, 'Second user message');
    });
  });

  group('QuickQuestion Model Tests', () {
    test('should create quick question with generated ID', () {
      final question = QuickQuestion(
        text: 'Need help?',
        type: ChatMessageType.clarification,
        stepId: 'step-1',
      );

      expect(question.id, isNotEmpty);
      expect(question.text, 'Need help?');
      expect(question.type, ChatMessageType.clarification);
      expect(question.stepId, 'step-1');
    });

    test('should create quick question with custom ID', () {
      final question = QuickQuestion(
        id: 'custom-id',
        text: 'Alternatives?',
        type: ChatMessageType.alternative,
      );

      expect(question.id, 'custom-id');
      expect(question.text, 'Alternatives?');
      expect(question.type, ChatMessageType.alternative);
      expect(question.stepId, null);
    });
  });

  group('CommonQuickQuestions Utility Tests', () {
    test('should generate step questions correctly', () {
      final questions = CommonQuickQuestions.getStepQuestions('step-1');
      
      expect(questions.length, 4);
      expect(questions.map((q) => q.text), contains('Need help?'));
      expect(questions.map((q) => q.text), contains('Alternatives?'));
      expect(questions.map((q) => q.text), contains('What if stuck?'));
      expect(questions.map((q) => q.text), contains('Safety concerns?'));
      
      // All should have the same step ID
      expect(questions.every((q) => q.stepId == 'step-1'), true);
    });

    test('should generate troubleshooting questions correctly', () {
      final questions = CommonQuickQuestions.getTroubleshootingQuestions('step-2');
      
      expect(questions.length, 4);
      expect(questions.map((q) => q.text), contains('Different results?'));
      expect(questions.map((q) => q.text), contains('Tool alternatives?'));
      expect(questions.map((q) => q.text), contains('Next steps?'));
      expect(questions.map((q) => q.text), contains('Explain further?'));
    });

    test('should generate failure questions correctly', () {
      final questions = CommonQuickQuestions.getFailureQuestions('step-3');
      
      expect(questions.length, 4);
      expect(questions.map((q) => q.text), contains('Why did this fail?'));
      expect(questions.map((q) => q.text), contains('What to check next?'));
      expect(questions.map((q) => q.text), contains('Alternative approach?'));
      expect(questions.map((q) => q.text), contains('Common causes?'));
    });

    test('should generate success questions correctly', () {
      final questions = CommonQuickQuestions.getSuccessQuestions('step-4');
      
      expect(questions.length, 3);
      expect(questions.map((q) => q.text), contains('What\'s next?'));
      expect(questions.map((q) => q.text), contains('Verify results?'));
      expect(questions.map((q) => q.text), contains('Any precautions?'));
    });
  });

  group('Step Status Integration Tests', () {
    test('should handle complete diagnostic workflow', () {
      final steps = [
        DiagnosticStep(
          id: 'step-1',
          index: 0,
          title: 'Visual Check',
          description: 'Look for obvious issues',
          tools: ['Eyes'],
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'step-2',
          index: 1,
          title: 'Component Test',
          description: 'Test specific component',
          tools: ['Multimeter'],
          createdAt: DateTime.now(),
        ),
      ];

      var state = StepperChatState(
        steps: steps,
        sessionId: 'test-workflow',
      );

      // Start with first step
      expect(state.currentStep?.id, 'step-1');
      expect(state.completedStepsCount, 0);

      // Complete first step successfully
      final updatedSteps1 = steps.map((step) {
        if (step.id == 'step-1') {
          return step.copyWith(
            status: StepStatus.passed,
            notes: 'No visible issues found',
          );
        }
        return step;
      }).toList();

      state = state.copyWith(
        steps: updatedSteps1,
        currentStepIndex: 1,
        stepNotes: {'step-1': 'No visible issues found'},
      );

      expect(state.completedStepsCount, 1);
      expect(state.progressPercentage, 0.5);
      expect(state.currentStep?.id, 'step-2');

      // Fail second step
      final updatedSteps2 = updatedSteps1.map((step) {
        if (step.id == 'step-2') {
          return step.copyWith(
            status: StepStatus.failed,
            notes: 'Component shows abnormal readings',
          );
        }
        return step;
      }).toList();

      state = state.copyWith(
        steps: updatedSteps2,
        stepNotes: {
          'step-1': 'No visible issues found',
          'step-2': 'Component shows abnormal readings',
        },
      );

      expect(state.completedStepsCount, 2);
      expect(state.progressPercentage, 1.0);
      expect(state.isLastStep, true);

      // Verify step statuses
      final step1 = state.steps.firstWhere((s) => s.id == 'step-1');
      final step2 = state.steps.firstWhere((s) => s.id == 'step-2');
      
      expect(step1.status, StepStatus.passed);
      expect(step1.notes, 'No visible issues found');
      expect(step2.status, StepStatus.failed);
      expect(step2.notes, 'Component shows abnormal readings');
    });

    test('should handle mixed step completion scenarios', () {
      final steps = List.generate(4, (index) => DiagnosticStep(
        id: 'step-${index + 1}',
        index: index,
        title: 'Step ${index + 1}',
        description: 'Description ${index + 1}',
        tools: ['Tool ${index + 1}'],
        createdAt: DateTime.now(),
      ));

      // Complete steps with different statuses
      final completedSteps = [
        steps[0].copyWith(status: StepStatus.passed),
        steps[1].copyWith(status: StepStatus.failed),
        steps[2].copyWith(status: StepStatus.skipped),
        steps[3], // Still pending
      ];

      final state = StepperChatState(
        steps: completedSteps,
        sessionId: 'mixed-completion',
      );

      expect(state.completedStepsCount, 3); // Only pending is not completed
      expect(state.progressPercentage, 0.75);

      // Check individual step completion
      expect(completedSteps[0].isCompleted, true);
      expect(completedSteps[1].isCompleted, true);
      expect(completedSteps[2].isCompleted, true);
      expect(completedSteps[3].isCompleted, false);
    });
  });

  group('Error Handling Tests', () {
    test('should handle empty steps list', () {
      final state = StepperChatState(
        steps: [],
        sessionId: 'empty-session',
      );

      expect(state.currentStep, null);
      expect(state.canGoNext, false);
      expect(state.canGoPrevious, false);
      expect(state.isLastStep, true); // When no steps, we're at the "last" step
      expect(state.progressPercentage, 0.0);
      expect(state.completedStepsCount, 0);
    });

    test('should handle invalid step navigation', () {
      final steps = [
        DiagnosticStep(
          id: 'step-1',
          index: 0,
          title: 'Only Step',
          description: 'The only step',
          tools: ['Tool'],
          createdAt: DateTime.now(),
        ),
      ];

      final state = StepperChatState(
        steps: steps,
        currentStepIndex: 0,
        sessionId: 'single-step',
      );

      expect(state.canGoNext, false);
      expect(state.canGoPrevious, false);
      expect(state.isLastStep, true);
      expect(state.currentStep?.id, 'step-1');
    });

    test('should handle missing chat threads gracefully', () {
      final state = StepperChatState(
        steps: [
          DiagnosticStep(
            id: 'step-1',
            index: 0,
            title: 'Test Step',
            description: 'Test',
            tools: ['Tool'],
            createdAt: DateTime.now(),
          ),
        ],
        sessionId: 'no-chat',
      );

      expect(state.currentStepMessages, isEmpty);
      expect(state.hasUnreadMessages, false);
      expect(state.currentStepNotes, null);
    });
  });
}
