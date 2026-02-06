import 'package:flutter_test/flutter_test.dart';
import 'package:mychanic/models/chat_message.dart';
import 'package:mychanic/models/diagnostic_step.dart';
import 'package:mychanic/models/vehicle.dart';

void main() {
  group('ChatMessage Model Tests', () {
    test('should create user message correctly', () {
      final message = ChatMessage.user(
        content: 'How do I check the spark plug?',
        type: ChatMessageType.clarification,
        referencedStepId: 'step-1',
      );

      expect(message.isUser, isTrue);
      expect(message.content, equals('How do I check the spark plug?'));
      expect(message.type, equals(ChatMessageType.clarification));
      expect(message.referencedStepId, equals('step-1'));
      expect(message.isLoading, isFalse);
      expect(message.hasStepReference, isTrue);
    });

    test('should create AI message correctly', () {
      final message = ChatMessage.ai(
        content: 'To check the spark plug, first ensure the engine is cool...',
        type: ChatMessageType.clarification,
        tokensUsed: 150,
        responseTimeMs: 2000,
      );

      expect(message.isUser, isFalse);
      expect(message.content, contains('check the spark plug'));
      expect(message.type, equals(ChatMessageType.clarification));
      expect(message.tokensUsed, equals(150));
      expect(message.responseTimeMs, equals(2000));
      expect(message.hasPerformanceData, isTrue);
    });

    test('should create loading message correctly', () {
      final message = ChatMessage.loading(content: 'AI is thinking...');

      expect(message.isUser, isFalse);
      expect(message.isLoading, isTrue);
      expect(message.type, equals(ChatMessageType.loading));
      expect(message.content, equals('AI is thinking...'));
    });

    test('should create system message correctly', () {
      final message = ChatMessage.system(
        content: 'Welcome to the diagnostic session',
        metadata: {'session_start': true},
      );

      expect(message.isUser, isFalse);
      expect(message.type, equals(ChatMessageType.systemMessage));
      expect(message.isSystemGenerated, isTrue);
      expect(message.hasMetadata, isTrue);
      expect(message.metadata!['session_start'], isTrue);
    });

    test('should handle message serialization correctly', () {
      final originalMessage = ChatMessage.user(
        content: 'Test message',
        type: ChatMessageType.troubleshooting,
        metadata: {'test': 'data'},
      );

      final map = originalMessage.toMap();
      final deserializedMessage = ChatMessage.fromMap(map);

      expect(deserializedMessage.content, equals(originalMessage.content));
      expect(deserializedMessage.type, equals(originalMessage.type));
      expect(deserializedMessage.isUser, equals(originalMessage.isUser));
      expect(deserializedMessage.metadata, equals(originalMessage.metadata));
    });

    test('should generate correct formatted timestamp', () {
      final now = DateTime.now();
      final recentMessage = ChatMessage.user(content: 'test').copyWith(
        timestamp: now.subtract(const Duration(minutes: 5)),
      );
      final oldMessage = ChatMessage.user(content: 'test').copyWith(
        timestamp: now.subtract(const Duration(hours: 2)),
      );

      expect(recentMessage.formattedTimestamp, equals('5m ago'));
      expect(oldMessage.formattedTimestamp, equals('2h ago'));
    });

    test('should generate performance summary correctly', () {
      final message = ChatMessage.ai(
        content: 'Test response',
        tokensUsed: 100,
        responseTimeMs: 1500,
      );

      expect(message.performanceSummary, equals('100 tokens • 1500ms'));
    });
  });

  group('ChatMessageType Extension Tests', () {
    test('should have correct display names', () {
      expect(ChatMessageType.text.displayName, equals('Message'));
      expect(ChatMessageType.clarification.displayName, equals('Clarification'));
      expect(ChatMessageType.alternative.displayName, equals('Alternative'));
      expect(ChatMessageType.troubleshooting.displayName, equals('Troubleshooting'));
      expect(ChatMessageType.stepReference.displayName, equals('Step Reference'));
      expect(ChatMessageType.systemMessage.displayName, equals('System'));
    });

    test('should serialize and deserialize correctly', () {
      for (final type in ChatMessageType.values) {
        final serialized = type.toJson();
        final deserialized = ChatMessageTypeExtension.fromJson(serialized);
        expect(deserialized, equals(type));
      }
    });

    test('should handle unknown type gracefully', () {
      final unknown = ChatMessageTypeExtension.fromJson('unknown_type');
      expect(unknown, equals(ChatMessageType.text));
    });
  });

  group('ChatThread Tests', () {
    test('should create empty thread correctly', () {
      final thread = ChatThread.empty('session-123');

      expect(thread.sessionId, equals('session-123'));
      expect(thread.messages, isEmpty);
      expect(thread.isEmpty, isTrue);
      expect(thread.messageCount, equals(0));
      expect(thread.userMessageCount, equals(0));
      expect(thread.aiMessageCount, equals(0));
    });

    test('should create thread from messages correctly', () {
      final messages = [
        ChatMessage.user(content: 'User message 1'),
        ChatMessage.ai(content: 'AI response 1'),
        ChatMessage.user(content: 'User message 2'),
        ChatMessage.loading(),
      ];

      final thread = ChatThread.fromMessages('session-123', messages);

      expect(thread.sessionId, equals('session-123'));
      expect(thread.messageCount, equals(4));
      expect(thread.userMessageCount, equals(2));
      expect(thread.aiMessageCount, equals(1)); // Loading messages don't count as AI messages
      expect(thread.hasLoadingMessage, isTrue);
      expect(thread.lastMessage, equals(messages.last));
    });

    test('should add and remove messages correctly', () {
      var thread = ChatThread.empty('session-123');
      
      final userMessage = ChatMessage.user(content: 'Test message');
      thread = thread.addMessage(userMessage);

      expect(thread.messageCount, equals(1));
      expect(thread.userMessageCount, equals(1));

      thread = thread.removeMessage(userMessage.id);

      expect(thread.messageCount, equals(0));
      expect(thread.isEmpty, isTrue);
    });

    test('should calculate average response time correctly', () {
      final messages = [
        ChatMessage.ai(content: 'Response 1', responseTimeMs: 1000),
        ChatMessage.ai(content: 'Response 2', responseTimeMs: 2000),
        ChatMessage.ai(content: 'Response 3', responseTimeMs: 3000),
      ];

      final thread = ChatThread.fromMessages('session-123', messages);
      final avgTime = thread.averageResponseTime;

      expect(avgTime, isNotNull);
      expect(avgTime!.inMilliseconds, equals(2000));
    });

    test('should calculate total tokens used correctly', () {
      final messages = [
        ChatMessage.ai(content: 'Response 1', tokensUsed: 100),
        ChatMessage.ai(content: 'Response 2', tokensUsed: 150),
        ChatMessage.ai(content: 'Response 3', tokensUsed: 75),
      ];

      final thread = ChatThread.fromMessages('session-123', messages);

      expect(thread.totalTokensUsed, equals(325));
    });

    test('should generate message type breakdown correctly', () {
      final messages = [
        ChatMessage.user(content: 'User message', type: ChatMessageType.text),
        ChatMessage.ai(content: 'AI response', type: ChatMessageType.clarification),
        ChatMessage.user(content: 'User question', type: ChatMessageType.troubleshooting),
        ChatMessage.system(content: 'System message'),
      ];

      final thread = ChatThread.fromMessages('session-123', messages);
      final breakdown = thread.messageTypeBreakdown;

      expect(breakdown[ChatMessageType.text], equals(1));
      expect(breakdown[ChatMessageType.clarification], equals(1));
      expect(breakdown[ChatMessageType.troubleshooting], equals(1));
      expect(breakdown[ChatMessageType.systemMessage], equals(1));
    });
  });

  group('Chat Integration Tests', () {
    test('should handle complete diagnostic conversation flow', () {
      // Simulate a complete diagnostic conversation
      final sessionId = 'diagnostic-session-123';
      var thread = ChatThread.empty(sessionId);

      // 1. System welcome message
      final welcomeMessage = ChatMessage.system(
        content: 'Welcome to the diagnostic session for your 2021 Mazda 3',
        metadata: {
          'vehicle': {'year': 2021, 'make': 'Mazda', 'model': '3'},
          'dtc_codes': ['P0301', 'P0420'],
        },
      );
      thread = thread.addMessage(welcomeMessage);

      // 2. AI generates initial diagnostic steps
      final diagnosticMessage = ChatMessage.ai(
        content: 'I\'ve analyzed your P0301 and P0420 codes. Here are 3 diagnostic steps...',
        type: ChatMessageType.stepReference,
        tokensUsed: 250,
        responseTimeMs: 3000,
        metadata: {
          'diagnostic_generated': true,
          'steps_count': 3,
        },
      );
      thread = thread.addMessage(diagnosticMessage);

      // 3. User asks for clarification
      final userQuestion = ChatMessage.user(
        content: 'Why do you recommend checking the spark plug first?',
        type: ChatMessageType.clarification,
        referencedStepId: 'step-1',
      );
      thread = thread.addMessage(userQuestion);

      // 4. AI provides clarification
      final clarificationResponse = ChatMessage.ai(
        content: 'Spark plugs are the most common cause of P0301 misfires...',
        type: ChatMessageType.clarification,
        referencedStepId: 'step-1',
        tokensUsed: 120,
        responseTimeMs: 1800,
      );
      thread = thread.addMessage(clarificationResponse);

      // 5. User requests alternatives
      final alternativeRequest = ChatMessage.user(
        content: 'What if I don\'t have a spark plug socket?',
        type: ChatMessageType.alternative,
        referencedStepId: 'step-1',
      );
      thread = thread.addMessage(alternativeRequest);

      // 6. AI provides alternatives
      final alternativeResponse = ChatMessage.ai(
        content: 'Here are some alternatives if you don\'t have a spark plug socket...',
        type: ChatMessageType.alternative,
        referencedStepId: 'step-1',
        tokensUsed: 180,
        responseTimeMs: 2200,
      );
      thread = thread.addMessage(alternativeResponse);

      // Verify conversation flow
      expect(thread.messageCount, equals(6));
      expect(thread.userMessageCount, equals(2));
      expect(thread.aiMessageCount, equals(4)); // AI messages + system message (system is !isUser && !isLoading)
      expect(thread.totalTokensUsed, equals(550)); // 250 + 120 + 180
      expect(thread.averageResponseTime!.inMilliseconds, equals(2333)); // (3000 + 1800 + 2200) / 3 - only AI messages with responseTimeMs

      // Verify message types
      final breakdown = thread.messageTypeBreakdown;
      expect(breakdown[ChatMessageType.systemMessage], equals(1));
      expect(breakdown[ChatMessageType.stepReference], equals(1));
      expect(breakdown[ChatMessageType.clarification], equals(2));
      expect(breakdown[ChatMessageType.alternative], equals(2));

      // Verify step references
      final stepReferencedMessages = thread.messages
          .where((m) => m.hasStepReference && m.referencedStepId == 'step-1')
          .toList();
      expect(stepReferencedMessages, hasLength(4));

      // Verify conversation context
      expect(thread.lastMessage!.type, equals(ChatMessageType.alternative));
      expect(thread.isEmpty, isFalse);
    });

    test('should handle error scenarios gracefully', () {
      var thread = ChatThread.empty('error-session');

      // Add a failed AI response
      final errorMessage = ChatMessage.ai(
        content: 'I apologize, but I encountered an error processing your request.',
        type: ChatMessageType.troubleshooting,
        metadata: {'error': 'API timeout'},
      );
      thread = thread.addMessage(errorMessage);

      expect(thread.messageCount, equals(1));
      expect(thread.lastMessage!.metadata!['error'], equals('API timeout'));
    });

    test('should handle complex diagnostic scenarios', () {
      // Test with multiple DTCs and complex symptoms
      final vehicle = Vehicle(
        vin: 'JM1BPBNY8M1309780',
        year: 2021,
        make: 'Mazda',
        model: '3',
      );

      final dtcCodes = ['P0301', 'P0302', 'P0420', 'P0171'];
      final symptoms = 'Engine runs rough at idle, check engine light on, poor fuel economy, hesitation during acceleration';

      var thread = ChatThread.empty('complex-diagnostic');

      // System message with complex context
      final complexWelcome = ChatMessage.system(
        content: 'Analyzing 4 DTC codes for your ${vehicle.year} ${vehicle.make} ${vehicle.model}',
        metadata: {
          'vehicle': vehicle.toJson(),
          'dtc_codes': dtcCodes,
          'symptoms': symptoms,
          'complexity_level': 'high',
        },
      );
      thread = thread.addMessage(complexWelcome);

      // AI response with multiple steps
      final complexDiagnostic = ChatMessage.ai(
        content: 'Based on your multiple codes, I\'ve generated a comprehensive 6-step diagnostic plan...',
        type: ChatMessageType.stepReference,
        tokensUsed: 450,
        responseTimeMs: 5000,
        metadata: {
          'diagnostic_generated': true,
          'steps_count': 6,
          'complexity': 'high',
          'systems_affected': ['ignition', 'fuel', 'emissions'],
        },
      );
      thread = thread.addMessage(complexDiagnostic);

      expect(thread.messageCount, equals(2));
      expect(thread.lastMessage!.metadata!['systems_affected'], hasLength(3));
      expect(thread.totalTokensUsed, equals(450));
    });
  });

  group('Performance and Edge Cases', () {
    test('should handle large conversation threads efficiently', () {
      var thread = ChatThread.empty('large-session');

      // Add 100 messages
      for (int i = 0; i < 100; i++) {
        final message = i % 2 == 0
            ? ChatMessage.user(content: 'User message $i')
            : ChatMessage.ai(
                content: 'AI response $i',
                tokensUsed: 50 + (i % 10) * 10,
                responseTimeMs: 1000 + (i % 5) * 500,
              );
        thread = thread.addMessage(message);
      }

      expect(thread.messageCount, equals(100));
      expect(thread.userMessageCount, equals(50));
      expect(thread.aiMessageCount, equals(50));
      expect(thread.totalTokensUsed, greaterThan(0));
      expect(thread.averageResponseTime, isNotNull);
    });

    test('should handle empty and null values gracefully', () {
      final emptyMessage = ChatMessage.user(content: '');
      expect(emptyMessage.content, equals(''));

      final messageWithNulls = ChatMessage.ai(
        content: 'Test',
        referencedStepId: null,
        metadata: null,
        tokensUsed: null,
      );
      expect(messageWithNulls.hasStepReference, isFalse);
      expect(messageWithNulls.hasMetadata, isFalse);
      expect(messageWithNulls.hasPerformanceData, isFalse);
    });

    test('should handle message equality correctly', () {
      final message1 = ChatMessage.user(content: 'Test message');
      final message2 = ChatMessage.user(content: 'Test message');
      final message3 = message1.copyWith(content: 'Different content');

      expect(message1 == message2, isFalse); // Different IDs
      expect(message1 == message3, isFalse); // Different content
      expect(message1 == message1, isTrue); // Same object
    });
  });
}
