import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/database_service.dart';
import '../models/diagnostic_session.dart';
import '../models/conversation_data.dart';

// Database service provider
final databaseServiceProvider = Provider<DatabaseService>((ref) {
  return DatabaseService();
});

// All diagnostic sessions provider
final allSessionsProvider = FutureProvider<List<DiagnosticSession>>((ref) async {
  final databaseService = ref.watch(databaseServiceProvider);
  return await databaseService.getAllSessions();
});

// Specific session provider
final sessionProvider = FutureProvider.family<DiagnosticSession?, String>((ref, sessionId) async {
  final databaseService = ref.watch(databaseServiceProvider);
  return await databaseService.getSession(sessionId);
});

// LEGACY: Session feedback provider (DISABLED - old system)
// NEW: Use Supabase session_reviews table via SupabaseService instead
/* DISABLED
final sessionFeedbackProvider = FutureProvider.family<SessionFeedback?, String>((ref, sessionId) async {
  final databaseService = ref.watch(databaseServiceProvider);
  return await databaseService.getFeedbackForSession(sessionId);
});
*/

// Conversation data provider
final conversationDataProvider = FutureProvider.family<List<ConversationData>, String>((ref, sessionId) async {
  final databaseService = ref.watch(databaseServiceProvider);
  return await databaseService.getConversationsForSession(sessionId);
});

// Database stats provider
final databaseStatsProvider = FutureProvider<Map<String, int>>((ref) async {
  final databaseService = ref.watch(databaseServiceProvider);
  return await databaseService.getDatabaseStats();
});

// Sessions needing sync provider
final sessionsNeedingSyncProvider = FutureProvider<List<DiagnosticSession>>((ref) async {
  final databaseService = ref.watch(databaseServiceProvider);
  return await databaseService.getSessionsNeedingSync();
});
