import 'dart:convert';
import 'package:uuid/uuid.dart';

enum ChatMessageType {
  text,
  stepReference,
  clarification,
  alternative,
  troubleshooting,
  systemMessage,
  loading,
}

extension ChatMessageTypeExtension on ChatMessageType {
  String get displayName {
    switch (this) {
      case ChatMessageType.text:
        return 'Message';
      case ChatMessageType.stepReference:
        return 'Step Reference';
      case ChatMessageType.clarification:
        return 'Clarification';
      case ChatMessageType.alternative:
        return 'Alternative';
      case ChatMessageType.troubleshooting:
        return 'Troubleshooting';
      case ChatMessageType.systemMessage:
        return 'System';
      case ChatMessageType.loading:
        return 'Loading';
    }
  }

  String toJson() => name;

  static ChatMessageType fromJson(String json) {
    return ChatMessageType.values.firstWhere(
      (type) => type.name == json,
      orElse: () => ChatMessageType.text,
    );
  }
}

class ChatMessage {
  final String id;
  final String content;
  final bool isUser;
  final DateTime timestamp;
  final ChatMessageType type;
  final String? referencedStepId;
  final bool isLoading;
  final Map<String, dynamic>? metadata;
  final String? sessionId;
  final int? tokensUsed;
  final int? responseTimeMs;
  final List<String>? imageUrls;
  final String? imageAnalysis; // RAG: AI's analysis of the image(s) for context caching

  const ChatMessage({
    required this.id,
    required this.content,
    required this.isUser,
    required this.timestamp,
    this.type = ChatMessageType.text,
    this.referencedStepId,
    this.isLoading = false,
    this.metadata,
    this.sessionId,
    this.tokensUsed,
    this.responseTimeMs,
    this.imageUrls,
    this.imageAnalysis,
  });

  factory ChatMessage.user({
    required String content,
    String? referencedStepId,
    ChatMessageType type = ChatMessageType.text,
    Map<String, dynamic>? metadata,
    List<String>? imageUrls,
    String? imageAnalysis,
  }) {
    return ChatMessage(
      id: const Uuid().v4(),
      content: content,
      isUser: true,
      timestamp: DateTime.now(),
      type: type,
      referencedStepId: referencedStepId,
      metadata: metadata,
      imageUrls: imageUrls,
      imageAnalysis: imageAnalysis,
    );
  }

  factory ChatMessage.ai({
    required String content,
    String? referencedStepId,
    ChatMessageType type = ChatMessageType.text,
    Map<String, dynamic>? metadata,
    String? sessionId,
    int? tokensUsed,
    int? responseTimeMs,
    List<String>? imageUrls,
    String? imageAnalysis,
  }) {
    return ChatMessage(
      id: const Uuid().v4(),
      content: content,
      isUser: false,
      timestamp: DateTime.now(),
      type: type,
      referencedStepId: referencedStepId,
      metadata: metadata,
      sessionId: sessionId,
      tokensUsed: tokensUsed,
      responseTimeMs: responseTimeMs,
      imageUrls: imageUrls,
      imageAnalysis: imageAnalysis,
    );
  }

  factory ChatMessage.loading({
    String content = 'AI is thinking...',
  }) {
    return ChatMessage(
      id: 'loading_${const Uuid().v4()}',
      content: content,
      isUser: false,
      timestamp: DateTime.now(),
      type: ChatMessageType.loading,
      isLoading: true,
    );
  }

  factory ChatMessage.system({
    required String content,
    Map<String, dynamic>? metadata,
  }) {
    return ChatMessage(
      id: 'system_${const Uuid().v4()}',
      content: content,
      isUser: false,
      timestamp: DateTime.now(),
      type: ChatMessageType.systemMessage,
      metadata: metadata,
    );
  }

