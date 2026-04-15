import '../models/invite_code.dart';
import 'api_client.dart';
import 'loki_service.dart';

class InviteCodeService {
  /// Validate an invite code
  static Future<InviteCodeValidation> validateCode(String code) async {
    final sw = Stopwatch()..start();
    try {
      final data = await ApiClient.instance.post(
        '/api/mobile/invite-codes/validate',
        body: {'code': code},
        requireAuth: false,
      );
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'rpc', table: 'invite_codes', responseTimeMs: sw.elapsedMilliseconds);
      return InviteCodeValidation.fromJson(data);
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
      final data = await ApiClient.instance.post(
        '/api/mobile/invite-codes/use',
        body: {
          'code': code,
          'shopId': shopId,
          'shopName': shopName,
          'userEmail': userEmail,
        },
      );
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'rpc', table: 'invite_codes', responseTimeMs: sw.elapsedMilliseconds);
      return data['success'] as bool? ?? false;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'rpc', table: 'invite_codes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return false;
    }
  }

  /// Get invite code details
  static Future<InviteCode?> getCodeDetails(String code) async {
    final sw = Stopwatch()..start();
    try {
      final data = await ApiClient.instance.get(
        '/api/mobile/invite-codes/$code',
        requireAuth: false,
      );
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'select', table: 'invite_codes', responseTimeMs: sw.elapsedMilliseconds);
      return InviteCode.fromJson(data);
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'select', table: 'invite_codes', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return null;
    }
  }

  /// Check if a code exists (quick check without full validation)
  static Future<bool> codeExists(String code) async {
    final result = await getCodeDetails(code);
    return result != null;
  }
}
