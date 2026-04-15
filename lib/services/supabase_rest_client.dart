import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../utils/environment_config.dart';
import 'api_client.dart';

/// Lightweight PostgREST client for direct Supabase REST API calls.
///
/// Uses the public anon key + user JWT (stored in ApiClient) for all requests.
/// Row-level security on the database enforces per-user access — no service
/// role key is needed or used here.
///
/// This is the swappable interface layer: SupabaseService and
/// InteractiveDiagnosticRepository talk only to this class, so the
/// underlying transport can be changed without touching business logic.
class SupabaseRestClient {
  static final SupabaseRestClient instance = SupabaseRestClient._();
  SupabaseRestClient._();

  String get _base => '${EnvironmentConfig.supabaseUrl}/rest/v1';
  String get _anonKey => EnvironmentConfig.supabaseAnonKey;

  Map<String, String> get _headers {
    final jwt = ApiClient.instance.accessToken;
    return {
      'apikey': _anonKey,
      'Authorization': 'Bearer ${jwt ?? _anonKey}',
      'Content-Type': 'application/json',
    };
  }

  Uri _buildUri(String table, {
    Map<String, dynamic> eq = const {},
    String? select,
    String? orderBy,
    bool ascending = true,
    int? limit,
  }) {
    final params = <String, String>{};
    if (select != null) params['select'] = select;
    eq.forEach((k, v) => params[k] = v == null ? 'is.null' : 'eq.$v');
    if (orderBy != null) params['order'] = ascending ? '$orderBy.asc' : '$orderBy.desc';
    if (limit != null) params['limit'] = limit.toString();
    return Uri.parse('$_base/$table').replace(queryParameters: params.isEmpty ? null : params);
  }

  // ---------------------------------------------------------------------------
  // SELECT
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> select(
    String table, {
    String columns = '*',
    Map<String, dynamic> eq = const {},
    String? orderBy,
    bool ascending = true,
    int? limit,
  }) async {
    final uri = _buildUri(table, eq: eq, select: columns, orderBy: orderBy, ascending: ascending, limit: limit);
    final response = await _execute(() => http.get(uri, headers: _headers));
    _check(response, table);
    return (jsonDecode(response.body) as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>?> selectOne(
    String table, {
    String columns = '*',
    required Map<String, dynamic> eq,
  }) async {
    final rows = await select(table, columns: columns, eq: eq, limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  // ---------------------------------------------------------------------------
  // INSERT / UPSERT
  // ---------------------------------------------------------------------------

  Future<void> upsert(String table, Map<String, dynamic> data, {String? onConflict}) async {
    final uri = Uri.parse('$_base/$table${onConflict != null ? '?on_conflict=$onConflict' : ''}');
    final response = await _execute(() => http.post(
      uri,
      headers: {..._headers, 'Prefer': 'resolution=merge-duplicates'},
      body: jsonEncode(data),
    ));
    _check(response, table);
  }

  Future<void> upsertBatch(String table, List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    final uri = Uri.parse('$_base/$table');
    final response = await _execute(() => http.post(
      uri,
      headers: {..._headers, 'Prefer': 'resolution=merge-duplicates'},
      body: jsonEncode(rows),
    ));
    _check(response, table);
  }

  // ---------------------------------------------------------------------------
  // UPDATE
  // ---------------------------------------------------------------------------

  Future<void> update(
    String table,
    Map<String, dynamic> data, {
    required Map<String, dynamic> eq,
  }) async {
    final uri = _buildUri(table, eq: eq);
    final response = await _execute(() => http.patch(uri, headers: _headers, body: jsonEncode(data)));
    _check(response, table);
  }

  // ---------------------------------------------------------------------------
  // DELETE
  // ---------------------------------------------------------------------------

  Future<void> delete(String table, {required Map<String, dynamic> eq}) async {
    final uri = _buildUri(table, eq: eq);
    final response = await _execute(() => http.delete(uri, headers: _headers));
    _check(response, table);
  }

  // ---------------------------------------------------------------------------
  // RPC
  // ---------------------------------------------------------------------------

  Future<dynamic> rpc(String function, Map<String, dynamic> params) async {
    final uri = Uri.parse('$_base/rpc/$function');
    final response = await _execute(() => http.post(uri, headers: _headers, body: jsonEncode(params)));
    _check(response, function);
    return jsonDecode(response.body);
  }

  // ---------------------------------------------------------------------------
  // Error handling
  // ---------------------------------------------------------------------------

  /// Executes [request] and retries once after refreshing the JWT on a 401.
  Future<http.Response> _execute(Future<http.Response> Function() request) async {
    final response = await request();
    if (response.statusCode == 401) {
      final refreshed = await ApiClient.instance.tryRefresh();
      if (refreshed) return request();
    }
    return response;
  }

  void _check(http.Response response, String context) {
    if (response.statusCode >= 400) {
      Map<String, dynamic>? body;
      try { body = jsonDecode(response.body) as Map<String, dynamic>; } catch (_) {}
      final message = (body?['message'] ?? body?['error'] ?? 'Supabase error') as String;
      if (kDebugMode) debugPrint('[SupabaseRestClient] $context ${response.statusCode}: $message');
      throw ApiException(statusCode: response.statusCode, message: message);
    }
  }
}
