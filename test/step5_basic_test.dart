import 'package:flutter_test/flutter_test.dart';
import 'package:mychanic/models/chat_message.dart';
import 'package:mychanic/models/diagnostic_step.dart';

void main() {
  group('Step 5 - Basic Functionality Tests', () {
    test('ChatMessage model works correctly', () {
      final userMessage = ChatMessage.user(
        content: 'How do I check the spark plug?',
        type: ChatMessageType.clarification,
      );

      expect(userMessage.isUser, isTrue);
      expect(userMessage.content, equals('How do I check the spark plug?'));
      expect(userMessage.type, equals(ChatMessageType.clarification));
    });

    test('AI message with performance data works', () {
      final aiMessage = ChatMessage.ai(
        content: 'To check the spark plug...',
        tokensUsed: 150,
        responseTimeMs: 2000,
      );

      expect(aiMessage.isUser, isFalse);
      expect(aiMessage.hasPerformanceData, isTrue);
      expect(aiMessage.performanceSummary, equals('150 tokens • 2000ms'));
    });

    test('ChatThread handles messages correctly', () {
      var thread = ChatThread.empty('session-123');
      
      final userMessage = ChatMessage.user(content: 'Test question');
      final aiMessage = ChatMessage.ai(content: 'Test response');
      
      thread = thread.addMessage(userMessage);
      thread = thread.addMessage(aiMessage);

      expect(thread.messageCount, equals(2));
      expect(thread.userMessageCount, equals(1));
      expect(thread.aiMessageCount, equals(1));
    });

    test('DiagnosticStep model works with new fields', () {
      final step = DiagnosticStep(
        id: 'step-1',
        index: 0,
        title: 'Check Spark Plug',
        description: 'Remove and inspect the spark plug',
        expectedResult: 'Spark plug should be clean and gap should be 0.8mm',
        tools: ['Socket wrench', 'Feeler gauge'],
        safetyNote: 'Ensure engine is cool before starting',
        estimatedTime: '5-10 minutes',
        createdAt: DateTime.now(),
      );

      expect(step.title, equals('Check Spark Plug'));
      expect(step.safetyNote, equals('Ensure engine is cool before starting'));
      expect(step.estimatedTime, equals('5-10 minutes'));
      expect(step.tools, hasLength(2));
    });

    test('ChatMessageType extension works correctly', () {
      expect(ChatMessageType.clarification.displayName, equals('Clarification'));
      expect(ChatMessageType.troubleshooting.displayName, equals('Troubleshooting'));
      expect(ChatMessageType.alternative.displayName, equals('Alternative'));
      
      // Test serialization
      final serialized = ChatMessageType.clarification.toJson();
      final deserialized = ChatMessageTypeExtension.fromJson(serialized);
      expect(deserialized, equals(ChatMessageType.clarification));
    });

    test('Loading messages work correctly', () {
      final loadingMessage = ChatMessage.loading(content: 'AI is thinking...');
      
      expect(loadingMessage.isLoading, isTrue);
      expect(loadingMessage.type, equals(ChatMessageType.loading));
      expect(loadingMessage.isUser, isFalse);
    });

    test('System messages work correctly', () {
      final systemMessage = ChatMessage.system(
        content: 'Welcome to the diagnostic session',
        metadata: {'session_start': true},
      );
      
      expect(systemMessage.isSystemGenerated, isTrue);
      expect(systemMessage.hasMetadata, isTrue);
      expect(systemMessage.metadata!['session_start'], isTrue);
    });
  });

  group('Step 5 - Integration Scenarios', () {
    test('Complete diagnostic conversation flow', () {
      // Simulate a complete diagnostic conversation
      final sessionId = 'diagnostic-session-123';
      var thread = ChatThread.empty(sessionId);

      // 1. System welcome message
      final welcomeMessage = ChatMessage.system(
        content: 'Welcome to the diagnostic session',
        metadata: {'session_initialized': true},
      );
      thread = thread.addMessage(welcomeMessage);

      // 2. AI generates diagnostic steps
      final diagnosticMessage = ChatMessage.ai(
        content: 'I\'ve analyzed your codes and generated 3 diagnostic steps',
        type: ChatMessageType.stepReference,
        tokensUsed: 250,
        responseTimeMs: 3000,
      );
      thread = thread.addMessage(diagnosticMessage);

      // 3. User asks for clarification
      final userQuestion = ChatMessage.user(
        content: 'Why check the spark plug first?',
        type: ChatMessageType.clarification,
        referencedStepId: 'step-1',
      );
      thread = thread.addMessage(userQuestion);

      // 4. AI provides clarification
      final clarificationResponse = ChatMessage.ai(
        content: 'Spark plugs are the most common cause of misfires',
        type: ChatMessageType.clarification,
        referencedStepId: 'step-1',
        tokensUsed: 120,
        responseTimeMs: 1800,
      );
      thread = thread.addMessage(clarificationResponse);

      // Verify conversation flow
      expect(thread.messageCount, equals(4));
      expect(thread.userMessageCount, equals(1));
      expect(thread.aiMessageCount, equals(3)); // Including system message
      expect(thread.totalTokensUsed, equals(370)); // 250 + 120
      
      // Verify step references
      final stepReferencedMessages = thread.messages
          .where((m) => m.hasStepReference && m.referencedStepId == 'step-1')
          .toList();
      expect(stepReferencedMessages, hasLength(2));
    });

    test('Error handling scenario', () {
      var thread = ChatThread.empty('error-session');

      final errorMessage = ChatMessage.ai(
        content: 'I encountered an error processing your request',
        type: ChatMessageType.troubleshooting,
        metadata: {'error': 'API timeout'},
      );
      thread = thread.addMessage(errorMessage);

      expect(thread.messageCount, equals(1));
      expect(thread.lastMessage!.metadata!['error'], equals('API timeout'));
    });

    test('Complex multi-DTC scenario', () {
      final dtcCodes = ['P0301', 'P0302', 'P0420', 'P0171'];
      
      var thread = ChatThread.empty('complex-diagnostic');

      final complexWelcome = ChatMessage.system(
        content: 'Analyzing 4 DTC codes for comprehensive diagnosis',
        metadata: {
          'dtc_codes': dtcCodes,
          'complexity_level': 'high',
        },
      );
      thread = thread.addMessage(complexWelcome);

      final complexDiagnostic = ChatMessage.ai(
        content: 'Generated a 6-step diagnostic plan for multiple systems',
        type: ChatMessageType.stepReference,
        tokensUsed: 450,
        responseTimeMs: 5000,
        metadata: {
          'steps_count': 6,
          'systems_affected': ['ignition', 'fuel', 'emissions'],
        },
      );
      thread = thread.addMessage(complexDiagnostic);

      expect(thread.messageCount, equals(2));
      expect(thread.lastMessage!.metadata!['systems_affected'], hasLength(3));
      expect(thread.totalTokensUsed, equals(450));
    });
  });
}