  ChatMessage copyWith({
    String? id,
    String? content,
    bool? isUser,
    DateTime? timestamp,
    ChatMessageType? type,
    String? referencedStepId,
    bool? isLoading,
    Map<String, dynamic>? metadata,
    String? sessionId,
    int? tokensUsed,
    int? responseTimeMs,
    List<String>? imageUrls,
    String? imageAnalysis,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      content: content ?? this.content,
      isUser: isUser ?? this.isUser,
      timestamp: timestamp ?? this.timestamp,
      type: type ?? this.type,
      referencedStepId: referencedStepId ?? this.referencedStepId,
      isLoading: isLoading ?? this.isLoading,
      metadata: metadata ?? this.metadata,
      sessionId: sessionId ?? this.sessionId,
      tokensUsed: tokensUsed ?? this.tokensUsed,
      responseTimeMs: responseTimeMs ?? this.responseTimeMs,
      imageUrls: imageUrls ?? this.imageUrls,
      imageAnalysis: imageAnalysis ?? this.imageAnalysis,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'content': content,
      'is_user': isUser ? 1 : 0, // SQLite uses integers for booleans
      'timestamp': timestamp.millisecondsSinceEpoch,
      'type': type.toJson(),
      'referenced_step_id': referencedStepId,
      'is_loading': isLoading ? 1 : 0, // SQLite uses integers for booleans
      'metadata': metadata != null ? jsonEncode(metadata!) : null,
      'session_id': sessionId,
      'tokens_used': tokensUsed,
      'response_time_ms': responseTimeMs,
      'image_urls': imageUrls != null ? jsonEncode(imageUrls!) : null,
      'image_analysis': imageAnalysis,
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    return ChatMessage(
      id: map['id'] ?? '',
      content: map['content'] ?? '',
      isUser: (map['is_user'] ?? 0) == 1, // Convert integer back to boolean
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] ?? 0),
      type: ChatMessageTypeExtension.fromJson(map['type'] ?? 'text'),
      referencedStepId: map['referenced_step_id'],
      isLoading: (map['is_loading'] ?? 0) == 1, // Convert integer back to boolean
      metadata: map['metadata'] != null 
          ? jsonDecode(map['metadata']) as Map<String, dynamic>
          : null,
      sessionId: map['session_id'],
      tokensUsed: map['tokens_used'],
      responseTimeMs: map['response_time_ms'],
      imageUrls: map['image_urls'] != null
          ? List<String>.from(jsonDecode(map['image_urls']))
          : null,
      imageAnalysis: map['image_analysis'],
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory ChatMessage.fromJson(Map<String, dynamic> json) => 
      ChatMessage.fromMap(json);

  @override
  String toString() {
    return 'ChatMessage(id: $id, content: ${content.substring(0, content.length > 50 ? 50 : content.length)}..., isUser: $isUser, type: $type)';
  }

  bool get hasStepReference => referencedStepId != null;
  bool get hasMetadata => metadata != null && metadata!.isNotEmpty;
  bool get isSystemGenerated => type == ChatMessageType.systemMessage;
  bool get hasPerformanceData => tokensUsed != null || responseTimeMs != null;
  bool get hasImages => imageUrls != null && imageUrls!.isNotEmpty;

  String get formattedTimestamp {
    final now = DateTime.now();
    final diff = now.difference(timestamp);
    
    if (diff.inMinutes < 1) {
      return 'Just now';
    } else if (diff.inHours < 1) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inDays < 1) {
      return '${diff.inHours}h ago';
    } else {
      return '${diff.inDays}d ago';
    }
  }

  String get performanceSummary {
    if (!hasPerformanceData) return '';
    
    final parts = <String>[];
    if (tokensUsed != null) parts.add('${tokensUsed} tokens');
    if (responseTimeMs != null) parts.add('${responseTimeMs}ms');
    
    return parts.join(' • ');
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    
    return other is ChatMessage &&
        other.id == id &&
        other.content == content &&
        other.isUser == isUser &&
        other.timestamp == timestamp &&
        other.type == type;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        content.hashCode ^
        isUser.hashCode ^
        timestamp.hashCode ^
        type.hashCode;
  }
}

/// Represents a conversation thread in a diagnostic session
class ChatThread {
  final String sessionId;
  final List<ChatMessage> messages;
  final DateTime createdAt;
  final DateTime? lastMessageAt;
  final int messageCount;
  final int userMessageCount;
  final int aiMessageCount;

  const ChatThread({
    required this.sessionId,
    required this.messages,
    required this.createdAt,
    this.lastMessageAt,
    required this.messageCount,
    required this.userMessageCount,
    required this.aiMessageCount,
  });

  factory ChatThread.empty(String sessionId) {
    return ChatThread(
      sessionId: sessionId,
      messages: [],
      createdAt: DateTime.now(),
      messageCount: 0,
      userMessageCount: 0,
      aiMessageCount: 0,
    );
  }

  factory ChatThread.fromMessages(String sessionId, List<ChatMessage> messages) {
    final userMessages = messages.where((m) => m.isUser).length;
    final aiMessages = messages.where((m) => !m.isUser && !m.isLoading).length;
    
    return ChatThread(
      sessionId: sessionId,
      messages: messages,
      createdAt: messages.isEmpty ? DateTime.now() : messages.first.timestamp,
      lastMessageAt: messages.isEmpty ? null : messages.last.timestamp,
      messageCount: messages.length,
      userMessageCount: userMessages,
      aiMessageCount: aiMessages,
    );
  }

  ChatThread addMessage(ChatMessage message) {
    final newMessages = [...messages, message];
    return ChatThread.fromMessages(sessionId, newMessages);
  }

  ChatThread removeMessage(String messageId) {
    final newMessages = messages.where((m) => m.id != messageId).toList();
    return ChatThread.fromMessages(sessionId, newMessages);
  }

  ChatMessage? get lastMessage => messages.isEmpty ? null : messages.last;
  bool get isEmpty => messages.isEmpty;
  bool get hasLoadingMessage => messages.any((m) => m.isLoading);

  List<ChatMessage> get userMessages => 
      messages.where((m) => m.isUser).toList();
  
  List<ChatMessage> get aiMessages => 
      messages.where((m) => !m.isUser && !m.isLoading).toList();

  Duration? get averageResponseTime {
    final responseTimes = aiMessages
        .where((m) => m.responseTimeMs != null)
        .map((m) => m.responseTimeMs!)
        .toList();
    
    if (responseTimes.isEmpty) return null;
    
    final average = responseTimes.reduce((a, b) => a + b) / responseTimes.length;
    return Duration(milliseconds: average.round());
  }

  int get totalTokensUsed {
    return aiMessages
        .where((m) => m.tokensUsed != null)
        .fold(0, (sum, m) => sum + m.tokensUsed!);
  }

  Map<ChatMessageType, int> get messageTypeBreakdown {
    final breakdown = <ChatMessageType, int>{};
    for (final message in messages) {
      breakdown[message.type] = (breakdown[message.type] ?? 0) + 1;
    }
    return breakdown;
  }
}
