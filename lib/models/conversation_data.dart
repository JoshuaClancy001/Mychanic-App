import 'dart:convert';
import 'package:uuid/uuid.dart';

class ConversationData {
  final String id;
  final String sessionId;
  final Map<String, dynamic> promptData;
  final Map<String, dynamic> aiResponse;
  final int responseTimeMs;
  final int tokensUsed;
  final DateTime createdAt;

  const ConversationData({
    required this.id,
    required this.sessionId,
    required this.promptData,
    required this.aiResponse,
    required this.responseTimeMs,
    required this.tokensUsed,
    required this.createdAt,
  });

  ConversationData copyWith({
    String? id,
    String? sessionId,
    Map<String, dynamic>? promptData,
    Map<String, dynamic>? aiResponse,
    int? responseTimeMs,
    int? tokensUsed,
    DateTime? createdAt,
  }) {
    return ConversationData(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      promptData: promptData ?? this.promptData,
      aiResponse: aiResponse ?? this.aiResponse,
      responseTimeMs: responseTimeMs ?? this.responseTimeMs,
      tokensUsed: tokensUsed ?? this.tokensUsed,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'session_id': sessionId,
      'prompt_data': jsonEncode(promptData), // Convert to JSON string for SQLite
      'ai_response': jsonEncode(aiResponse), // Convert to JSON string for SQLite
      'response_time_ms': responseTimeMs,
      'tokens_used': tokensUsed,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  // Supabase-compatible map
  Map<String, dynamic> toSupabaseMap() {
    return {
      'id': id.isEmpty ? const Uuid().v4() : id,
      'session_id': sessionId,
      'prompt_data': promptData,
      'ai_response': aiResponse,
      'response_time_ms': responseTimeMs,
      'tokens_used': tokensUsed,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ConversationData.fromMap(Map<String, dynamic> map) {
    // Handle prompt_data - could be Map or JSON string (from SQLite)
    Map<String, dynamic> promptData;
    if (map['prompt_data'] is String) {
      promptData = jsonDecode(map['prompt_data']);
    } else {
      promptData = Map<String, dynamic>.from(map['prompt_data'] ?? {});
    }
    
    // Handle ai_response - could be Map or JSON string (from SQLite)
    Map<String, dynamic> aiResponse;
    if (map['ai_response'] is String) {
      aiResponse = jsonDecode(map['ai_response']);
    } else {
      aiResponse = Map<String, dynamic>.from(map['ai_response'] ?? {});
    }
    
    return ConversationData(
      id: map['id'] ?? '',
      sessionId: map['session_id'] ?? '',
      promptData: promptData,
      aiResponse: aiResponse,
      responseTimeMs: map['response_time_ms']?.toInt() ?? 0,
      tokensUsed: map['tokens_used']?.toInt() ?? 0,
      createdAt: map['created_at'] is String 
          ? DateTime.parse(map['created_at'])
          : DateTime.fromMillisecondsSinceEpoch(map['created_at'] ?? 0),
    );
  }

  String toJson() => json.encode(toMap());

  factory ConversationData.fromJson(String source) => 
      ConversationData.fromMap(json.decode(source));

  @override
  String toString() {
    return 'ConversationData(id: $id, sessionId: $sessionId, responseTime: ${responseTimeMs}ms, tokens: $tokensUsed)';
  }

  // Helper getters
  double get responseTimeSeconds => responseTimeMs / 1000.0;
  
  String get formattedResponseTime => 
      responseTimeMs < 1000 
          ? '${responseTimeMs}ms'
          : '${responseTimeSeconds.toStringAsFixed(1)}s';

  // Extract useful data for analytics
  String? get modelUsed => aiResponse['model'];
  int? get promptTokens => promptData['tokens'];
  int? get completionTokens => aiResponse['usage']?['completion_tokens'];
  double? get costEstimate => promptData['estimated_cost'];

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
  
    return other is ConversationData &&
      other.id == id &&
      other.sessionId == sessionId &&
      other.promptData.toString() == promptData.toString() &&
      other.aiResponse.toString() == aiResponse.toString() &&
      other.responseTimeMs == responseTimeMs &&
      other.tokensUsed == tokensUsed &&
      other.createdAt == createdAt;
  }

  @override
  int get hashCode {
    return id.hashCode ^
      sessionId.hashCode ^
      promptData.hashCode ^
      aiResponse.hashCode ^
      responseTimeMs.hashCode ^
      tokensUsed.hashCode ^
      createdAt.hashCode;
  }
}
