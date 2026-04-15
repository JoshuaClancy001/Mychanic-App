import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/diagnostic_session.dart';
import '../services/supabase_service.dart';
import '../services/api_client.dart';
import '../services/interactive_diagnostic_repository.dart';
import '../services/loki_service.dart';
import 'auth_provider.dart';

/// Filter for session type (chat vs interactive)
enum SessionTypeFilter { all, chatSessions, interactiveSessions }

extension SessionTypeFilterExtension on SessionTypeFilter {
  String get displayName {
    switch (this) {
      case SessionTypeFilter.all:
        return 'All Sessions';
      case SessionTypeFilter.chatSessions:
        return 'Chat Only';
      case SessionTypeFilter.interactiveSessions:
        return 'Interactive Only';
    }
  }
}

/// State for session history management
class SessionHistoryState {
  final List<DiagnosticSession> sessions;
  final List<Map<String, dynamic>> interactiveSessions;
  final bool isLoading;
  final String? errorMessage;
  final String searchQuery;
  final SessionFilter filter;
  final SessionTypeFilter sessionTypeFilter;
  final Set<String>
  chatSearchMatchingIds; // Session IDs matching chat message search

  const SessionHistoryState({
    this.sessions = const [],
    this.interactiveSessions = const [],
    this.isLoading = false,
    this.errorMessage,
    this.searchQuery = '',
    this.filter = SessionFilter.all,
    this.sessionTypeFilter = SessionTypeFilter.all,
    this.chatSearchMatchingIds = const {},
  });

  SessionHistoryState copyWith({
    List<DiagnosticSession>? sessions,
    List<Map<String, dynamic>>? interactiveSessions,
    bool? isLoading,
    String? errorMessage,
    String? searchQuery,
    SessionFilter? filter,
    SessionTypeFilter? sessionTypeFilter,
    Set<String>? chatSearchMatchingIds,
  }) {
    return SessionHistoryState(
      sessions: sessions ?? this.sessions,
      interactiveSessions: interactiveSessions ?? this.interactiveSessions,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      searchQuery: searchQuery ?? this.searchQuery,
      filter: filter ?? this.filter,
      sessionTypeFilter: sessionTypeFilter ?? this.sessionTypeFilter,
      chatSearchMatchingIds:
          chatSearchMatchingIds ?? this.chatSearchMatchingIds,
    );
  }

  /// Get combined list of all sessions (both types) with filtering applied
  /// Returns List<dynamic> where items are either DiagnosticSession or Map<String, dynamic>
  List<DiagnosticSession> get filteredChatSessions {
    var chatFiltered = sessions;

    // Apply session type filter
    final includeChatSessions =
        sessionTypeFilter == SessionTypeFilter.all ||
        sessionTypeFilter == SessionTypeFilter.chatSessions;

    if (!includeChatSessions) chatFiltered = [];

    // Apply search filter to chat sessions
    if (searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      chatFiltered = chatFiltered.where((session) {
        // Search through session metadata
        final metadataMatch =
            (session.vehicle.vin?.toLowerCase() ?? '').contains(query) ||
            (session.vehicle.make?.toLowerCase() ?? '').contains(query) ||
            (session.vehicle.model?.toLowerCase() ?? '').contains(query) ||
            session.dtcCodesString.toLowerCase().contains(query) ||
            session.symptoms.toLowerCase().contains(query) ||
            (session.title?.toLowerCase() ?? '').contains(query);

        if (metadataMatch) return true;

        // Search through chat messages
        return chatSearchMatchingIds.contains(session.id);
      }).toList();
    }

    // Apply status filter to chat sessions
    switch (filter) {
      case SessionFilter.completed:
        chatFiltered = chatFiltered.where((s) => s.isCompleted).toList();
        break;
      case SessionFilter.inProgress:
        chatFiltered = chatFiltered.where((s) => !s.isCompleted).toList();
        break;
      case SessionFilter.all:
        break;
    }

    return chatFiltered;
  }

  List<Map<String, dynamic>> get filteredInteractiveSessions {
    var interactiveFiltered = interactiveSessions;

    // Apply session type filter
    final includeInteractiveSessions =
        sessionTypeFilter == SessionTypeFilter.all ||
        sessionTypeFilter == SessionTypeFilter.interactiveSessions;

    if (!includeInteractiveSessions) interactiveFiltered = [];

    // Apply search filter to interactive sessions
    // Note: Interactive sessions store vehicle info denormalized (vin, vehicle_year, vehicle_make, vehicle_model)
    if (searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      interactiveFiltered = interactiveFiltered.where((session) {
        final vin = session['vin']?.toString().toLowerCase() ?? '';
        final vehicleYear = session['vehicle_year']?.toString() ?? '';
        final vehicleMake =
            session['vehicle_make']?.toString().toLowerCase() ?? '';
        final vehicleModel =
            session['vehicle_model']?.toString().toLowerCase() ?? '';
        final dtcCodes = session['dtc_codes'] as List?;
        final symptoms = session['symptoms']?.toString().toLowerCase() ?? '';

        final metadataMatch =
            vin.contains(query) ||
            vehicleYear.contains(query) ||
            vehicleMake.contains(query) ||
            vehicleModel.contains(query) ||
            (dtcCodes?.join(',').toLowerCase() ?? '').contains(query) ||
            symptoms.contains(query);

        return metadataMatch;
      }).toList();
    }

    // Apply status filter to interactive sessions
    switch (filter) {
      case SessionFilter.completed:
        interactiveFiltered = interactiveFiltered.where((s) {
          final status = s['status'] as String?;
          return status == 'completed';
        }).toList();
        break;
      case SessionFilter.inProgress:
        interactiveFiltered = interactiveFiltered.where((s) {
          final status = s['status'] as String?;
          return status != 'completed';
        }).toList();
        break;
      case SessionFilter.all:
        break;
    }

    return interactiveFiltered;
  }

