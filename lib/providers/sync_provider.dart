import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/sync_service.dart';
import '../models/enums.dart';

// Sync service provider
final syncServiceProvider = Provider<SyncService>((ref) {
  final syncService = SyncService();
  // Initialize sync service when created
  syncService.initialize().catchError((e) {
    // Sync service initialization failed
  });
  ref.onDispose(() => syncService.dispose());
  return syncService;
});

// Sync status provider
final syncStatusProvider = StreamProvider<SyncStatus>((ref) {
  final syncService = ref.watch(syncServiceProvider);
  return syncService.syncStatusStream;
});

// Sync progress provider
final syncProgressProvider = StreamProvider<double>((ref) {
  final syncService = ref.watch(syncServiceProvider);
  return syncService.syncProgressStream;
});

// Manual sync trigger provider
final manualSyncProvider = FutureProvider.family<SyncResult, bool>((ref, forceSync) async {
  final syncService = ref.watch(syncServiceProvider);
  
  if (forceSync) {
    return await syncService.syncPendingData();
  }
  
  return SyncResult(success: true, message: 'No sync requested');
});

// Sync stats provider
final syncStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final syncService = ref.watch(syncServiceProvider);
  return await syncService.getSyncStats();
});
