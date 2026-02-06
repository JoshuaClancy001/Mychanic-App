import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../models/diagnostic_session.dart';
import '../models/enums.dart';
import 'database_service.dart';
import 'supabase_service.dart';

class SyncService {
  final DatabaseService _databaseService = DatabaseService();
  final SupabaseService _supabaseService = SupabaseService();
  final Connectivity _connectivity = Connectivity();
  
  Timer? _syncTimer;
  bool _isSyncing = false;
  
  // Stream controllers for sync status
  final _syncStatusController = StreamController<SyncStatus>.broadcast();
  final _syncProgressController = StreamController<double>.broadcast();
  
  // Public streams
  Stream<SyncStatus> get syncStatusStream => _syncStatusController.stream;
  Stream<double> get syncProgressStream => _syncProgressController.stream;
  
  // Current sync status
  SyncStatus _currentSyncStatus = SyncStatus.localOnly;
  SyncStatus get currentSyncStatus => _currentSyncStatus;

  // Initialize sync service
  Future<void> initialize() async {
    // Check initial connectivity
    await _updateSyncStatus();
    
    // Listen for connectivity changes
    _connectivity.onConnectivityChanged.listen((List<ConnectivityResult> connectivityResults) {
      _handleConnectivityChange(connectivityResults);
    });
    
    // Start periodic sync (every 5 minutes when online)
    _startPeriodicSync();
  }

  // Handle connectivity changes  
  void _handleConnectivityChange(List<ConnectivityResult> results) async {
    // Check if any connection type is available
    final isConnected = results.any((result) => 
        result == ConnectivityResult.wifi || 
        result == ConnectivityResult.mobile);
    
    if (isConnected && !_isSyncing) {
      await _updateSyncStatus();
      await syncPendingData();
    } else if (!isConnected) {
      _updateSyncStatusValue(SyncStatus.localOnly);
    }
  }

  // Update sync status based on connectivity and Supabase availability
  Future<void> _updateSyncStatus() async {
    try {
      final connectivityResult = await _connectivity.checkConnectivity();
      final isConnected = connectivityResult == ConnectivityResult.wifi || 
                          connectivityResult == ConnectivityResult.mobile;
      
      if (!isConnected) {
        _updateSyncStatusValue(SyncStatus.localOnly);
        return;
      }
      
      if (!SupabaseService.isAvailable) {
        _updateSyncStatusValue(SyncStatus.localOnly);
        return;
      }
      
      // Test Supabase connection
      final canConnect = await _supabaseService.testConnection();
      if (canConnect) {
        // Check if there are pending syncs
        final pendingSessions = await _databaseService.getSessionsNeedingSync();
        _updateSyncStatusValue(
          pendingSessions.isEmpty ? SyncStatus.synced : SyncStatus.pendingSync
        );
      } else {
        _updateSyncStatusValue(SyncStatus.syncFailed);
      }
    } catch (e) {
      // Error updating sync status
      _updateSyncStatusValue(SyncStatus.syncFailed);
    }
  }

  // Update sync status and notify listeners
  void _updateSyncStatusValue(SyncStatus status) {
    if (_currentSyncStatus != status) {
      _currentSyncStatus = status;
      _syncStatusController.add(status);
    }
  }

