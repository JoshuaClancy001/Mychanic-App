import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/diagnostic_session.dart';
import '../models/enums.dart';
import '../services/database_service.dart';
import '../services/supabase_service.dart';
import '../services/sync_service.dart';
import 'database_provider.dart';

/// State for session history management
class SessionHistoryState {
  final List<DiagnosticSession> sessions;
  final bool isLoading;
  final String? errorMessage;
  final String searchQuery;
  final SessionFilter filter;
  final Set<String> chatSearchMatchingIds; // Session IDs matching chat message search

  const SessionHistoryState({
    this.sessions = const [],
    this.isLoading = false,
    this.errorMessage,
    this.searchQuery = '',
    this.filter = SessionFilter.all,
    this.chatSearchMatchingIds = const {},
  });

  SessionHistoryState copyWith({
    List<DiagnosticSession>? sessions,
    bool? isLoading,
    String? errorMessage,
    String? searchQuery,
    SessionFilter? filter,
    Set<String>? chatSearchMatchingIds,
  }) {
    return SessionHistoryState(
      sessions: sessions ?? this.sessions,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      searchQuery: searchQuery ?? this.searchQuery,
      filter: filter ?? this.filter,
      chatSearchMatchingIds: chatSearchMatchingIds ?? this.chatSearchMatchingIds,
    );
  }

  List<DiagnosticSession> get filteredSessions {
    var filtered = sessions;

    // Apply search filter
    if (searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((session) {
        // Search through session metadata
        final metadataMatch = 
          (session.vehicle.vin?.toLowerCase() ?? '').contains(query) ||
          (session.vehicle.make?.toLowerCase() ?? '').contains(query) ||
          (session.vehicle.model?.toLowerCase() ?? '').contains(query) ||
          session.dtcCodesString.toLowerCase().contains(query) ||
          session.symptoms.toLowerCase().contains(query) ||
          (session.title?.toLowerCase() ?? '').contains(query);
        
        if (metadataMatch) return true;
        
        // Search through chat messages - check if this session ID matched the chat search
        return chatSearchMatchingIds.contains(session.id);
      }).toList();
    }

    // Apply status filter
    switch (filter) {
      case SessionFilter.completed:
        filtered = filtered.where((s) => s.isCompleted).toList();
        break;
      case SessionFilter.inProgress:
        filtered = filtered.where((s) => !s.isCompleted).toList();
        break;
      case SessionFilter.all:
        break;
    }

    return filtered;
  }
  

  bool get hasError => errorMessage != null;
  bool get isEmpty => sessions.isEmpty && !isLoading;
  bool get hasSearchResults => searchQuery.isNotEmpty && filteredSessions.isNotEmpty;
  bool get hasNoSearchResults => searchQuery.isNotEmpty && filteredSessions.isEmpty;
}

enum SessionFilter {
  all,
  completed,
  inProgress,
}

extension SessionFilterExtension on SessionFilter {
  String get displayName {
    switch (this) {
      case SessionFilter.all:
        return 'All Sessions';
      case SessionFilter.completed:
        return 'Completed';
      case SessionFilter.inProgress:
        return 'In Progress';
    }
  }

  String get description {
    switch (this) {
      case SessionFilter.all:
        return 'Show all diagnostic sessions';
      case SessionFilter.completed:
        return 'Show only completed sessions';
      case SessionFilter.inProgress:
        return 'Show sessions still in progress';
    }
  }
}

/// Session history notifier
class SessionHistoryNotifier extends StateNotifier<SessionHistoryState> {
  final DatabaseService _databaseService;
  final SupabaseService _supabaseService;
  final SyncService _syncService;

  SessionHistoryNotifier(
    this._databaseService,
    this._supabaseService,
    this._syncService,
  ) : super(const SessionHistoryState());

  /// Industry standard: Load sessions from LOCAL database ONLY (fast, no network calls)
  /// This is called on every screen navigation and should be instant
  /// Use refreshSessions() for background sync from Supabase
  Future<void> loadSessions() async {
    // Industry standard: Don't show loading if we already have data (prevents flash)
    final shouldShowLoading = state.sessions.isEmpty;
    if (shouldShowLoading) {
      state = state.copyWith(isLoading: true, errorMessage: null);
    }

    try {
      // ALWAYS load from local DB (instant, no network call)
      final sessions = await _databaseService.getAllSessions();
      
      state = state.copyWith(
        sessions: sessions,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load sessions: $e',
      );
    }
  }

