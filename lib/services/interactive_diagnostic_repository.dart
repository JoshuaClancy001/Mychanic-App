import 'package:flutter/foundation.dart';
import '../models/vehicle.dart';
import 'supabase_service.dart';
import 'loki_service.dart';

/// Repository for persisting and loading interactive diagnostic sessions
class InteractiveDiagnosticRepository {
  /// Create a new diagnostic session in the database
  /// Returns the session ID if successful
  /// Vehicle information and follow-up answers are now captured at session creation
  Future<String?> createSession({
    required String sessionId,
    required String userId,
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    Map<String, dynamic>? followUpAnswers,
  }) async {
    if (!SupabaseService.isAvailable) {
      if (kDebugMode) {
        print('[InteractiveDiagnosticRepository] Supabase not available');
      }
      return null;
    }

    final sw = Stopwatch()..start();
    try {
      final client = SupabaseService.client;
      final now = DateTime.now().toUtc().toIso8601String();

      final sessionData = {
        'id': sessionId,
        'user_id': userId,
        // Store denormalized vehicle fields (no redundant JSONB)
        'vin': vehicle.vin,
        'vehicle_year': vehicle.year,
        'vehicle_make': vehicle.make,
        'vehicle_model': vehicle.model,
        'dtc_codes': dtcCodes,
        'symptoms': symptoms,
        // Capture follow-up answers at session creation time
        'follow_up_answers': followUpAnswers,
        'status': 'inProgress',
        'created_at': now,
        'updated_at': now,
      };

      await client
          .from('interactive_diagnostic_sessions')
          .upsert(sessionData, onConflict: 'id');

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'upsert', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);
      if (kDebugMode) {
        print('[InteractiveDiagnosticRepository] Session created: $sessionId');
      }

      return sessionId;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'upsert', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) {
        print('[InteractiveDiagnosticRepository] Error creating session: $e');
      }
      return null;
    }
  }

  /// Create the root node for a session
  Future<bool> createRootNode({
    required String nodeId,
    required String sessionId,
    required Map<String, dynamic> nodeData,
  }) async {
    if (!SupabaseService.isAvailable) return false;
    final sw = Stopwatch()..start();

    try {
      final client = SupabaseService.client;
      final now = DateTime.now().toUtc().toIso8601String();

      final rootNodeData = {
        'id': nodeId,
        'session_id': sessionId,
        'parent_id': null,
        'node_type': 'root',
        'depth': 0,
        'node_data': nodeData,
        'created_at': now,
      };

      await client
          .from('decision_tree_nodes')
          .upsert(rootNodeData, onConflict: 'id');

      // Update session with root node ID
      await client
          .from('interactive_diagnostic_sessions')
          .update({'root_node_id': nodeId})
          .eq('id', sessionId);

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'upsert', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds);
      if (kDebugMode) {
        print('[InteractiveDiagnosticRepository] Root node created: $nodeId');
      }

      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'upsert', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) {
        print('[InteractiveDiagnosticRepository] Error creating root node: $e');
      }
      return false;
    }
  }

  /// Save a single decision node
  Future<bool> saveNode({
    required String nodeId,
    required String sessionId,
    required String? parentId,
    required String nodeType,
    required Map<String, dynamic> nodeData,
    required int depth,
  }) async {
    if (!SupabaseService.isAvailable) return false;
    final sw = Stopwatch()..start();

    try {
      final client = SupabaseService.client;
      final now = DateTime.now().toUtc().toIso8601String();

      final data = {
        'id': nodeId,
        'session_id': sessionId,
        'parent_id': parentId,
        'node_type': nodeType,
        'depth': depth,
        'node_data': nodeData,
        'created_at': now,
      };

      // Upsert: insert if new, update if exists
      await client
          .from('decision_tree_nodes')
          .upsert(data, onConflict: 'id')
          .select();

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'upsert', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'upsert', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) {
        print('[InteractiveDiagnosticRepository] Error saving node: $e');
      }
      return false;
    }
  }

  /// Save multiple nodes in batch
  /// Use for batch persist when session is saved
  Future<bool> saveNodes({
    required String sessionId,
    required List<Map<String, dynamic>> nodes,
  }) async {
    if (!SupabaseService.isAvailable || nodes.isEmpty) return false;
    final sw = Stopwatch()..start();

    try {
      final client = SupabaseService.client;
      final now = DateTime.now().toUtc().toIso8601String();

      // Prepare nodes with timestamps
      final nodesToSave = nodes.map((node) {
        return {...node, 'created_at': node['created_at'] ?? now};
      }).toList();

      await client
          .from('decision_tree_nodes')
          .upsert(nodesToSave, onConflict: 'id');

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'upsert', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds);
      if (kDebugMode) {
        print('[InteractiveDiagnosticRepository] Saved ${nodes.length} nodes');
      }

      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'upsert', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) {
        print('[InteractiveDiagnosticRepository] Error saving nodes: $e');
      }
      return false;
    }
  }

  /// Load a session and all its nodes from the database
  Future<({Map<String, dynamic>? session, List<Map<String, dynamic>> nodes})>
  loadSession(String sessionId) async {
    if (!SupabaseService.isAvailable) {
      return (session: null, nodes: <Map<String, dynamic>>[]);
    }
    final sw = Stopwatch()..start();

    try {
      final client = SupabaseService.client;

      // Fetch session
      final sessionData = await client
          .from('interactive_diagnostic_sessions')
          .select('*')
          .eq('id', sessionId)
          .maybeSingle();

      // Fetch all nodes for session
      final nodesData = await client
          .from('decision_tree_nodes')
          .select('*')
          .eq('session_id', sessionId)
          .order('created_at');

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'select', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);
      if (kDebugMode) {
        print(
          '[InteractiveDiagnosticRepository] Loaded session: $sessionId with ${nodesData.length} nodes',
        );
      }

      return (
        session: sessionData,
        nodes: List<Map<String, dynamic>>.from(nodesData as List),
      );
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'select', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) {
        print('[InteractiveDiagnosticRepository] Error loading session: $e');
      }
      return (session: null, nodes: <Map<String, dynamic>>[]);
    }
  }

  /// Load all sessions for a user
  Future<List<Map<String, dynamic>>> loadUserSessions(String userId) async {
    if (!SupabaseService.isAvailable) return [];
    final sw = Stopwatch()..start();

    try {
      final client = SupabaseService.client;

      final sessions = await client
          .from('interactive_diagnostic_sessions')
          .select('*')
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'select', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);
      if (kDebugMode) {
        print(
          '[InteractiveDiagnosticRepository] Loaded ${sessions.length} sessions for user',
        );
      }

      return List<Map<String, dynamic>>.from(sessions as List);
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'select', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      if (kDebugMode) {
        print(
          '[InteractiveDiagnosticRepository] Error loading user sessions: $e',
        );
      }
      return [];
    }
  }

  /// Update session status (inProgress, completed, abandoned)
  Future<bool> updateSessionStatus({
    required String sessionId,
    required String status,
    String? completedAtString,
    String? finalDiagnosisId,
  }) async {
    if (!SupabaseService.isAvailable) return false;
    final sw = Stopwatch()..start();

    try {
      final client = SupabaseService.client;
      final now = DateTime.now().toUtc().toIso8601String();

      final updates = {
        'status': status,
        'updated_at': now,
        if (status == 'completed') 'completed_at': completedAtString ?? now,
        if (finalDiagnosisId != null) 'final_diagnosis_id': finalDiagnosisId,
      };

      await client
          .from('interactive_diagnostic_sessions')
          .update(updates)
          .eq('id', sessionId);

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'update', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);
      if (kDebugMode) {
        print(
          '[InteractiveDiagnosticRepository] Updated session status: $status',
        );
      }

      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'update', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) {
        print(
          '[InteractiveDiagnosticRepository] Error updating session status: $e',
        );
      }
      return false;
    }
  }

  /// Cache TSB response for a session
  Future<bool> cacheTSBResponse({
    required String sessionId,
    required Map<String, dynamic> tsbData,
  }) async {
    if (!SupabaseService.isAvailable) return false;
    final sw = Stopwatch()..start();

    try {
      final client = SupabaseService.client;
      final now = DateTime.now().toUtc().toIso8601String();

      final cacheData = {
        'id': sessionId,
        'session_id': sessionId,
        'tsb_data': tsbData,
        'cached_at': now,
      };

      // Upsert: one cache record per session
      await client
          .from('interactive_session_tsbcache')
          .upsert(cacheData, onConflict: 'session_id');

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'upsert', table: 'interactive_session_tsbcache', responseTimeMs: sw.elapsedMilliseconds);
      if (kDebugMode) {
        print('[InteractiveDiagnosticRepository] Cached TSB response');
      }

      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'upsert', table: 'interactive_session_tsbcache', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) {
        print('[InteractiveDiagnosticRepository] Error caching TSB: $e');
      }
      return false;
    }
  }

  /// Retrieve cached TSB response
  Future<Map<String, dynamic>?> getTSBCache(String sessionId) async {
    if (!SupabaseService.isAvailable) return null;
    final sw = Stopwatch()..start();

    try {
      final client = SupabaseService.client;

      final cacheData = await client
          .from('interactive_session_tsbcache')
          .select('tsb_data')
          .eq('session_id', sessionId)
          .maybeSingle();

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'select', table: 'interactive_session_tsbcache', responseTimeMs: sw.elapsedMilliseconds);
      if (cacheData != null) {
        return cacheData['tsb_data'] as Map<String, dynamic>?;
      }

      return null;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'select', table: 'interactive_session_tsbcache', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) {
        print(
          '[InteractiveDiagnosticRepository] Error retrieving TSB cache: $e',
        );
      }
      return null;
    }
  }

  /// Mark a node as completed
  Future<bool> completeNode({
    required String nodeId,
    required int computedAt,
  }) async {
    if (!SupabaseService.isAvailable) return false;
    final sw = Stopwatch()..start();

    try {
      final client = SupabaseService.client;

      await client
          .from('decision_tree_nodes')
          .update({'computed_at': computedAt})
          .eq('id', nodeId);

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'update', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'update', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      if (kDebugMode) {
        print('[InteractiveDiagnosticRepository] Error completing node: $e');
      }
      return false;
    }
  }
}
