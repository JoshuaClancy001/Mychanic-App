import 'dart:io';
import 'dart:convert';
import '../models/diagnostic_session.dart';
import '../models/conversation_data.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'supabase_rest_client.dart';
import 'loki_service.dart';
import 'metrics_service.dart';

/// Persistence layer for all Supabase-backed data.
///
/// Database operations go directly to Supabase REST (SupabaseRestClient)
/// using the public anon key + user JWT — no proxy hop needed since
/// the anon key is safe to expose and RLS enforces row-level access.
///
/// Storage operations and complex JSONB mutations still proxy through
/// the Mychanic API (ApiClient) since those require server-side credentials.
class SupabaseService {
  static bool get isAvailable => true;
  static Future<void> initialize() async {}

  final _db = SupabaseRestClient.instance;

  // ---------------------------------------------------------------------------
  // DIAGNOSTIC SESSIONS
  // ---------------------------------------------------------------------------

  Future<String?> uploadSession(DiagnosticSession session) async {
    final sw = Stopwatch()..start();
    try {
      await _db.upsert('diagnostic_sessions', session.toSupabaseMap(
        userId: AuthService.currentUserId,
        shopId: AuthService.currentShopId,
      ));
      sw.stop();
      _logSuccess('upsert', 'diagnostic_sessions', sw.elapsedMilliseconds);
      return session.id;
    } catch (e) {
      sw.stop();
      _logError('upsert', 'diagnostic_sessions', sw.elapsedMilliseconds, e.toString(), sessionId: session.id);
      return null;
    }
  }