  // Start periodic sync
  void _startPeriodicSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (!_isSyncing && _currentSyncStatus != SyncStatus.localOnly) {
        syncPendingData();
      }
    });
  }

  // Sync all pending data
  Future<SyncResult> syncPendingData() async {
    if (_isSyncing) {
      return SyncResult(success: false, message: 'Sync already in progress');
    }

    if (!SupabaseService.isAvailable) {
      return SyncResult(success: false, message: 'Supabase not available');
    }

    _isSyncing = true;
    _syncProgressController.add(0.0);
    
    try {
      final pendingSessions = await _databaseService.getSessionsNeedingSync();
      
      if (pendingSessions.isEmpty) {
        _updateSyncStatusValue(SyncStatus.synced);
        return SyncResult(success: true, message: 'No data to sync');
      }

      int syncedCount = 0;
      final totalCount = pendingSessions.length;
      
      for (int i = 0; i < pendingSessions.length; i++) {
        final session = pendingSessions[i];
        
        try {
          String? supabaseId;
          
          // Upload or update session
          if (session.supabaseId != null) {
            // Update existing session
            final success = await _supabaseService.updateSession(session);
            if (success) {
              supabaseId = session.supabaseId;
            }
          } else {
            // Upload new session
            supabaseId = await _supabaseService.uploadSession(session);
          }
          
          if (supabaseId != null) {
            // Update local sync status
            await _databaseService.updateSessionSyncStatus(
              session.id, 
              SyncStatus.synced.toJson(),
              supabaseId: supabaseId,
            );
            
            // NOTE: Old feedback sync removed - new system uses session_reviews table
            // Feedback is now saved directly in chat_screen.dart via saveSessionReview()
            
            // Sync conversation data
            final conversations = await _databaseService.getConversationsForSession(session.id);
            for (final conversation in conversations) {
              try {
                // Create conversation data with Supabase session ID
                final conversationWithSupabaseId = conversation.copyWith(
                  sessionId: supabaseId,
                );
                await _supabaseService.uploadConversationData(conversationWithSupabaseId);
              } catch (e) {
                // Failed to sync conversation
                // Continue with other conversations
              }
            }
            
            syncedCount++;
          } else {
            // Mark as sync failed
            await _databaseService.updateSessionSyncStatus(
              session.id, 
              SyncStatus.syncFailed.toJson(),
            );
          }
        } catch (e) {
          // Failed to sync session
          await _databaseService.updateSessionSyncStatus(
            session.id, 
            SyncStatus.syncFailed.toJson(),
          );
        }
        
        // Update progress
        _syncProgressController.add((i + 1) / totalCount);
      }
      
      _updateSyncStatusValue(SyncStatus.synced);
      
      return SyncResult(
        success: true,
        message: 'Synced $syncedCount of $totalCount sessions',
        syncedCount: syncedCount,
        totalCount: totalCount,
      );
      
    } catch (e) {
      _updateSyncStatusValue(SyncStatus.syncFailed);
      return SyncResult(success: false, message: 'Sync failed: $e');
    } finally {
      _isSyncing = false;
      _syncProgressController.add(1.0);
    }
  }

  // Force sync a specific session
  Future<bool> syncSession(DiagnosticSession session) async {
    if (!SupabaseService.isAvailable) return false;
    
    try {
      // Mark as pending sync
      await _databaseService.updateSessionSyncStatus(
        session.id, 
        SyncStatus.pendingSync.toJson(),
      );
      
      String? supabaseId;
      
      if (session.supabaseId != null) {
        final success = await _supabaseService.updateSession(session);
        if (success) {
          supabaseId = session.supabaseId;
        }
      } else {
        supabaseId = await _supabaseService.uploadSession(session);
      }
      
      if (supabaseId != null) {
        await _databaseService.updateSessionSyncStatus(
          session.id, 
          SyncStatus.synced.toJson(),
          supabaseId: supabaseId,
        );
        
        await _updateSyncStatus();
        return true;
      } else {
        await _databaseService.updateSessionSyncStatus(
          session.id, 
          SyncStatus.syncFailed.toJson(),
        );
        return false;
      }
    } catch (e) {
      // Failed to sync individual session
      await _databaseService.updateSessionSyncStatus(
        session.id, 
        SyncStatus.syncFailed.toJson(),
      );
      return false;
    }
  }

  // Download all data from cloud (for data recovery)
  Future<SyncResult> downloadAllData() async {
    if (!SupabaseService.isAvailable) {
      return SyncResult(success: false, message: 'Supabase not available');
    }
    
    try {
      _syncProgressController.add(0.0);
      
      // Download all sessions
      final cloudSessions = await _supabaseService.downloadSessions();
      _syncProgressController.add(0.5);
      
      int importedCount = 0;
      
      for (final cloudSession in cloudSessions) {
        // Check if session already exists locally
        final localSession = await _databaseService.getSession(cloudSession.id);
        
        if (localSession == null) {
          // Import new session
          final sessionWithSyncedStatus = cloudSession.copyWith(
            syncStatus: SyncStatus.synced,
          );
          
          await _databaseService.upsertSession(sessionWithSyncedStatus);
          importedCount++;
        } else if (localSession.updatedAt != null && 
                   cloudSession.updatedAt != null && 
                   cloudSession.updatedAt!.isAfter(localSession.updatedAt!)) {
          // Update with newer cloud data
          final updatedSession = cloudSession.copyWith(
            id: localSession.id, // Keep local ID
            syncStatus: SyncStatus.synced,
          );
          
          await _databaseService.upsertSession(updatedSession);
          importedCount++;
        }
      }
      
      _syncProgressController.add(1.0);
      _updateSyncStatusValue(SyncStatus.synced);
      
      return SyncResult(
        success: true,
        message: 'Downloaded $importedCount new/updated sessions',
        syncedCount: importedCount,
        totalCount: cloudSessions.length,
      );
      
    } catch (e) {
      return SyncResult(success: false, message: 'Download failed: $e');
    }
  }

  // Get sync statistics
  Future<Map<String, dynamic>> getSyncStats() async {
    final dbStats = await _databaseService.getDatabaseStats();
    final pendingSessions = await _databaseService.getSessionsNeedingSync();
    
    return {
      'local_sessions': dbStats['sessions'] ?? 0,
      'pending_sync': pendingSessions.length,
      'sync_status': _currentSyncStatus.toJson(),
      'is_syncing': _isSyncing,
      'supabase_available': SupabaseService.isAvailable,
    };
  }

  // Dispose resources
  void dispose() {
    _syncTimer?.cancel();
    _syncStatusController.close();
    _syncProgressController.close();
  }
}

// Sync result model
class SyncResult {
  final bool success;
  final String message;
  final int? syncedCount;
  final int? totalCount;
  
  const SyncResult({
    required this.success,
    required this.message,
    this.syncedCount,
    this.totalCount,
  });
  
  @override
  String toString() {
    return 'SyncResult(success: $success, message: $message, synced: $syncedCount/$totalCount)';
  }
}
