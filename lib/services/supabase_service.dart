import 'dart:io';
import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/diagnostic_session.dart';
import '../models/conversation_data.dart';

class SupabaseService {
  static SupabaseClient? _client;

  // Get Supabase client (singleton)
  static SupabaseClient get client {
    if (_client != null) return _client!;

    // Use the officially initialized Supabase instance
    try {
      _client = Supabase.instance.client;
      return _client!;
    } catch (e) {
      throw Exception(
        'Supabase not initialized. Call SupabaseService.initialize() first. Error: $e',
      );
    }
  }

  // Initialize Supabase (call this in main.dart)
  static Future<void> initialize() async {
    final url = dotenv.env['SUPABASE_URL'];
    final anonKey = dotenv.env['SUPABASE_ANON_KEY'];

    if (url == null || anonKey == null || url.isEmpty || anonKey.isEmpty) {
      // Supabase credentials not found
      return;
    }

    try {
      await Supabase.initialize(url: url, anonKey: anonKey);
      // Supabase initialized
    } catch (e) {
      // Failed to initialize Supabase
      rethrow;
    }
  }

  // Check if Supabase is available
  static bool get isAvailable {
    try {
      final url = dotenv.env['SUPABASE_URL'];
      final anonKey = dotenv.env['SUPABASE_ANON_KEY'];
      return url != null &&
          anonKey != null &&
          url.isNotEmpty &&
          anonKey.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  // DIAGNOSTIC SESSIONS

  // Upload session to Supabase
  Future<String?> uploadSession(DiagnosticSession session) async {
    if (!isAvailable) {
      return null;
    }

    try {
      final currentUser = client.auth.currentUser;
      if (currentUser == null) {
        return null;
      }

      // Get current shop ID from user profile
      final userResponse = await client
          .from('users')
          .select('shop_id')
          .eq('id', currentUser.id)
          .single();

      final shopId = userResponse['shop_id'] as String?;

      // Use upsert to insert or update if exists
      final response = await client
          .from('diagnostic_sessions')
          .upsert(session.toSupabaseMap(userId: currentUser.id, shopId: shopId))
          .select('id')
          .single();

      return response['id'] as String;
    } catch (e) {
      return null;
    }
  }

  // Update session in Supabase
  Future<bool> updateSession(DiagnosticSession session) async {
    if (!isAvailable) {
      return false;
    }

    try {
      final currentUser = client.auth.currentUser;
      if (currentUser == null) {
        return false;
      }

      // Get current shop ID from user profile
      final userResponse = await client
          .from('users')
          .select('shop_id')
          .eq('id', currentUser.id)
          .single();

      final shopId = userResponse['shop_id'] as String?;

      await client
          .from('diagnostic_sessions')
          .update(session.toSupabaseMap(userId: currentUser.id, shopId: shopId))
          .eq('id', session.id);

      return true;
    } catch (e) {
      return false;
    }
  }

  // Download all sessions from Supabase
  Future<List<DiagnosticSession>> downloadSessions() async {
    if (!isAvailable) {
      return [];
    }

    try {
      final currentUser = client.auth.currentUser;
      if (currentUser == null) {
        return []; // No user logged in
      }

      // Industry standard: Filter by user_id for data isolation and security
      final response = await client
          .from('diagnostic_sessions')
          .select('*')
          .eq('user_id', currentUser.id) // Only load current user's sessions
          .order('created_at', ascending: false);

      // Get all interactive sessions from supabase too
      final interactiveSessions = await client
          .from('interactive_diagnostic_sessions')
          .select('*')
          .eq('user_id', currentUser.id)
          .order('created_at', ascending: false);

      if ((response as List).isEmpty) {
        return [];
      }

      final sessions = <DiagnosticSession>[];

      for (int i = 0; i < response.length; i++) {
        try {
          final sessionMap = response[i];
          final session = DiagnosticSession.fromSupabaseMap(sessionMap);
          sessions.add(session);
        } catch (e) {
          rethrow;
        }
      }

      for (int i = 0; i < interactiveSessions.length; i++) {
        try {
          final sessionMap = interactiveSessions[i];
          final session = DiagnosticSession.fromSupabaseMap(sessionMap);
          sessions.add(session);
        } catch (e) {
          rethrow;
        }
      }
      return sessions;
    } catch (e) {
      // Failed to download sessions
      rethrow;
    }
  }

  // Download specific session
  Future<DiagnosticSession?> downloadSession(String supabaseId) async {
    if (!isAvailable) return null;

    try {
      final currentUser = client.auth.currentUser;
      if (currentUser == null) return null;

      // Industry standard: Filter by user_id for security
      final response = await client
          .from('diagnostic_sessions')
          .select('*')
          .eq('id', supabaseId)
          .eq('user_id', currentUser.id) // Ensure user owns this session
          .single();

      return DiagnosticSession.fromSupabaseMap(response);
    } catch (e) {
      // Failed to download session
      return null;
    }
  }

  // Delete session from Supabase
  Future<bool> deleteSession(String supabaseId) async {
    if (!isAvailable) return false;

    try {
      final currentUser = client.auth.currentUser;
      if (currentUser == null) return false;

      // Industry standard: Filter by user_id for security
      await client
          .from('diagnostic_sessions')
          .delete()
          .eq('id', supabaseId)
          .eq(
            'user_id',
            currentUser.id,
          ); // Only delete if user owns this session

      return true;
    } catch (e) {
      // Failed to delete session
      return false;
    }
  }

  // LEGACY SESSION FEEDBACK (OLD SYSTEM - kept for backward compatibility)
  // NOTE: New system uses session_reviews table instead

  // Download feedback for session (legacy)
  Future<Map<String, dynamic>?> downloadLegacyFeedbackForSession(
    String supabaseSessionId,
  ) async {
    if (!isAvailable) return null;

    try {
      final response = await client
          .from('session_feedback')
          .select('*')
          .eq('session_id', supabaseSessionId)
          .maybeSingle();

      return response;
    } catch (e) {
      // Failed to download feedback
      return null;
    }
  }

  // CONVERSATION DATA

  // Upload conversation data to Supabase
  Future<bool> uploadConversationData(ConversationData conversation) async {
    if (!isAvailable) return false;

    try {
      await client
          .from('conversation_data')
          .insert(conversation.toSupabaseMap());

      return true;
    } catch (e) {
      // Failed to upload conversation data
      return false;
    }
  }

  // Alias for compatibility with ConversationTracker
  Future<void> insertConversationData(ConversationData conversation) async {
    await uploadConversationData(conversation);
  }

  // Download conversation data for session
  Future<List<ConversationData>> downloadConversationsForSession(
    String supabaseSessionId,
  ) async {
    if (!isAvailable) return [];

    try {
      final response = await client
          .from('conversation_data')
          .select('*')
          .eq('session_id', supabaseSessionId)
          .order('created_at', ascending: true);

      return (response as List)
          .map((conversationMap) => ConversationData.fromMap(conversationMap))
          .toList();
    } catch (e) {
      // Failed to download conversation data
      return [];
    }
  }

  // ANALYTICS & REPORTING

  // Get feedback statistics
  Future<Map<String, dynamic>> getFeedbackStats() async {
    if (!isAvailable) return {};

    try {
      // Count by feedback type
      final response = await client
          .from('session_feedback')
          .select('feedback_type');

      final Map<String, int> feedbackCounts = {};
      int totalIssuesFound = 0;
      int totalRatings = 0;
      double totalRatingSum = 0;

      for (final row in response) {
        final type = row['feedback_type'] as String;
        feedbackCounts[type] = (feedbackCounts[type] ?? 0) + 1;

        if (row['issue_found'] == true) {
          totalIssuesFound++;
        }

        if (row['ai_accuracy_rating'] != null) {
          totalRatings++;
          totalRatingSum += (row['ai_accuracy_rating'] as num).toDouble();
        }
      }

      return {
        'feedback_counts': feedbackCounts,
        'total_sessions': response.length,
        'issues_found': totalIssuesFound,
        'success_rate': response.isEmpty
            ? 0
            : (totalIssuesFound / response.length),
        'average_rating': totalRatings == 0
            ? 0
            : (totalRatingSum / totalRatings),
        'total_ratings': totalRatings,
      };
    } catch (e) {
      // Failed to get feedback stats
      return {};
    }
  }

  // Get conversation analytics
  Future<Map<String, dynamic>> getConversationAnalytics() async {
    if (!isAvailable) return {};

    try {
      final response = await client
          .from('conversation_data')
          .select('response_time_ms, tokens_used');

      if (response.isEmpty) return {};

      final responseTimes = response
          .map((r) => r['response_time_ms'] as int)
          .toList();
      final tokenUsage = response.map((r) => r['tokens_used'] as int).toList();

      responseTimes.sort();
      tokenUsage.sort();

      return {
        'total_conversations': response.length,
        'avg_response_time':
            responseTimes.reduce((a, b) => a + b) / responseTimes.length,
        'median_response_time': responseTimes[responseTimes.length ~/ 2],
        'avg_tokens': tokenUsage.reduce((a, b) => a + b) / tokenUsage.length,
        'total_tokens': tokenUsage.reduce((a, b) => a + b),
      };
    } catch (e) {
      // Failed to get conversation analytics
      return {};
    }
  }

  // Test connection
  Future<bool> testConnection() async {
    if (!isAvailable) return false;

    try {
      // Simple query to test connection
      await client.from('diagnostic_sessions').select('count').limit(1);

      return true;
    } catch (e) {
      // Connection test failed
      return false;
    }
  }

  // Get server time (for sync purposes)
  Future<DateTime?> getServerTime() async {
    if (!isAvailable) return null;

    try {
      final response = await client.rpc('get_server_time');

      return DateTime.parse(response as String);
    } catch (e) {
      // Failed to get server time
      return null;
    }
  }

  // NEW CHAT SYSTEM - Save complete session with all related data

  /// Save chat message to flat table structure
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
    if (!isAvailable) return false;

    try {
      await client.from('chat_messages').insert({
        'session_id': sessionId,
        'content': content,
        'is_user': isUser,
        'message_type': messageType,
        'referenced_step_id': referencedStepId,
        'tokens_used': tokensUsed,
        'response_time_ms': responseTimeMs,
        'model_used': modelUsed,
        'metadata': metadata,
        'timestamp': DateTime.now().toUtc().toUtc().toIso8601String(),
      });
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Save or update step rating (thumbs up/down) - Store in diagnostic_sessions table
  Future<bool> saveStepRating({
    required String sessionId,
    required String userId,
    required String stepText,
    required int stepIndex,
    String?
    rating, // 'solved', 'not_applicable', 'not_helpful', or null (no rating yet)
    bool? isWorking, // Is user currently working on this step?
  }) async {
    if (!isAvailable) return false;

    try {
      // Get current session to update step_ratings JSONB column
      final currentUser = client.auth.currentUser;
      if (currentUser == null) return false;

      // First, get the current session to read existing step_ratings
      final sessionResponse = await client
          .from('diagnostic_sessions')
          .select('step_ratings')
          .eq('id', sessionId)
          .eq('user_id', currentUser.id)
          .single();

      // Parse existing step ratings or start with empty map
      Map<String, dynamic> stepRatings = {};
      if (sessionResponse['step_ratings'] != null) {
        stepRatings = Map<String, dynamic>.from(
          sessionResponse['step_ratings'] as Map,
        );
      }

      // Normalize step text for comparison
      final normalizedStepText = stepText.replaceAll(RegExp(r'\*\*'), '');

      // Industry standard: Find existing entry by step text (not by index) to handle updates properly
      // When a step is marked/unmarked, the index might change, but the text stays the same
      String? existingKey;
      for (var entry in stepRatings.entries) {
        if (entry.value is Map<String, dynamic>) {
          final entryMap = entry.value as Map<String, dynamic>;
          if (entryMap['step_text'] == normalizedStepText) {
            existingKey = entry.key;
            break;
          }
        }
      }

      // Use existing key if found, otherwise create new key with index
      final stepKey = existingKey ?? '${stepIndex}_$normalizedStepText';

      // Update the step rating (preserving existing index if updating)
      final existingData = existingKey != null
          ? stepRatings[existingKey] as Map<String, dynamic>
          : null;
      stepRatings[stepKey] = {
        'step_text': normalizedStepText,
        'step_index':
            existingData?['step_index'] ?? stepIndex, // Preserve original index
        'rating': rating,
        'is_working': isWorking,
        'rated_at': DateTime.now().toUtc().toIso8601String(),
      };

      // Update the session with new step_ratings
      await client
          .from('diagnostic_sessions')
          .update({
            'step_ratings': stepRatings,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', sessionId)
          .eq('user_id', currentUser.id);

      return true;
    } catch (e) {
      return false;
    }
  }

  /// Save session review (completion feedback)
  Future<bool> saveSessionReview({
    required String sessionId,
    required String userId,
    required String rating, // 5-point scale
    String? feedback,
    required int totalMessages,
    required int totalStepsRated,
    required int thumbsUpCount,
    required int thumbsDownCount,
  }) async {
    if (!isAvailable) return false;

    try {
      await client.from('session_reviews').insert({
        'session_id': sessionId,
        'user_id': userId,
        'rating': rating,
        'feedback': feedback,
        'total_messages': totalMessages,
        'total_steps_rated': totalStepsRated,
        'thumbs_up_count': thumbsUpCount,
        'thumbs_down_count': thumbsDownCount,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      return true;
    } catch (e) {
      // Failed to save session review
      return false;
    }
  }

  /// Complete a diagnostic session with all data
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
    if (!isAvailable) return false;

    try {
      final currentUser = client.auth.currentUser;
      if (currentUser == null) return false;

      // Industry standard: Filter by user_id for security
      await client
          .from('diagnostic_sessions')
          .update({
            'status': 'completed',
            'overall_rating': overallRating,
            'overall_feedback': overallFeedback,
            'completed_at': (completedAt ?? DateTime.now())
                .toUtc()
                .toIso8601String(),
            'session_duration_minutes': sessionDurationMinutes,
            'identified_issue': identifiedIssue,
            'parts_replaced': partsReplaced,
            'resolution_status': resolutionStatus,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', sessionId)
          .eq(
            'user_id',
            currentUser.id,
          ); // Only update if user owns this session
      return true;
    } catch (e) {
      // Failed to complete session
      return false;
    }
  }

  /// Get chat messages for a session with pagination support
  /// Industry standard: Messages stored as JSONB array in diagnostic_sessions.messages_data
  ///
  /// [sessionId] - The session ID to fetch messages for
  /// [limit] - Maximum number of messages to return (default: 50)
  /// [before] - Load messages before this timestamp (for pagination)
  /// [loadAll] - If true, ignores limit and loads all messages
  Future<List<Map<String, dynamic>>> getChatMessages(
    String sessionId, {
    int limit = 50,
    DateTime? before,
    bool loadAll = false,
  }) async {
    if (!isAvailable) return [];

    try {
      final currentUser = client.auth.currentUser;
      if (currentUser == null) return [];

      // Fetch messages_data JSONB array from diagnostic_sessions table
      // Industry standard: Filter by user_id for security
      final response = await client
          .from('diagnostic_sessions')
          .select('messages_data')
          .eq('id', sessionId)
          .eq('user_id', currentUser.id) // Ensure user owns this session
          .maybeSingle();

      if (response == null || response['messages_data'] == null) {
        return [];
      }

      // Parse JSONB array into List<Map<String, dynamic>>
      final messagesData = response['messages_data'];
      List<Map<String, dynamic>> messages;

      if (messagesData is List) {
        messages = List<Map<String, dynamic>>.from(
          messagesData.map((msg) => Map<String, dynamic>.from(msg as Map)),
        );
      } else {
        return [];
      }

      // Apply pagination/filtering
      if (loadAll) {
        // Return all messages
        return messages;
      } else {
        if (before != null) {
          // Filter messages before the given timestamp
          messages = messages.where((msg) {
            final timestamp = DateTime.parse(msg['timestamp'] as String);
            return timestamp.isBefore(before);
          }).toList();
        }

        // Return most recent N messages (newest last)
        if (messages.length > limit) {
          return messages.sublist(messages.length - limit);
        }

        return messages;
      }
    } catch (e) {
      return [];
    }
  }

  /// Get step ratings for a session - Load from diagnostic_sessions table
  Future<List<Map<String, dynamic>>> getStepRatings(String sessionId) async {
    if (!isAvailable) return [];

    try {
      final currentUser = client.auth.currentUser;
      if (currentUser == null) return [];

      // Get step_ratings from diagnostic_sessions table
      final sessionResponse = await client
          .from('diagnostic_sessions')
          .select('step_ratings')
          .eq('id', sessionId)
          .eq('user_id', currentUser.id)
          .single();

      // Parse step ratings from JSONB column
      List<Map<String, dynamic>> results = [];
      if (sessionResponse['step_ratings'] != null) {
        final stepRatingsMap = Map<String, dynamic>.from(
          sessionResponse['step_ratings'] as Map,
        );

        // Convert map to list format for compatibility
        stepRatingsMap.forEach((key, value) {
          if (value is Map<String, dynamic>) {
            results.add(Map<String, dynamic>.from(value));
          }
        });
      }

      return results;
    } catch (e) {
      return [];
    }
  }

  /// Get session review
  Future<Map<String, dynamic>?> getSessionReview(String sessionId) async {
    if (!isAvailable) return null;

    try {
      final currentUser = client.auth.currentUser;
      if (currentUser == null) return null;

      // Industry standard: Filter by user_id for security
      final response = await client
          .from('session_reviews')
          .select('*')
          .eq('session_id', sessionId)
          .eq('user_id', currentUser.id) // Ensure user owns this review
          .maybeSingle();

      return response;
    } catch (e) {
      // Failed to get session review
      return null;
    }
  }

  // CHAT IMAGE STORAGE

  /// Upload a chat image to Supabase Storage
  /// Returns the public URL of the uploaded image
  /// Storage path: chat_images/{user_id}/{session_id}/{uuid}.jpg
  Future<String?> uploadChatImage({
    required String imagePath,
    required String sessionId,
  }) async {
    if (!isAvailable) {
      print('❌ Supabase not available');
      return null;
    }

    try {
      final currentUser = client.auth.currentUser;
      if (currentUser == null) {
        print('❌ No authenticated user');
        return null;
      }

      print('📤 Uploading image: $imagePath');
      print('👤 User ID: ${currentUser.id}');
      print('📁 Session ID: $sessionId');

      // Generate unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '${timestamp}_${imagePath.split('/').last}';
      final storagePath = '${currentUser.id}/$sessionId/$fileName';
      print('🗂️ Storage path: $storagePath');

      // Read the image file as bytes
      final bytes = await _readFileAsBytes(imagePath);
      if (bytes == null) {
        print('❌ Failed to read file as bytes');
        return null;
      }
      print('✅ Read ${bytes.length} bytes');

      // Convert List<int> to Uint8List
      final uint8bytes = Uint8List.fromList(bytes);

      // Upload to Supabase Storage
      print('⬆️ Uploading to Supabase Storage...');
      await client.storage
          .from('chat_images')
          .uploadBinary(storagePath, uint8bytes);

      print('✅ Upload successful');

      // Get public URL
      final publicUrl = client.storage
          .from('chat_images')
          .getPublicUrl(storagePath);

      print('🔗 Public URL: $publicUrl');
      return publicUrl;
    } catch (e, stackTrace) {
      print('❌ Failed to upload chat image: $e');
      print('Stack trace: $stackTrace');
      return null;
    }
  }

  /// Delete a chat image from Supabase Storage
  Future<bool> deleteChatImage(String imageUrl) async {
    if (!isAvailable) return false;

    try {
      final currentUser = client.auth.currentUser;
      if (currentUser == null) return false;

      // Extract the storage path from the public URL
      // URL format: https://.../storage/v1/object/public/chat_images/{user_id}/{session_id}/{filename}
      final uri = Uri.parse(imageUrl);
      final pathSegments = uri.pathSegments;

      // Find 'chat_images' bucket and get path after it
      final bucketIndex = pathSegments.indexOf('chat_images');
      if (bucketIndex == -1 || bucketIndex >= pathSegments.length - 1) {
        return false;
      }

      final storagePath = pathSegments.sublist(bucketIndex + 1).join('/');

      // Verify user owns this image (path should start with user_id)
      if (!storagePath.startsWith(currentUser.id)) {
        return false;
      }

      // Delete from storage
      await client.storage.from('chat_images').remove([storagePath]);

      return true;
    } catch (e) {
      // Failed to delete chat image
      return false;
    }
  }

  /// Helper method to read file as bytes
  Future<List<int>?> _readFileAsBytes(String path) async {
    try {
      final file = File(path);
      return await file.readAsBytes();
    } catch (e) {
      return null;
    }
  }
}