  Future<bool> updateSession(DiagnosticSession session) async {
    final sw = Stopwatch()..start();
    try {
      await _db.update(
        'diagnostic_sessions',
        session.toSupabaseMap(
          userId: AuthService.currentUserId,
          shopId: AuthService.currentShopId,
        ),
        eq: {'id': session.id},
      );
      sw.stop();
      _logSuccess('update', 'diagnostic_sessions', sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      _logError('update', 'diagnostic_sessions', sw.elapsedMilliseconds, e.toString(), sessionId: session.id);
      return false;
    }
  }

  Future<List<DiagnosticSession>> downloadSessions() async {
    final sw = Stopwatch()..start();
    try {
      final userId = AuthService.currentUserId;
      final eq = userId != null ? {'user_id': userId} : <String, dynamic>{};
      final rows = await _db.select('diagnostic_sessions', eq: eq, orderBy: 'created_at', ascending: false);
      sw.stop();
      _logSuccess('select', 'diagnostic_sessions', sw.elapsedMilliseconds);
      return rows.map((r) => DiagnosticSession.fromSupabaseMap(r)).toList();
    } catch (e) {
      sw.stop();
      _logError('select', 'diagnostic_sessions', sw.elapsedMilliseconds, e.toString());
      rethrow;
    }
  }

  Future<DiagnosticSession?> downloadSession(String supabaseId) async {
    final sw = Stopwatch()..start();
    try {
      final row = await _db.selectOne('diagnostic_sessions', eq: {'id': supabaseId});
      sw.stop();
      _logSuccess('select', 'diagnostic_sessions', sw.elapsedMilliseconds);
      if (row == null) return null;
      return DiagnosticSession.fromSupabaseMap(row);
    } catch (e) {
      sw.stop();
      _logError('select', 'diagnostic_sessions', sw.elapsedMilliseconds, e.toString(), sessionId: supabaseId);
      return null;
    }
  }

  Future<bool> deleteSession(String supabaseId) async {
    final sw = Stopwatch()..start();
    try {
      await _db.delete('diagnostic_sessions', eq: {'id': supabaseId});
      sw.stop();
      _logSuccess('delete', 'diagnostic_sessions', sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      _logError('delete', 'diagnostic_sessions', sw.elapsedMilliseconds, e.toString(), sessionId: supabaseId);
      return false;
    }
  }

  /// Generic field-level patch — used by chat_screen for targeted updates.
  Future<void> patchSession(String sessionId, Map<String, dynamic> fields) async {
    final sw = Stopwatch()..start();
    try {
      await _db.update('diagnostic_sessions', fields, eq: {'id': sessionId});
      sw.stop();
      _logSuccess('update', 'diagnostic_sessions', sw.elapsedMilliseconds);
    } catch (e) {
      sw.stop();
      _logError('update', 'diagnostic_sessions', sw.elapsedMilliseconds, e.toString(), sessionId: sessionId);
    }
  }

  /// Upsert a session from raw field map (used by chat_screen _createOrUpdateSession).
  Future<void> upsertSessionFields(Map<String, dynamic> fields) async {
    final sw = Stopwatch()..start();
    try {
      await _db.upsert('diagnostic_sessions', {
        ...fields,
        'user_id': AuthService.currentUserId,
        'shop_id': AuthService.currentShopId,
      });
      sw.stop();
      _logSuccess('upsert', 'diagnostic_sessions', sw.elapsedMilliseconds);
    } catch (e) {
      sw.stop();
      _logError('upsert', 'diagnostic_sessions', sw.elapsedMilliseconds, e.toString(), sessionId: fields['id'] as String?);
    }
  }

  // ---------------------------------------------------------------------------
  // CONVERSATION DATA
  // ---------------------------------------------------------------------------

  Future<bool> uploadConversationData(ConversationData conversation) async {
    final sw = Stopwatch()..start();
    try {
      await _db.upsert('conversation_data', {
        ...conversation.toSupabaseMap(),
        'user_id': AuthService.currentUserId,
      });
      sw.stop();
      _logSuccess('insert', 'conversation_data', sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      _logError('insert', 'conversation_data', sw.elapsedMilliseconds, e.toString());
      return false;
    }
  }

  Future<void> insertConversationData(ConversationData conversation) async {
    await uploadConversationData(conversation);
  }

  Future<List<ConversationData>> downloadConversationsForSession(String supabaseSessionId) async {
    final sw = Stopwatch()..start();
    try {
      final rows = await _db.select('conversation_data', eq: {'session_id': supabaseSessionId});
      sw.stop();
      _logSuccess('select', 'conversation_data', sw.elapsedMilliseconds);
      return rows.map((r) => ConversationData.fromMap(r)).toList();
    } catch (e) {
      sw.stop();
      _logError('select', 'conversation_data', sw.elapsedMilliseconds, e.toString(), sessionId: supabaseSessionId);
      return [];
    }
  }

  // ---------------------------------------------------------------------------
  // CHAT MESSAGES
  // ---------------------------------------------------------------------------

  Future<bool> saveChatMessage({
    required String sessionId,
    required String content,
    required bool isUser,
    String messageType = 'text',
    String? referencedStepId,
    int? tokensUsed,
    int? responseTimeMs,
    String? modelUsed,
    Map<String, dynamic>? metadata,
  }) async {
    final sw = Stopwatch()..start();
    try {
      await _db.upsert('chat_messages', {
        'session_id': sessionId,
        'user_id': AuthService.currentUserId,
        'content': content,
        'is_user': isUser,
        'message_type': messageType,
        if (referencedStepId != null) 'referenced_step_id': referencedStepId,
        if (tokensUsed != null) 'tokens_used': tokensUsed,
        if (responseTimeMs != null) 'response_time_ms': responseTimeMs,
        if (modelUsed != null) 'model_used': modelUsed,
        if (metadata != null) 'metadata': metadata,
      });
      sw.stop();
      _logSuccess('insert', 'chat_messages', sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      _logError('insert', 'chat_messages', sw.elapsedMilliseconds, e.toString(), sessionId: sessionId);
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getChatMessages(
    String sessionId, {
    int limit = 50,
    DateTime? before,
    bool loadAll = false,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final row = await _db.selectOne(
        'diagnostic_sessions',
        columns: 'messages_data',
        eq: {'id': sessionId},
      );
      sw.stop();
      _logSuccess('select', 'diagnostic_sessions', sw.elapsedMilliseconds);
      final all = List<Map<String, dynamic>>.from(row?['messages_data'] as List? ?? []);
      if (loadAll) return all;
      final filtered = before == null
          ? all
          : all.where((m) {
              final ts = m['timestamp'] as String?;
              return ts == null || DateTime.tryParse(ts)?.isBefore(before) == true;
            }).toList();
      return filtered.length <= limit ? filtered : filtered.sublist(filtered.length - limit);
    } catch (e) {
      sw.stop();
      _logError('select', 'diagnostic_sessions', sw.elapsedMilliseconds, e.toString(), sessionId: sessionId);
      return [];
    }
  }

  // ---------------------------------------------------------------------------
  // STEP RATINGS
  // ---------------------------------------------------------------------------

  /// Saving step ratings uses the API proxy — the route merges into the
  /// existing JSONB rather than overwriting it, which requires server logic.
  Future<bool> saveStepRating({
    required String sessionId,
    required String userId,
    required String stepText,
    required int stepIndex,
    String? rating,
    bool? isWorking,
  }) async {
    final sw = Stopwatch()..start();
    try {
      await ApiClient.instance.patch(
        '/api/mobile/sessions/$sessionId/ratings',
        body: {
          'stepText': stepText,
          'stepIndex': stepIndex,
          if (rating != null) 'rating': rating,
          if (isWorking != null) 'isWorking': isWorking,
        },
      );
      sw.stop();
      _logSuccess('update', 'diagnostic_sessions', sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      _logError('update', 'diagnostic_sessions', sw.elapsedMilliseconds, e.toString(), sessionId: sessionId);
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getStepRatings(String sessionId) async {
    final sw = Stopwatch()..start();
    try {
      final row = await _db.selectOne(
        'diagnostic_sessions',
        columns: 'step_ratings',
        eq: {'id': sessionId},
      );
      sw.stop();
      _logSuccess('select', 'diagnostic_sessions', sw.elapsedMilliseconds);
      return List<Map<String, dynamic>>.from(row?['step_ratings'] as List? ?? []);
    } catch (e) {
      sw.stop();
      _logError('select', 'diagnostic_sessions', sw.elapsedMilliseconds, e.toString(), sessionId: sessionId);
      return [];
    }
  }

  // ---------------------------------------------------------------------------
  // SESSION REVIEWS
  // ---------------------------------------------------------------------------

  Future<bool> saveSessionReview({
    required String sessionId,
    required String userId,
    required String rating,
    String? feedback,
    required int totalMessages,
    required int totalStepsRated,
    required int thumbsUpCount,
    required int thumbsDownCount,
  }) async {
    final sw = Stopwatch()..start();
    try {
      await _db.upsert('session_reviews', {
        'session_id': sessionId,
        'user_id': AuthService.currentUserId,
        'rating': rating,
        if (feedback != null) 'feedback': feedback,
        'total_messages': totalMessages,
        'total_steps_rated': totalStepsRated,
        'thumbs_up_count': thumbsUpCount,
        'thumbs_down_count': thumbsDownCount,
      }, onConflict: 'session_id');
      sw.stop();
      _logSuccess('insert', 'session_reviews', sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      print('Error saving session review: $e');
      sw.stop();
      _logError('insert', 'session_reviews', sw.elapsedMilliseconds, e.toString(), sessionId: sessionId);
      return false;
    }
  }

  Future<Map<String, dynamic>?> getSessionReview(String sessionId) async {
    final sw = Stopwatch()..start();
    try {
      final row = await _db.selectOne('session_reviews', eq: {'session_id': sessionId});
      sw.stop();
      _logSuccess('select', 'session_reviews', sw.elapsedMilliseconds);
      return row;
    } catch (e) {
      sw.stop();
      _logError('select', 'session_reviews', sw.elapsedMilliseconds, e.toString(), sessionId: sessionId);
      return null;
    }
  }

  Future<bool> completeSession({
    required String sessionId,
    required String overallRating,
    String? overallFeedback,
    DateTime? completedAt,
    double? sessionDurationMinutes,
    String? identifiedIssue,
    List<String>? partsReplaced,
    String? resolutionStatus,
  }) async {
    final sw = Stopwatch()..start();
    try {
      await _db.update('diagnostic_sessions', {
        'status': 'completed',
        'overall_rating': overallRating,
        if (overallFeedback != null) 'overall_feedback': overallFeedback,
        if (completedAt != null) 'completed_at': completedAt.toUtc().toIso8601String(),
        if (sessionDurationMinutes != null) 'session_duration_minutes': sessionDurationMinutes,
        if (identifiedIssue != null) 'identified_issue': identifiedIssue,
        if (partsReplaced != null) 'parts_replaced': partsReplaced,
        if (resolutionStatus != null) 'resolution_status': resolutionStatus,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, eq: {'id': sessionId});
      sw.stop();
      _logSuccess('update', 'diagnostic_sessions', sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      _logError('update', 'diagnostic_sessions', sw.elapsedMilliseconds, e.toString(), sessionId: sessionId);
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // STORAGE — requires server-side service role key, stays on API proxy
  // ---------------------------------------------------------------------------

  Future<String?> uploadChatImage({
    required String imagePath,
    required String sessionId,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final bytes = await File(imagePath).readAsBytes();
      final base64Image = base64Encode(bytes);
      final fileName = imagePath.split('/').last;
      final data = await ApiClient.instance.post(
        '/api/mobile/storage/upload',
        body: {'imageBase64': base64Image, 'sessionId': sessionId, 'fileName': fileName},
      );
      sw.stop();
      _logSuccess('storage_upload', 'chat_images', sw.elapsedMilliseconds);
      return data['publicUrl'] as String?;
    } catch (e) {
      sw.stop();
      _logError('storage_upload', 'chat_images', sw.elapsedMilliseconds, e.toString(), sessionId: sessionId);
      return null;
    }
  }

  Future<bool> deleteChatImage(String imageUrl) async {
    final sw = Stopwatch()..start();
    try {
      await ApiClient.instance.delete('/api/mobile/storage/delete', body: {'imageUrl': imageUrl});
      sw.stop();
      _logSuccess('storage_delete', 'chat_images', sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      _logError('storage_delete', 'chat_images', sw.elapsedMilliseconds, e.toString());
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // LEGACY
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>?> downloadLegacyFeedbackForSession(String supabaseSessionId) async => null;
  Future<Map<String, dynamic>> getFeedbackStats() async => {};
  Future<Map<String, dynamic>> getConversationAnalytics() async => {};
  Future<bool> testConnection() async => ApiClient.instance.hasToken;
  Future<DateTime?> getServerTime() async => DateTime.now();

  // ---------------------------------------------------------------------------
  // Logging helpers
  // ---------------------------------------------------------------------------

  void _logSuccess(String operation, String table, int responseTimeMs) {
    LokiService.instance.logSupabaseSuccess(operation: operation, table: table, responseTimeMs: responseTimeMs);
    MetricsService.instance.recordOperation(operation: operation, table: table, result: 'success', responseTimeMs: responseTimeMs);
  }

  void _logError(String operation, String table, int responseTimeMs, String errorMessage, {String? sessionId}) {
    LokiService.instance.logSupabaseError(operation: operation, table: table, responseTimeMs: responseTimeMs, errorMessage: errorMessage, sessionId: sessionId);
    MetricsService.instance.recordOperation(operation: operation, table: table, result: 'error', responseTimeMs: responseTimeMs);
  }
}