  List<dynamic> get filteredSessions {
    final chatFiltered = filteredChatSessions;
    final interactiveFiltered = filteredInteractiveSessions;

    // Combine and return (sort by created_at descending)
    final combined = [...chatFiltered, ...interactiveFiltered];
    combined.sort((a, b) {
      DateTime aTime;
      DateTime bTime;

      if (a is DiagnosticSession) {
        aTime = a.createdAt;
      } else {
        final aMap = a as Map<String, dynamic>;
        final aTimestamp = aMap['created_at'];
        aTime =
            (aTimestamp is int
                    ? DateTime.fromMillisecondsSinceEpoch(aTimestamp)
                    : DateTime.parse(aTimestamp as String))
                .toLocal();
      }

      if (b is DiagnosticSession) {
        bTime = b.createdAt;
      } else {
        final bMap = b as Map<String, dynamic>;
        final bTimestamp = bMap['created_at'];
        bTime =
            (bTimestamp is int
                    ? DateTime.fromMillisecondsSinceEpoch(bTimestamp)
                    : DateTime.parse(bTimestamp as String))
                .toLocal();
      }

      return bTime.compareTo(aTime); // Descending order
    });

    return combined;
  }

  bool get hasError => errorMessage != null;
  bool get isEmpty =>
      sessions.isEmpty && interactiveSessions.isEmpty && !isLoading;
  bool get hasSearchResults =>
      searchQuery.isNotEmpty && filteredSessions.isNotEmpty;
  bool get hasNoSearchResults =>
      searchQuery.isNotEmpty && filteredSessions.isEmpty;
}

enum SessionFilter { all, completed, inProgress }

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

/// Session history notifier - Supabase-only (no local SQLite)
class SessionHistoryNotifier extends StateNotifier<SessionHistoryState> {
  final SupabaseService _supabaseService;
  final InteractiveDiagnosticRepository _interactiveRepository;
  final Ref _ref;

  bool _isFetching = false;

  SessionHistoryNotifier(
    this._supabaseService,
    this._interactiveRepository,
    this._ref,
  ) : super(const SessionHistoryState());

  Future<(List<DiagnosticSession>, List<Map<String, dynamic>>)> _fetchBoth() async {
    final currentUser = _ref.read(currentUserProvider);
    final results = await Future.wait([
      _supabaseService.downloadSessions(),
      if (currentUser?.id != null)
        _interactiveRepository.loadUserSessions(currentUser!.id)
      else
        Future.value(<Map<String, dynamic>>[]),
    ]);
    return (
      results[0] as List<DiagnosticSession>,
      results[1] as List<Map<String, dynamic>>,
    );
  }

  /// Load sessions from Supabase (both chat and interactive)
  Future<void> loadSessions() async {
    if (_isFetching) return;
    _isFetching = true;

    // Don't show loading if we already have data (prevents flash)
    final shouldShowLoading =
        state.sessions.isEmpty && state.interactiveSessions.isEmpty;
    if (shouldShowLoading) {
      state = state.copyWith(isLoading: true, errorMessage: null);
    }

    try {
      if (!SupabaseService.isAvailable) {
        state = state.copyWith(
          isLoading: false,
          errorMessage:
              'No internet connection. Please connect to use Mychanic.',
        );
        return;
      }

      final (chatSessions, interactiveSessions) = await _fetchBoth();

      state = state.copyWith(
        sessions: chatSessions,
        interactiveSessions: interactiveSessions,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load sessions: $e',
      );
    } finally {
      _isFetching = false;
    }
  }

