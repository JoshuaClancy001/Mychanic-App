import 'dart:async';
import '../models/user.dart' as models;
import '../models/shop.dart';
import '../models/auth_state.dart' as models;
import '../models/enums.dart';
import 'api_client.dart';

class AuthService {
  static final _authStateController = StreamController<models.AuthState>.broadcast();

  // Stream of auth state changes (replaces Supabase onAuthStateChange)
  static Stream<models.AuthState> get authStateChanges => _authStateController.stream;

  // In-memory cache of current auth state
  static models.AuthState _currentState = const models.AuthState(
    status: AuthStatus.unauthenticated,
    isInitialized: false,
  );

  static models.AuthState get currentState => _currentState;

  static bool get isAuthenticated => _currentState.status == AuthStatus.authenticated;

  static String? get currentUserId => _currentState.user?.id;

  static String? get currentShopId => _currentState.shop?.id;

  static void _emit(models.AuthState state) {
    _currentState = state;
    _authStateController.add(state);
  }

  // ---------------------------------------------------------------------------
  // Sign in
  // ---------------------------------------------------------------------------

  static Future<models.AuthState> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final data = await ApiClient.instance.post(
        '/api/mobile/auth/login',
        body: {'email': email, 'password': password},
        requireAuth: false,
      );

      await ApiClient.instance.setTokens(
        accessToken: data['accessToken'] as String,
        refreshToken: data['refreshToken'] as String,
      );

      // Fetch profile
      final profileData = await ApiClient.instance.get('/api/mobile/auth/me');
      final state = _parseProfileResponse(profileData);
      _emit(state);
      return state;
    } on ApiException catch (e) {
      final state = models.AuthState(
        status: AuthStatus.error,
        errorMessage: e.statusCode == 401 ? 'Invalid email or password' : e.message,
        isInitialized: true,
      );
      _emit(state);
      return state;
    } catch (e) {
      final state = models.AuthState(
        status: AuthStatus.error,
        errorMessage: e.toString(),
        isInitialized: true,
      );
      _emit(state);
      return state;
    }
  }

  // ---------------------------------------------------------------------------
  // Sign out
  // ---------------------------------------------------------------------------

  static Future<void> signOut() async {
    try {
      await ApiClient.instance.post('/api/mobile/auth/logout');
    } catch (_) {
      // Best-effort: clear local state regardless
    }
    await ApiClient.instance.clearTokens();
    const state = models.AuthState(
      status: AuthStatus.unauthenticated,
      isInitialized: true,
    );
    _emit(state);
  }

  // ---------------------------------------------------------------------------
  // Restore session on app start
  // ---------------------------------------------------------------------------

  static Future<models.AuthState> getCurrentSession() async {
    await ApiClient.instance.initialize();

    if (!ApiClient.instance.hasToken) {
      const state = models.AuthState(
        status: AuthStatus.unauthenticated,
        isInitialized: true,
      );
      _emit(state);
      return state;
    }

    try {
      final profileData = await ApiClient.instance.get('/api/mobile/auth/me');
      final state = _parseProfileResponse(profileData);
      _emit(state);
      return state;
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await ApiClient.instance.clearTokens();
        const state = models.AuthState(
          status: AuthStatus.unauthenticated,
          isInitialized: true,
        );
        _emit(state);
        return state;
      }
      final state = models.AuthState(
        status: AuthStatus.error,
        errorMessage: e.message,
        isInitialized: true,
      );
      _emit(state);
      return state;
    } catch (e) {
      const state = models.AuthState(
        status: AuthStatus.unauthenticated,
        isInitialized: true,
      );
      _emit(state);
      return state;
    }
  }

  // ---------------------------------------------------------------------------
  // Not implemented on mobile — handled via website
  // ---------------------------------------------------------------------------

  static Future<bool> resetPassword(String email) async => false;

  static Future<bool> verifyOtpAndUpdatePassword({
    required String email,
    required String token,
    required String newPassword,
  }) async => false;

  static Future<bool> updatePassword(String newPassword) async => false;

  static Future<models.User?> updateUserProfile({
    String? firstName,
    String? lastName,
    String? phoneNumber,
    String? department,
  }) async => null;

  // ---------------------------------------------------------------------------
  // Shop user management — not yet implemented on mobile
  // ---------------------------------------------------------------------------

  static Future<List<models.User>> getShopUsers(String shopId) async => [];

  static Future<models.User?> addUserToShop({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String shopId,
    required UserRole role,
    String? phoneNumber,
    String? department,
  }) async => null;

  static Future<models.AuthState> signUpShop({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String shopName,
    required String address,
    required String city,
    required String state,
    required String zipCode,
    required String country,
    String? phoneNumber,
    String? shopEmail,
    String? inviteCode,
    String? shopCode,
  }) async {
    return const models.AuthState(
      status: AuthStatus.error,
      errorMessage: 'Sign up is not available on mobile.',
      isInitialized: true,
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  static models.AuthState _parseProfileResponse(Map<String, dynamic> data) {
    final userData = data['user'] as Map<String, dynamic>;
    final shopData = data['shop'] as Map<String, dynamic>;

    final user = models.User.fromJson({
      'id': userData['id'],
      'email': userData['email'],
      'first_name': userData['firstName'],
      'last_name': userData['lastName'],
      'shop_id': userData['shopId'],
      'role': userData['role'],
      'phone_number': userData['phoneNumber'],
      'is_active': userData['isActive'],
      'created_at': userData['createdAt'],
      'updated_at': userData['updatedAt'],
    });

    final shop = Shop.fromJson({
      'id': shopData['id'],
      'name': shopData['name'],
      'address': shopData['address'],
      'city': shopData['city'],
      'state': shopData['state'],
      'zip_code': shopData['zipCode'],
      'country': shopData['country'],
      'phone_number': shopData['phoneNumber'],
      'email': shopData['email'],
      'status': shopData['status'],
      'created_at': shopData['createdAt'] ?? DateTime.now().toUtc().toIso8601String(),
      'updated_at': shopData['updatedAt'] ?? DateTime.now().toUtc().toIso8601String(),
      'subscription_active': shopData['subscriptionActive'] ?? true,
    });

    return models.AuthState(
      status: AuthStatus.authenticated,
      user: user,
      shop: shop,
      isInitialized: true,
    );
  }

}
