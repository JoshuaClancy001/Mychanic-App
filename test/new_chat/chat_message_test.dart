import 'package:flutter_test/flutter_test.dart';
import 'package:mychanic/models/chat_message.dart';

/// Tests for ChatMessage model and edge cases
void main() {
  group('ChatMessage Creation', () {
    test('should create user message with required fields', () {
      final message = ChatMessage.user(
        content: 'Test message',
        type: ChatMessageType.troubleshooting,
      );

      expect(message.content, equals('Test message'));
      expect(message.isUser, isTrue);
      expect(message.type, equals(ChatMessageType.troubleshooting));
      expect(message.isLoading, isFalse);
      expect(message.id, isNotEmpty);
    });

    test('should create AI message with performance metrics', () {
      final message = ChatMessage.ai(
        content: 'AI response',
        type: ChatMessageType.troubleshooting,
        tokensUsed: 150,
        responseTimeMs: 2500,
      );

      expect(message.content, equals('AI response'));
      expect(message.isUser, isFalse);
      expect(message.tokensUsed, equals(150));
      expect(message.responseTimeMs, equals(2500));
      expect(message.hasPerformanceData, isTrue);
    });

    test('should create loading message', () {
      final message = ChatMessage.loading(content: 'Thinking...');

      expect(message.isLoading, isTrue);
      expect(message.isUser, isFalse);
      expect(message.type, equals(ChatMessageType.loading));
    });

    test('should generate unique IDs for each message', () {
      final message1 = ChatMessage.user(content: 'Message 1', type: ChatMessageType.text);
      final message2 = ChatMessage.user(content: 'Message 2', type: ChatMessageType.text);

      expect(message1.id, isNot(equals(message2.id)));
    });
  });

  group('ChatMessage Edge Cases - Content', () {
    test('should handle empty string content', () {
      final message = ChatMessage.user(
        content: '',
        type: ChatMessageType.text,
      );

      expect(message.content, equals(''));
    });

    test('should handle very long content', () {
      final longContent = 'a' * 10000;
      final message = ChatMessage.user(
        content: longContent,
        type: ChatMessageType.text,
      );

      expect(message.content.length, equals(10000));
    });

    test('should handle special characters', () {
      final specialContent = '!@#\$%^&*()_+-=[]{}|;:\'",.<>?/~`';
      final message = ChatMessage.user(
        content: specialContent,
        type: ChatMessageType.text,
      );

      expect(message.content, equals(specialContent));
    });

    test('should handle unicode and emojis', () {
      final emojiContent = '🚗 Check engine light 💡 Temperature: 100°C';
      final message = ChatMessage.user(
        content: emojiContent,
        type: ChatMessageType.text,
      );

      expect(message.content, equals(emojiContent));
      expect(message.content.contains('🚗'), isTrue);
    });

    test('should handle newlines and whitespace', () {
      final multilineContent = 'Line 1\nLine 2\n\nLine 3';
      final message = ChatMessage.user(
        content: multilineContent,
        type: ChatMessageType.text,
      );

      expect(message.content, equals(multilineContent));
    });

    test('should handle potential XSS content', () {
      final xssContent = '<script>alert("XSS")</script>';
      final message = ChatMessage.user(
        content: xssContent,
        type: ChatMessageType.text,
      );

      expect(message.content, equals(xssContent));
    });

    test('should handle potential SQL injection content', () {
      final sqlContent = "'; DROP TABLE messages; --";
      final message = ChatMessage.user(
        content: sqlContent,
        type: ChatMessageType.text,
      );

      expect(message.content, equals(sqlContent));
    });
  });

  group('ChatMessage Edge Cases - Performance Metrics', () {
    test('should handle zero tokens and time', () {
      final message = ChatMessage.ai(
        content: 'Response',
        type: ChatMessageType.text,
        tokensUsed: 0,
        responseTimeMs: 0,
      );

      expect(message.tokensUsed, equals(0));
      expect(message.responseTimeMs, equals(0));
    });

    test('should handle negative response time', () {
      final message = ChatMessage.ai(
        content: 'Response',
        type: ChatMessageType.text,
        responseTimeMs: -100,
      );

      expect(message.responseTimeMs, equals(-100));
    });

    test('should handle extremely large token count', () {
      final message = ChatMessage.ai(
        content: 'Response',
        type: ChatMessageType.text,
        tokensUsed: 999999999,
      );

      expect(message.tokensUsed, equals(999999999));
    });

    test('should handle null performance metrics', () {
      final message = ChatMessage.ai(
        content: 'Response',
        type: ChatMessageType.text,
      );

      expect(message.tokensUsed, isNull);
      expect(message.responseTimeMs, isNull);
      expect(message.hasPerformanceData, isFalse);
    });
  });

  group('ChatMessage Serialization', () {
    test('should serialize to JSON and deserialize back', () {
      final original = ChatMessage.ai(
        content: 'Test content',
        type: ChatMessageType.troubleshooting,
        tokensUsed: 100,
        responseTimeMs: 2000,
      );

      final json = original.toJson();
      final deserialized = ChatMessage.fromJson(json);

      expect(deserialized.content, equals(original.content));
      expect(deserialized.isUser, equals(original.isUser));
      expect(deserialized.type, equals(original.type));
      expect(deserialized.tokensUsed, equals(original.tokensUsed));
      expect(deserialized.responseTimeMs, equals(original.responseTimeMs));
    });

    test('should handle serialization of special characters', () {
      final original = ChatMessage.user(
        content: 'Test with "quotes" and \'apostrophes\' and\nnewlines',
        type: ChatMessageType.text,
      );

      final json = original.toJson();
      final deserialized = ChatMessage.fromJson(json);

      expect(deserialized.content, equals(original.content));
    });

    test('should serialize message with metadata', () {
      final original = ChatMessage.user(
        content: 'Test',
        type: ChatMessageType.text,
        metadata: {'key': 'value', 'number': 42},
      );

      final json = original.toJson();
      final deserialized = ChatMessage.fromJson(json);

      expect(deserialized.metadata, isNotNull);
      expect(deserialized.metadata?['key'], equals('value'));
    });
  });

  group('ChatMessage Type Conversions', () {
    test('should convert message type to JSON and back', () {
      final types = [
        ChatMessageType.text,
        ChatMessageType.stepReference,
        ChatMessageType.clarification,
        ChatMessageType.alternative,
        ChatMessageType.troubleshooting,
        ChatMessageType.systemMessage,
        ChatMessageType.loading,
      ];

      for (final type in types) {
        final json = type.toJson();
        final converted = ChatMessageTypeExtension.fromJson(json);
        expect(converted, equals(type));
      }
    });

    test('should have display names for all types', () {
      final types = ChatMessageType.values;

      for (final type in types) {
        expect(type.displayName, isNotEmpty);
      }
    });
  });

  group('ChatMessage Helper Methods', () {
    test('hasStepReference should return true when step ID is present', () {
      final message = ChatMessage.user(
        content: 'Question about step',
        type: ChatMessageType.stepReference,
        referencedStepId: 'step-123',
      );

      expect(message.hasStepReference, isTrue);
    });

    test('hasStepReference should return false when step ID is null', () {
      final message = ChatMessage.user(
        content: 'General question',
        type: ChatMessageType.text,
      );

      expect(message.hasStepReference, isFalse);
    });

    test('hasPerformanceData should return true with metrics', () {
      final message = ChatMessage.ai(
        content: 'Response',
        type: ChatMessageType.text,
        tokensUsed: 100,
        responseTimeMs: 2000,
      );

      expect(message.hasPerformanceData, isTrue);
    });

    test('hasPerformanceData should return false without metrics', () {
      final message = ChatMessage.ai(
        content: 'Response',
        type: ChatMessageType.text,
      );

      expect(message.hasPerformanceData, isFalse);
    });
  });

  group('ChatMessage Timestamps', () {
    test('should set timestamp to current time', () {
      final before = DateTime.now();
      final message = ChatMessage.user(
        content: 'Test',
        type: ChatMessageType.text,
      );
      final after = DateTime.now();

      expect(message.timestamp.isAfter(before.subtract(Duration(seconds: 1))), isTrue);
      expect(message.timestamp.isBefore(after.add(Duration(seconds: 1))), isTrue);
    });

    test('should maintain timestamp order for sequential messages', () {
      final message1 = ChatMessage.user(content: 'First', type: ChatMessageType.text);
      // Small delay to ensure different timestamps
      final message2 = ChatMessage.user(content: 'Second', type: ChatMessageType.text);

      expect(message2.timestamp.isAfter(message1.timestamp) || 
             message2.timestamp.isAtSameMomentAs(message1.timestamp), 
             isTrue);
    });
  });

  group('ChatMessage Copyability', () {
    test('should have proper string representation', () {
      final message = ChatMessage.user(
        content: 'Test message',
        type: ChatMessageType.text,
      );

      final str = message.toString();
      expect(str, contains('ChatMessage'));
    });
  });
}

