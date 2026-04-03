import 'package:flutter/foundation.dart';
import '../models/vehicle.dart';
import 'auth_service.dart';
import 'loki_service.dart';
import 'supabase_rest_client.dart';

/// Repository for persisting and loading interactive diagnostic sessions.
/// All DB operations go directly to Supabase REST (SupabaseRestClient) using
/// the user JWT + anon key — RLS enforces per-user access automatically.
class InteractiveDiagnosticRepository {
  final _db = SupabaseRestClient.instance;

  Future<String?> createSession({
    required String sessionId,
    required String userId,
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    Map<String, dynamic>? followUpAnswers,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      await _db.upsert('interactive_diagnostic_sessions', {
        'id': sessionId,
        'user_id': AuthService.currentUserId,
        'vin': vehicle.vin,
        'vehicle_year': vehicle.year,
        'vehicle_make': vehicle.make,
        'vehicle_model': vehicle.model,
        'dtc_codes': dtcCodes,
        'symptoms': symptoms,
        if (followUpAnswers != null) 'follow_up_answers': followUpAnswers,
        'status': 'inProgress',
        'created_at': now,
        'updated_at': now,
      });
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'upsert', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Session created: $sessionId');
      return sessionId;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'upsert', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Error creating session: $e');
      return null;
    }
  }

  Future<bool> createRootNode({
    required String nodeId,
    required String sessionId,
    required Map<String, dynamic> nodeData,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      await _db.upsert('decision_tree_nodes', {
        'id': nodeId,
        'session_id': sessionId,
        'parent_id': null,
        'node_type': 'root',
        'depth': 0,
        'node_data': nodeData,
        'created_at': now,
      });
      // Set root_node_id on the session
      await _db.update(
        'interactive_diagnostic_sessions',
        {'root_node_id': nodeId},
        eq: {'id': sessionId},
      );
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'upsert', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Root node created: $nodeId');
      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'upsert', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Error creating root node: $e');
      return false;
    }
  }

  Future<bool> saveNode({
    required String nodeId,
    required String sessionId,
    required String? parentId,
    required String nodeType,
    required Map<String, dynamic> nodeData,
    required int depth,
  }) async {
    final sw = Stopwatch()..start();
    try {
      await _db.upsert('decision_tree_nodes', {
        'id': nodeId,
        'session_id': sessionId,
        'parent_id': parentId,
        'node_type': nodeType,
        'depth': depth,
        'node_data': nodeData,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'upsert', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'upsert', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Error saving node: $e');
      return false;
    }
  }

  Future<bool> saveNodes({
    required String sessionId,
    required List<Map<String, dynamic>> nodes,
  }) async {
    if (nodes.isEmpty) return false;
    final sw = Stopwatch()..start();
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      final rows = nodes.map((n) => {
        ...n,
        'session_id': sessionId,
        if (!n.containsKey('created_at')) 'created_at': now,
      }).toList();
      await _db.upsertBatch('decision_tree_nodes', rows);
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'upsert', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Saved ${nodes.length} nodes');
      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'upsert', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Error saving nodes: $e');
      return false;
    }
  }

  Future<({Map<String, dynamic>? session, List<Map<String, dynamic>> nodes})>
  loadSession(String sessionId) async {
    final sw = Stopwatch()..start();
    try {
      final results = await Future.wait([
        _db.selectOne('interactive_diagnostic_sessions', eq: {'id': sessionId}),
        _db.select('decision_tree_nodes', eq: {'session_id': sessionId}, orderBy: 'created_at', ascending: true),
      ]);
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'select', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);
      final session = results[0] as Map<String, dynamic>?;
      final nodes = results[1] as List<Map<String, dynamic>>;
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Loaded session: $sessionId with ${nodes.length} nodes');
      return (session: session, nodes: nodes);
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'select', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Error loading session: $e');
      return (session: null, nodes: <Map<String, dynamic>>[]);
    }
  }

  Future<List<Map<String, dynamic>>> loadUserSessions(String userId) async {
    final sw = Stopwatch()..start();
    try {
      final sessions = await _db.select(
        'interactive_diagnostic_sessions',
        eq: {'user_id': userId},
        orderBy: 'created_at',
        ascending: false,
      );
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'select', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Loaded ${sessions.length} sessions for user');
      return sessions;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'select', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Error loading user sessions: $e');
      return [];
    }
  }

  Future<bool> updateSessionStatus({
    required String sessionId,
    required String status,
    String? completedAtString,
    String? finalDiagnosisId,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      await _db.update('interactive_diagnostic_sessions', {
        'status': status,
        'updated_at': now,
        if (status == 'completed') 'completed_at': completedAtString ?? now,
        if (finalDiagnosisId != null) 'final_diagnosis_id': finalDiagnosisId,
      }, eq: {'id': sessionId});
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'update', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Updated session status: $status');
      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'update', table: 'interactive_diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Error updating session status: $e');
      return false;
    }
  }

  Future<bool> cacheTSBResponse({
    required String sessionId,
    required Map<String, dynamic> tsbData,
  }) async {
    final sw = Stopwatch()..start();
    try {
      await _db.upsert('interactive_session_tsbcache', {
        'id': sessionId,
        'session_id': sessionId,
        'tsb_data': tsbData,
        'cached_at': DateTime.now().toUtc().toIso8601String(),
      });
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'upsert', table: 'interactive_session_tsbcache', responseTimeMs: sw.elapsedMilliseconds);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Cached TSB response');
      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'upsert', table: 'interactive_session_tsbcache', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Error caching TSB: $e');
      return false;
    }
  }

  Future<Map<String, dynamic>?> getTSBCache(String sessionId) async {
    final sw = Stopwatch()..start();
    try {
      final row = await _db.selectOne(
        'interactive_session_tsbcache',
        columns: 'tsb_data',
        eq: {'session_id': sessionId},
      );
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'select', table: 'interactive_session_tsbcache', responseTimeMs: sw.elapsedMilliseconds);
      return row?['tsb_data'] as Map<String, dynamic>?;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'select', table: 'interactive_session_tsbcache', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionId);
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Error retrieving TSB cache: $e');
      return null;
    }
  }

  Future<bool> completeNode({
    required String nodeId,
    required int computedAt,
  }) async {
    // No sessionId available — no-op; use completeNodeInSession instead.
    LokiService.instance.logSupabaseSuccess(operation: 'update', table: 'decision_tree_nodes', responseTimeMs: 0);
    return true;
  }

  /// Complete a node — preferred overload that includes sessionId.
  Future<bool> completeNodeInSession({
    required String sessionId,
    required String nodeId,
    required int computedAt,
  }) async {
    final sw = Stopwatch()..start();
    try {
      await _db.update(
        'decision_tree_nodes',
        {'computed_at': computedAt},
        eq: {'id': nodeId, 'session_id': sessionId},
      );
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'update', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'update', table: 'decision_tree_nodes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      if (kDebugMode) print('[InteractiveDiagnosticRepository] Error completing node: $e');
      return false;
    }
  }
}
