import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/invite_code.dart';
import 'loki_service.dart';

class InviteCodeService {
  static SupabaseClient get _client => Supabase.instance.client;

  /// Validate an invite code
  static Future<InviteCodeValidation> validateCode(String code) async {
    final sw = Stopwatch()..start();
    try {
      final response = await _client
          .rpc('validate_invite_code', params: {'code_to_check': code})
          .single();

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'rpc', table: 'invite_codes', responseTimeMs: sw.elapsedMilliseconds);
      return InviteCodeValidation.fromJson(response);
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'rpc', table: 'invite_codes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return const InviteCodeValidation(
        isValid: false,
        errorMessage: 'Unable to validate invite code. Please try again.',
      );
    }
  }

  /// Mark an invite code as used
  static Future<bool> markCodeAsUsed({
    required String code,
    required String shopId,
    required String userId,
    required String shopName,
    required String userEmail,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final response = await _client.rpc('mark_invite_code_used', params: {
        'code_text': code,
        'shop_id_param': shopId,
        'user_id_param': userId,
        'shop_name_param': shopName,
        'user_email_param': userEmail,
      });

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'rpc', table: 'invite_codes', responseTimeMs: sw.elapsedMilliseconds);
      return response as bool? ?? false;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'rpc', table: 'invite_codes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return false;
    }
  }

  /// Get invite code details (if you need them)
  static Future<InviteCode?> getCodeDetails(String code) async {
    final sw = Stopwatch()..start();
    try {
      final response = await _client
          .from('invite_codes')
          .select()
          .eq('code', code)
          .single();

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'select', table: 'invite_codes', responseTimeMs: sw.elapsedMilliseconds);
      return InviteCode.fromJson(response);
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'select', table: 'invite_codes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return null;
    }
  }

  /// Check if a code exists (quick check without full validation)
  static Future<bool> codeExists(String code) async {
    final sw = Stopwatch()..start();
    try {
      final response = await _client
          .from('invite_codes')
          .select('code')
          .eq('code', code)
          .maybeSingle();

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'select', table: 'invite_codes', responseTimeMs: sw.elapsedMilliseconds);
      return response != null;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'select', table: 'invite_codes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return false;
    }
  }
}

