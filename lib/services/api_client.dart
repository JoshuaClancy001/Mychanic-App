import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/environment_config.dart';

/// Centralized HTTP client for all Mychanic API calls.
///
/// Handles:
///   - Bearer token injection on every request
///   - Automatic token refresh on 401 responses
///   - Persistent token storage via SharedPreferences
class ApiClient {
  static final ApiClient instance = ApiClient._();
  ApiClient._();

  static const _accessTokenKey = 'api_access_token';
  static const _refreshTokenKey = 'api_refresh_token';

  String? _accessToken;
  String? _refreshToken;
  bool _initialized = false;

  String get _baseUrl => EnvironmentConfig.apiBaseUrl;

  // ---------------------------------------------------------------------------
  // Initialization & token persistence
  // ---------------------------------------------------------------------------

  Future<void> initialize() async {
    if (_initialized) return;
    final prefs = await SharedPreferences.getInstance();
    _accessToken = prefs.getString(_accessTokenKey);
    _refreshToken = prefs.getString(_refreshTokenKey);
    _initialized = true;
  }

  Future<void> setTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accessTokenKey, accessToken);
    await prefs.setString(_refreshTokenKey, refreshToken);
  }

  Future<void> clearTokens() async {
    _accessToken = null;
    _refreshToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accessTokenKey);
    await prefs.remove(_refreshTokenKey);
  }

  bool get hasToken => _accessToken != null && _accessToken!.isNotEmpty;

  String? get accessToken => _accessToken;

  /// Returns auth headers for use with custom HTTP clients (e.g. Dio streaming).
  Map<String, String> get authHeaders => _headers(requireAuth: true);

  /// Returns the full URL for a given API path (for use with custom HTTP clients).
  String buildUrl(String path) => _uri(path).toString();

  // ---------------------------------------------------------------------------
  // HTTP helpers
  // ---------------------------------------------------------------------------

  Map<String, String> _headers({bool requireAuth = true}) {
    return {
      'Content-Type': 'application/json',
      if (requireAuth && _accessToken != null) 'Authorization': 'Bearer $_accessToken',
    };
  }

  Uri _uri(String path, [Map<String, String>? queryParams]) {
    final base = _baseUrl.endsWith('/') ? _baseUrl.substring(0, _baseUrl.length - 1) : _baseUrl;
    final uri = Uri.parse('$base$path');
    if (queryParams != null && queryParams.isNotEmpty) {
      return uri.replace(queryParameters: queryParams);
    }
    return uri;
  }

  // ---------------------------------------------------------------------------
  // Token refresh
  // ---------------------------------------------------------------------------

  Future<bool> tryRefresh() => _tryRefresh();

  Future<bool> _tryRefresh() async {
    if (_refreshToken == null) return false;
    try {
      final response = await http.post(
        _uri('/api/mobile/auth/refresh'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refreshToken': _refreshToken}),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        await setTokens(
          accessToken: data['accessToken'] as String,
          refreshToken: data['refreshToken'] as String,
        );
        return true;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[ApiClient] Token refresh failed: $e');
    }
    return false;
  }

  // ---------------------------------------------------------------------------
  // Core request methods
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? queryParams,
    bool requireAuth = true,
  }) async {
    return _request(
      method: 'GET',
      path: path,
      queryParams: queryParams,
      requireAuth: requireAuth,
    );
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool requireAuth = true,
  }) async {
    return _request(
      method: 'POST',
      path: path,
      body: body,
      requireAuth: requireAuth,
    );
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
    bool requireAuth = true,
  }) async {
    return _request(
      method: 'PATCH',
      path: path,
      body: body,
      requireAuth: requireAuth,
    );
  }

  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, dynamic>? body,
    bool requireAuth = true,
  }) async {
    return _request(
      method: 'DELETE',
      path: path,
      body: body,
      requireAuth: requireAuth,
    );
  }

  Future<Map<String, dynamic>> _request({
    required String method,
    required String path,
    Map<String, String>? queryParams,
    Map<String, dynamic>? body,
    bool requireAuth = true,
  }) async {
    if (!_initialized) await initialize();

    http.Response response = await _send(method, path, queryParams, body, requireAuth);

    // Auto-refresh on 401 and retry once
    if (response.statusCode == 401 && requireAuth) {
      final refreshed = await _tryRefresh();
      if (refreshed) {
        response = await _send(method, path, queryParams, body, requireAuth);
      }
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode >= 400) {
      throw ApiException(
        statusCode: response.statusCode,
        message: (decoded['error'] as String?) ?? 'Request failed',
      );
    }

    return decoded;
  }

  Future<http.Response> _send(
    String method,
    String path,
    Map<String, String>? queryParams,
    Map<String, dynamic>? body,
    bool requireAuth,
  ) {
    final uri = _uri(path, queryParams);
    final headers = _headers(requireAuth: requireAuth);
    final encodedBody = body != null ? jsonEncode(body) : null;

    switch (method) {
      case 'GET':
        return http.get(uri, headers: headers);
      case 'POST':
        return http.post(uri, headers: headers, body: encodedBody);
      case 'PATCH':
        return http.patch(uri, headers: headers, body: encodedBody);
      case 'DELETE':
        return http.delete(uri, headers: headers, body: encodedBody);
      default:
        throw ArgumentError('Unsupported HTTP method: $method');
    }
  }

  /// POST with raw bytes (for Prometheus remote-write payloads).
  Future<void> postRaw(
    String path, {
    required List<int> bytes,
    required String contentType,
    String contentEncoding = 'snappy',
  }) async {
    if (!_initialized) await initialize();
    final uri = _uri(path);
    await http.post(
      uri,
      headers: {
        'Content-Type': contentType,
        'Content-Encoding': contentEncoding,
        'X-Prometheus-Remote-Write-Version': '0.1.0',
      },
      body: bytes,
    );
  }

  /// POST JSON without auth (used for telemetry fire-and-forget).
  Future<void> postTelemetry(String path, Map<String, dynamic> body) async {
    if (!_initialized) await initialize();
    try {
      await http.post(
        _uri(path),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('[ApiClient] Telemetry post failed: $e');
    }
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException({required this.statusCode, required this.message});

  @override
  String toString() => 'ApiException($statusCode): $message';
}