  /// Industry standard: Background sync from Supabase (manual refresh or app startup)
  /// Downloads from cloud, MERGES with local data (doesn't overwrite), updates UI
  /// This is the ONLY method that should call Supabase downloadSessions()
  Future<void> refreshSessions() async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      // Try to sync from Supabase
      if (SupabaseService.isAvailable) {
        try {
          // Download latest sessions from Supabase
          final supabaseSessions = await _supabaseService.downloadSessions();
          
          // Industry standard: MERGE strategy (don't overwrite local changes)
          // 1. Get current local sessions
          final localSessions = await _databaseService.getAllSessions();
          
          // 2. Merge: Supabase sessions take precedence for synced data
          //    But keep local-only sessions that haven't been synced yet
          final Map<String, DiagnosticSession> mergedMap = {};
          
          // Add local sessions first (as base)
          for (final session in localSessions) {
            mergedMap[session.id] = session;
          }
          
          // Overlay Supabase sessions (these are newer/canonical)
          for (final session in supabaseSessions) {
            mergedMap[session.id] = session.copyWith(syncStatus: SyncStatus.synced);
            // Save to local DB
            await _databaseService.upsertSession(
              session.copyWith(syncStatus: SyncStatus.synced)
            );
          }
          
          // Convert back to list, sorted by date
          final mergedSessions = mergedMap.values.toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          
          state = state.copyWith(
            sessions: mergedSessions,
            isLoading: false,
            errorMessage: null,
          );
        } catch (supabaseError) {
          // If Supabase fails, just load from local DB (don't show error)
          final sessions = await _databaseService.getAllSessions();
          state = state.copyWith(
            sessions: sessions,
            isLoading: false,
            errorMessage: null, // Don't show error - offline is OK
          );
        }
      } else {
        // No Supabase, just load from local DB
        final sessions = await _databaseService.getAllSessions();
        state = state.copyWith(
          sessions: sessions,
          isLoading: false,
          errorMessage: null,
        );
      }
    } catch (e) {
      // Even on error, try to load from local DB
      try {
        final sessions = await _databaseService.getAllSessions();
        state = state.copyWith(
          sessions: sessions,
          isLoading: false,
          errorMessage: 'Sync failed, showing local data',
        );
      } catch (localError) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Failed to load sessions: $localError',
        );
      }
    }
  }

  /// Search sessions - searches through metadata and chat messages
  Future<void> searchSessions(String query) async {
    // Clear previous results if query is empty
    if (query.isEmpty) {
      state = state.copyWith(
        searchQuery: '',
        chatSearchMatchingIds: {},
      );
      return;
    }
    
    // Update state with new query
    state = state.copyWith(searchQuery: query);
    
    // Industry standard: Search through chat messages in database
    // This searches the messages_data JSONB column in Supabase
    try {
      if (SupabaseService.isAvailable) {
        // Search in Supabase messages_data JSONB field
        final results = await SupabaseService.client
            .from('diagnostic_sessions')
            .select('id')
            .ilike('messages_data::text', '%$query%');
        
        if (results != null) {
          final matchingIds = results
              .map((row) => row['id'] as String)
              .toSet();
          
          // Update state with matching session IDs
          state = state.copyWith(
            searchQuery: query,
            chatSearchMatchingIds: matchingIds,
          );
        }
      }
    } catch (e) {
      // Continue with metadata-only search on error
    }
  }

  /// Clear search
  void clearSearch() {
    state = state.copyWith(
      searchQuery: '',
      chatSearchMatchingIds: {},
    );
  }

  /// Set filter
  void setFilter(SessionFilter filter) {
    state = state.copyWith(filter: filter);
  }

  /// Delete a session - Industry standard: Delete from both local and cloud storage
  Future<bool> deleteSession(String sessionId) async {
    try {
      // Find session before deleting to get supabaseId
      final session = state.sessions.firstWhere(
        (s) => s.id == sessionId,
        orElse: () => throw Exception('Session not found'),
      );
      
      // Delete from local database
      final deletedCount = await _databaseService.deleteSession(sessionId);
      
      if (deletedCount > 0) {
        // Delete from Supabase if session is synced
        if (session.supabaseId != null && SupabaseService.isAvailable) {
          await _supabaseService.deleteSession(session.supabaseId!);
        }
        
        // Remove from local state
        final updatedSessions = state.sessions
            .where((s) => s.id != sessionId)
            .toList();
        
        state = state.copyWith(sessions: updatedSessions);

        return true;
      }
      return false;
    } catch (e) {
      state = state.copyWith(errorMessage: 'Failed to delete session: $e');
      return false;
    }
  }

  /// Industry standard: Optimistic update (update UI immediately, sync in background)
  /// Saves to local DB first, updates state, then syncs to Supabase asynchronously
  Future<bool> saveSession(DiagnosticSession session) async {
    try {
      // 1. Save to local database FIRST (source of truth for UI)
      await _databaseService.upsertSession(session);
      
      // 2. Optimistic update: Update state immediately (don't wait for Supabase)
      final existingIndex = state.sessions.indexWhere((s) => s.id == session.id);
      List<DiagnosticSession> updatedSessions;
      
      if (existingIndex >= 0) {
        // Update existing session
        updatedSessions = List.from(state.sessions);
        updatedSessions[existingIndex] = session;
      } else {
        // Add new session at the beginning (most recent first)
        updatedSessions = [session, ...state.sessions];
      }
      
      state = state.copyWith(sessions: updatedSessions);

      // 3. Background sync to Supabase (async, don't wait)
      if (SupabaseService.isAvailable) {
        _syncService.syncPendingData().catchError((e) {
          // Silently fail - will retry later
          return SyncResult(
            success: false,
            message: 'Sync failed: $e',
            syncedCount: 0,
            totalCount: 0,
          );
        });
      }

      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: 'Failed to save session: $e');
      return false;
    }
  }
  
  /// Industry standard: Initialize on app startup
  /// Loads from local DB (instant), then syncs from Supabase in background
  Future<void> initialize() async {
    // 1. Load from local DB immediately (instant UI)
    await loadSessions();
    
    // 2. Sync from Supabase in background (don't wait)
    if (SupabaseService.isAvailable) {
      refreshSessions().catchError((e) {
        // Silently fail - user already has local data
      });
    }
  }

  /// Get session by ID
  // Removed: getSession() - now handled by sessionByIdProvider which watches state reactively

  /// Export session data (placeholder implementation)
  Future<String?> exportSession(String sessionId) async {
    try {
      final session = state.sessions.firstWhere(
        (s) => s.id == sessionId,
        orElse: () => throw Exception('Session not found'),
      );
      if (session == null) return null;

      // For now, return JSON string
      // In a real app, you'd implement PDF/CSV export
      return session.toJson();
    } catch (e) {
      state = state.copyWith(errorMessage: 'Failed to export session: $e');
      return null;
    }
  }

  /// Get session statistics
  // Removed: getStatistics() - now handled by sessionStatisticsProvider which watches state reactively

  /// Clear error message
  void clearError() {
    state = state.copyWith(errorMessage: null);
  }
}

