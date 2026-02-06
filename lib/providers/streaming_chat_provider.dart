import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chat_message.dart';

/// Industry standard: Manage streaming chat state outside widget lifecycle
/// This allows streaming to continue even when user navigates away
class StreamingChatState {
  final String? sessionId;
  final List<ChatMessage> messages;
  final bool isStreaming;
  final String? streamingMessageId;
  final String? error;

  const StreamingChatState({
    this.sessionId,
    this.messages = const [],
    this.isStreaming = false,
    this.streamingMessageId,
    this.error,
  });

  StreamingChatState copyWith({
    String? sessionId,
    List<ChatMessage>? messages,
    bool? isStreaming,
    String? streamingMessageId,
    String? error,
  }) {
    return StreamingChatState(
      sessionId: sessionId ?? this.sessionId,
      messages: messages ?? this.messages,
      isStreaming: isStreaming ?? this.isStreaming,
      streamingMessageId: streamingMessageId ?? this.streamingMessageId,
      error: error,
    );
  }
}

/// StateNotifier that manages streaming chat
/// Industry standard: Streaming continues in background even if widget is disposed
class StreamingChatNotifier extends StateNotifier<StreamingChatState> {
  StreamingChatNotifier() : super(const StreamingChatState());

  /// Initialize or switch to a session
  void initializeSession(String sessionId, List<ChatMessage> existingMessages) {
    state = StreamingChatState(
      sessionId: sessionId,
      messages: existingMessages,
      isStreaming: false,
    );
  }

  /// Add a user message
  void addUserMessage(String content) {
    final userMessage = ChatMessage.user(content: content);
    
    state = state.copyWith(
      messages: [...state.messages, userMessage],
    );
  }

  /// Clear error
  void clearError() {
    state = state.copyWith(error: null);
  }

  /// Update messages (e.g., from database)
  void updateMessages(List<ChatMessage> messages) {
    state = state.copyWith(messages: messages);
  }
}

/// Provider for streaming chat state
final streamingChatProvider = StateNotifierProvider<StreamingChatNotifier, StreamingChatState>((ref) {
  return StreamingChatNotifier();
});