  /// Refresh sessions from Supabase (pull-to-refresh)
  /// Loads both chat and interactive sessions
  Future<void> refreshSessions() async {
    if (_isFetching) return;
    _isFetching = true;
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      if (!SupabaseService.isAvailable) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'No internet connection.',
        );
        return;
      }

      final (chatSessions, interactiveSessions) = await _fetchBoth();

      state = state.copyWith(
        sessions: chatSessions,
        interactiveSessions: interactiveSessions,
        isLoading: false,
        errorMessage: null,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to refresh sessions: $e',
      );
    } finally {
      _isFetching = false;
    }
  }

  /// Search sessions - searches through metadata and chat messages
  Future<void> searchSessions(String query) async {
    // Clear previous results if query is empty
    if (query.isEmpty) {
      state = state.copyWith(searchQuery: '', chatSearchMatchingIds: {});
      return;
    }

    // Update state with new query
    state = state.copyWith(searchQuery: query);

    // Industry standard: Search through chat messages in database
    // This searches the messages_data JSONB column in Supabase
    final sw = Stopwatch()..start();
    try {
      final data = await ApiClient.instance.get(
        '/api/mobile/sessions',
        queryParams: {'search': query},
      );
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'select', table: 'diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);
      final matchingIds = (data['ids'] as List? ?? []).map((id) => id as String).toSet();

      // Update state with matching session IDs
      state = state.copyWith(
        searchQuery: query,
        chatSearchMatchingIds: matchingIds,
      );
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'select', table: 'diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      // Continue with metadata-only search on error
    }
  }

  /// Clear search
  void clearSearch() {
    state = state.copyWith(searchQuery: '', chatSearchMatchingIds: {});
  }

  /// Set status filter (completed/inProgress/all)
  void setFilter(SessionFilter filter) {
    state = state.copyWith(filter: filter);
  }

  /// Set session type filter (chat/interactive/all)
  void setSessionTypeFilter(SessionTypeFilter filter) {
    state = state.copyWith(sessionTypeFilter: filter);
  }

  /// Delete a session from Supabase
  Future<bool> deleteSession(String sessionId) async {
    try {
      if (!SupabaseService.isAvailable) {
        state = state.copyWith(errorMessage: 'No internet connection');
        return false;
      }

      // Delete from Supabase
      final deleted = await _supabaseService.deleteSession(sessionId);

      if (deleted) {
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

  /// Save session to Supabase with optimistic UI update
  Future<bool> saveSession(DiagnosticSession session) async {
    try {
      // 1. Optimistic update: Update state immediately
      final existingIndex = state.sessions.indexWhere(
        (s) => s.id == session.id,
      );
      List<DiagnosticSession> updatedSessions;

      if (existingIndex >= 0) {
        updatedSessions = List.from(state.sessions);
        updatedSessions[existingIndex] = session;
      } else {
        updatedSessions = [session, ...state.sessions];
      }

      state = state.copyWith(sessions: updatedSessions);

      // 2. Save to Supabase
      if (SupabaseService.isAvailable) {
        await _supabaseService.uploadSession(session);
      }

      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: 'Failed to save session: $e');
      return false;
    }
  }

  /// Initialize on app startup - loads from Supabase
  Future<void> initialize() async {
    await loadSessions();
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
final sessionHistoryProvider =
    StateNotifierProvider<SessionHistoryNotifier, SessionHistoryState>((ref) {
      final supabaseService = SupabaseService();
      final interactiveRepository = InteractiveDiagnosticRepository();

      return SessionHistoryNotifier(
        supabaseService,
        interactiveRepository,
        ref,
      );
    });

/// Convenience providers
final filteredSessionsProvider = Provider<List<dynamic>>((ref) {
  return ref.watch(sessionHistoryProvider).filteredSessions;
});

// Industry standard: Watch the state (sessionHistoryProvider), not the notifier
// This ensures the provider rebuilds when state changes
final sessionStatisticsProvider = Provider<Map<String, dynamic>>((ref) {
  final state = ref.watch(sessionHistoryProvider);
  final sessions = state.sessions;
  final interactiveSessions = state.interactiveSessions;

  if (sessions.isEmpty && interactiveSessions.isEmpty) {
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
  final completedInteractiveSessions = interactiveSessions
      .where((s) => s['final_diagnosis_id'] != null)
      .length;
  final inProgressSessions = sessions.length - completedSessions;
  final totalSessions = sessions.length + interactiveSessions.length;
  final completionRate = totalSessions > 0
      ? ((completedSessions + completedInteractiveSessions) / totalSessions)
      : 0.0;

  final totalStepsCompleted = sessions.fold<int>(
    0,
    (sum, session) => sum + session.completedStepsCount,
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
    'total': sessions.length + interactiveSessions.length,
    'completed': completedSessions + completedInteractiveSessions,
    'inProgress': inProgressSessions,
    'completion_rate': completionRate,
    'total_steps_completed': totalStepsCompleted,
    'most_common_dtc': mostCommonDtc,
    'most_common_make': mostCommonMake,
  };
});

final sessionByIdProvider = Provider.family<DiagnosticSession?, String>((
  ref,
  sessionId,
) {
  final state = ref.watch(sessionHistoryProvider);
  try {
    return state.sessions.firstWhere((session) => session.id == sessionId);
  } catch (e) {
    // Session not found, return null
    return null;
  }
});