/// Provider for session history
final sessionHistoryProvider = StateNotifierProvider<SessionHistoryNotifier, SessionHistoryState>((ref) {
  final databaseService = ref.watch(databaseServiceProvider);
  final supabaseService = SupabaseService();
  final syncService = SyncService();

  return SessionHistoryNotifier(databaseService, supabaseService, syncService);
});

/// Convenience providers
final filteredSessionsProvider = Provider<List<DiagnosticSession>>((ref) {
  return ref.watch(sessionHistoryProvider).filteredSessions;
});

// Industry standard: Watch the state (sessionHistoryProvider), not the notifier
// This ensures the provider rebuilds when state changes
final sessionStatisticsProvider = Provider<Map<String, dynamic>>((ref) {
  final state = ref.watch(sessionHistoryProvider);
  final sessions = state.sessions;
  
  if (sessions.isEmpty) {
    return {
      'total': 0,
      'completed': 0,
      'inProgress': 0,
      'completion_rate': 0.0,
      'total_steps_completed': 0,
      'most_common_dtc': 'None',
      'most_common_make': 'None',
    };
  }

  final completedSessions = sessions.where((s) => s.isCompleted).length;
  final inProgressSessions = sessions.length - completedSessions;
  final completionRate = sessions.isNotEmpty ? (completedSessions / sessions.length) : 0.0;
  
  final totalStepsCompleted = sessions.fold<int>(
    0, (sum, session) => sum + session.completedStepsCount
  );
  
  // Find most common DTC
  final dtcCounts = <String, int>{};
  for (final session in sessions) {
    for (final dtc in session.dtcCodes) {
      dtcCounts[dtc] = (dtcCounts[dtc] ?? 0) + 1;
    }
  }
  final mostCommonDtc = dtcCounts.isNotEmpty 
      ? dtcCounts.entries.reduce((a, b) => a.value > b.value ? a : b).key
      : 'None';
  
  // Find most common make
  final makeCounts = <String, int>{};
  for (final session in sessions) {
    final make = session.vehicle.make;
    if (make != null && make != 'Unknown') {
      makeCounts[make] = (makeCounts[make] ?? 0) + 1;
    }
  }
  final mostCommonMake = makeCounts.isNotEmpty 
      ? makeCounts.entries.reduce((a, b) => a.value > b.value ? a : b).key
      : 'None';
  
  return {
    'total': sessions.length,
    'completed': completedSessions,
    'inProgress': inProgressSessions,
    'completion_rate': completionRate,
    'total_steps_completed': totalStepsCompleted,
    'most_common_dtc': mostCommonDtc,
    'most_common_make': mostCommonMake,
  };
});

final sessionByIdProvider = Provider.family<DiagnosticSession?, String>((ref, sessionId) {
  final state = ref.watch(sessionHistoryProvider);
  try {
    return state.sessions.firstWhere((session) => session.id == sessionId);
  } catch (e) {
    // Session not found, return null
    return null;
  }
});
