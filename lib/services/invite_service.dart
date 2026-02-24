import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/enums.dart';
import '../utils/environment_config.dart';

class InviteService {
  static String get _baseUrl => EnvironmentConfig.apiBaseUrl;
  static SupabaseClient get _client => Supabase.instance.client;

  /// Send an invite email to a new user.
  /// Admin can invite managers or technicians.
  /// Manager can only invite technicians.
  ///
  /// Returns null on success, or an error message string on failure.
  static Future<String?> sendInvite({
    required String email,
    required UserRole role,
    required String shopId,
  }) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        return 'You must be logged in to send invites.';
      }

      final response = await http
          .post(
            Uri.parse('$_baseUrl/api/invites/create'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${session.accessToken}',
              'ngrok-skip-browser-warning': 'true',
            },
            body: jsonEncode({
              'email': email,
              'role': role.toJson(),
              'shop_id': shopId,
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200 || response.statusCode == 201) {
        return null; // success
      }

      final body = _tryParseJson(response.body);
      final errorMsg = body?['error'] as String? ?? body?['message'] as String?;

      switch (response.statusCode) {
        case 400:
          return errorMsg ?? 'Invalid request. Please check the email address.';
        case 401:
          return 'You are not authorized to send invites.';
        case 403:
          return 'You do not have permission to invite users with this role.';
        case 409:
          return errorMsg ?? 'An account with this email already exists.';
        case 429:
          return 'Too many invite requests. Please wait before trying again.';
        default:
          return errorMsg ?? 'Failed to send invite (${response.statusCode}).';
      }
    } on http.ClientException catch (e) {
      return 'Network error: ${e.message}';
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        return 'Request timed out. Please check your connection and try again.';
      }
      return 'An unexpected error occurred. Please try again.';
    }
  }

  /// Complete account setup from an invite token.
  /// On success returns the email tied to the invite so the caller can sign in.
  static Future<InviteSetupResult> completeSetup({
    required String firstName,
    required String lastName,
    required String password,
    required String token,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/api/auth/complete-setup'),
            headers: {
              'Content-Type': 'application/json',
              'ngrok-skip-browser-warning': 'true',
            },
            body: jsonEncode({
              'firstName': firstName,
              'lastName': lastName,
              'password': password,
              'token': token,
            }),
          )
          .timeout(const Duration(seconds: 30));

      final body = _tryParseJson(response.body);

      if (response.statusCode == 200) {
        final email = body?['user']?['email'] as String?;
        if (email == null) {
          return InviteSetupResult.failure(
            'Setup succeeded but no email returned. Please sign in manually.',
          );
        }
        return InviteSetupResult.success(email);
      }

      final errorMsg = body?['error'] as String? ?? body?['message'] as String?;

      switch (response.statusCode) {
        case 400:
          return InviteSetupResult.failure(
            errorMsg ?? 'Missing required fields.',
          );
        case 404:
          return InviteSetupResult.failure(
            'Invite not found. The link may be invalid.',
          );
        case 409:
          return InviteSetupResult.failure(
            'An account with this email already exists.',
          );
        case 410:
          final msg = errorMsg ?? '';
          if (msg.toLowerCase().contains('used')) {
            return InviteSetupResult.failure(
              'This invite has already been used.',
            );
          }
          return InviteSetupResult.failure(
            'This invite has expired. Please ask for a new invite.',
          );
        default:
          return InviteSetupResult.failure(
            errorMsg ??
                'Setup failed (${response.statusCode}). Please try again.',
          );
      }
    } on http.ClientException catch (e) {
      return InviteSetupResult.failure('Network error: ${e.message}');
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        return InviteSetupResult.failure(
          'Request timed out. Please check your connection and try again.',
        );
      }
      return InviteSetupResult.failure(
        'An unexpected error occurred. Please try again.',
      );
    }
  }

  static Map<String, dynamic>? _tryParseJson(String body) {
    try {
      return jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }
}

class InviteSetupResult {
  final bool success;
  final String? email;
  final String? errorMessage;

  const InviteSetupResult._({
    required this.success,
    this.email,
    this.errorMessage,
  });

  factory InviteSetupResult.success(String email) =>
      InviteSetupResult._(success: true, email: email);

  factory InviteSetupResult.failure(String message) =>
      InviteSetupResult._(success: false, errorMessage: message);
}
