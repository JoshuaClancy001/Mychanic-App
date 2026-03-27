import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user.dart' as models;
import '../models/shop.dart';
import '../models/auth_state.dart' as models;
import '../models/enums.dart';
import '../utils/environment_config.dart';
import 'supabase_service.dart';
import 'loki_service.dart';

class AuthService {
  static SupabaseClient get _client => Supabase.instance.client;

  // Sign up a new shop and admin user (with OTP email verification)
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
    final sw = Stopwatch()..start();
    try {
      // Step 1: Validate that shop code is provided
      if (shopCode == null || shopCode.trim().isEmpty) {
        throw Exception(
          'Shop code is required. Please contact your account owner to get a shop code.',
        );
      }

      // Step 2: Verify shop code exists in database
      // Normalize shop code: uppercase and add dash if missing (e.g., MOB41DD4 -> MOB-41DD4)
      String normalizedCode = shopCode.trim().toUpperCase().replaceAll('-', '');
      // Add dash after first 3 characters if code is longer than 3 chars
      if (normalizedCode.length > 3) {
        normalizedCode =
            '${normalizedCode.substring(0, 3)}-${normalizedCode.substring(3)}';
      }

      Map<String, dynamic>? shopResponse;
      try {
        final shopQuery = await _client
            .from('shops')
            .select(
              'id, name, address, city, state, zip_code, country, phone_number, email, status, mobile_shop_code',
            )
            .eq('mobile_shop_code', normalizedCode)
            .maybeSingle();

        shopResponse = shopQuery as Map<String, dynamic>?;
      } catch (shopError) {
        throw Exception(
          'Unable to verify shop code. This may be a database permission issue. Error: ${shopError.toString()}',
        );
      }

      if (shopResponse == null) {
        throw Exception(
          'Invalid shop code "$normalizedCode". Please check your code or contact your account owner.',
        );
      }

      final shopId = shopResponse['id'] as String;
      final actualShopName = shopResponse['name'] as String;

      // Step 3: Create user account with Supabase Auth
      final authResponse = await _client.auth.signUp(
        email: email,
        password: password,
        emailRedirectTo: null,
      );

      if (authResponse.user == null) {
        throw Exception('Failed to create user account');
      }

      final userId = authResponse.user!.id;

      // Step 4: Create user profile and associate with the shop
      await _client.from('users').insert({
        'id': userId,
        'email': email,
        'first_name': firstName,
        'last_name': lastName,
        'shop_id': shopId,
        'role': UserRole.admin.toJson(),
        'phone_number': phoneNumber,
        'is_active': true,
      });

      // Step 5: Return authenticated status - user is signed in immediately
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'sign_up', table: 'auth', responseTimeMs: sw.elapsedMilliseconds);
      return models.AuthState(
        status: AuthStatus.authenticated,
        user: models.User.fromJson({
          'id': userId,
          'email': email,
          'first_name': firstName,
          'last_name': lastName,
          'role': UserRole.admin.toJson(),
          'shop_id': shopId,
          'phone_number': phoneNumber,
          'is_active': true,
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }),
        shop: Shop.fromJson({
          'id': shopId,
          'name': actualShopName,
          'address': shopResponse['address'] ?? '',
          'city': shopResponse['city'] ?? '',
          'state': shopResponse['state'] ?? '',
          'zip_code': shopResponse['zip_code'] ?? '',
          'country': shopResponse['country'] ?? 'United States',
          'phone_number': shopResponse['phone_number'],
          'email': shopResponse['email'],
          'status': shopResponse['status'] ?? ShopStatus.active.toJson(),
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }),
        isInitialized: true,
      );
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'sign_up', table: 'auth', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return models.AuthState(
        status: AuthStatus.error,
        errorMessage: _formatErrorMessage(e),
        isInitialized: true,
      );
    }
  }

  // Email verification methods disabled - keeping for potential future use
  // Verify email with OTP
  // static Future<models.AuthState> verifyEmailOtp({
  //   required String email,
  //   required String token,
  // }) async {
  //   try {
  //     final response = await _client.auth.verifyOTP(
  //       type: OtpType.signup,
  //       email: email,
  //       token: token,
  //     );
  //
  //     if (response.user == null) {
  //       throw Exception('Invalid verification code');
  //     }
  //
  //     // Get user and shop data
  //     final user = await _getUserProfile(response.user!.id);
  //     final shop = await _getShopProfile(user.shopId);
  //
  //     return models.AuthState(
  //       status: AuthStatus.authenticated,
  //       user: user,
  //       shop: shop,
  //       isInitialized: true,
  //     );
  //   } catch (e) {
  //     return models.AuthState(
  //       status: AuthStatus.error,
  //       errorMessage: _formatErrorMessage(e),
  //       isInitialized: true,
  //     );
  //   }
  // }
  //
  // // Resend OTP for email verification
  // static Future<bool> resendVerificationOtp(String email) async {
  //   try {
  //     await _client.auth.resend(
  //       type: OtpType.signup,
  //       email: email,
  //     );
  //     return true;
  //   } catch (e) {
  //     return false;
  //   }
  // }

  // Sign in with email and password
  static Future<models.AuthState> signIn({
    required String email,
    required String password,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final response = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (response.user == null) {
        throw Exception('Invalid credentials');
      }

      // Get user and shop data
      final user = await _getUserProfile(response.user!.id);
      final shop = await _getShopProfile(user.shopId);

      // Update last login
      await _updateLastLogin(response.user!.id);

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'sign_in', table: 'auth', responseTimeMs: sw.elapsedMilliseconds);
      return models.AuthState(
        status: AuthStatus.authenticated,
        user: user,
        shop: shop,
        isInitialized: true,
      );
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'sign_in', table: 'auth', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return models.AuthState(
        status: AuthStatus.error,
        errorMessage: _formatErrorMessage(e),
        isInitialized: true,
      );
    }
  }

  // Sign out
  static Future<void> signOut() async {
    final sw = Stopwatch()..start();
    try {
      await _client.auth.signOut();
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'sign_out', table: 'auth', responseTimeMs: sw.elapsedMilliseconds);
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'sign_out', table: 'auth', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      // Continue anyway - clear local state
    }
  }

  // Get current user session
  static Future<models.AuthState> getCurrentSession() async {
    final sw = Stopwatch()..start();
    try {
      final session = _client.auth.currentSession;

      if (session?.user == null) {
        return const models.AuthState(
          status: AuthStatus.unauthenticated,
          isInitialized: true,
        );
      }

      try {
        // Get user and shop data
        final user = await _getUserProfile(session!.user.id);
        final shop = await _getShopProfile(user.shopId);

        sw.stop();
        LokiService.instance.logSupabaseSuccess(operation: 'get_session', table: 'auth', responseTimeMs: sw.elapsedMilliseconds);
        return models.AuthState(
          status: AuthStatus.authenticated,
          user: user,
          shop: shop,
          isInitialized: true,
        );
      } catch (profileError) {
        // If user profile doesn't exist, treat as unauthenticated
        // This can happen if the user was deleted or database was reset
        return const models.AuthState(
          status: AuthStatus.unauthenticated,
          isInitialized: true,
        );
      }
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'get_session', table: 'auth', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return models.AuthState(
        status: AuthStatus.error,
        errorMessage: _formatErrorMessage(e),
        isInitialized: true,
      );
    }
  }

  // Reset password - sends OTP email
  static Future<bool> resetPassword(String email) async {
    final sw = Stopwatch()..start();
    try {
      // Check if Supabase is available
      if (!SupabaseService.isAvailable) {
        return false;
      }

      // Send password reset OTP email
      await _client.auth.resetPasswordForEmail(email);

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'reset_password', table: 'auth', responseTimeMs: sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'reset_password', table: 'auth', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return false;
    }
  }

  // Verify OTP and update password
  static Future<bool> verifyOtpAndUpdatePassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    final sw = Stopwatch()..start();
    try {
      // Check if Supabase is available
      if (!SupabaseService.isAvailable) {
        return false;
      }

      // Verify the OTP token
      final response = await _client.auth.verifyOTP(
        email: email,
        token: token,
        type: OtpType.recovery,
      );

      if (response.user == null) {
        return false;
      }

      // Update the password
      await _client.auth.updateUser(UserAttributes(password: newPassword));

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'verify_otp', table: 'auth', responseTimeMs: sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'verify_otp', table: 'auth', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return false;
    }
  }

  // Update password
  static Future<bool> updatePassword(String newPassword) async {
    final sw = Stopwatch()..start();
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'update_password', table: 'auth', responseTimeMs: sw.elapsedMilliseconds);
      return true;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'update_password', table: 'auth', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return false;
    }
  }

  // Update user profile
  static Future<models.User?> updateUserProfile({
    String? firstName,
    String? lastName,
    String? phoneNumber,
    String? department,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final currentUser = _client.auth.currentUser;
      if (currentUser == null) return null;

      final updates = <String, dynamic>{};
      if (firstName != null) updates['first_name'] = firstName;
      if (lastName != null) updates['last_name'] = lastName;
      if (phoneNumber != null) updates['phone_number'] = phoneNumber;
      if (department != null) updates['department'] = department;

      await _client.from('users').update(updates).eq('id', currentUser.id);

      final user = await _getUserProfile(currentUser.id);
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'update', table: 'users', responseTimeMs: sw.elapsedMilliseconds);
      return user;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'update', table: 'users', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return null;
    }
  }

  // Add user to shop (admin/manager only)
  static Future<models.User?> addUserToShop({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String shopId,
    required UserRole role,
    String? phoneNumber,
    String? department,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final authResponse = await _client.auth.signUp(
        email: email,
        password: password,
      );

      if (authResponse.user == null) {
        throw Exception('Failed to create user account');
      }

      await _client.from('users').insert({
        'id': authResponse.user!.id,
        'email': email,
        'first_name': firstName,
        'last_name': lastName,
        'shop_id': shopId,
        'role': role.toJson(),
        'phone_number': phoneNumber,
        'department': department,
        'is_active': true,
      });

      final user = await _getUserProfile(authResponse.user!.id);
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'add_user', table: 'users', responseTimeMs: sw.elapsedMilliseconds);
      return user;
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'add_user', table: 'users', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return null;
    }
  }

  // Get users in shop
  static Future<List<models.User>> getShopUsers(String shopId) async {
    final sw = Stopwatch()..start();
    try {
      final response = await _client
          .from('users')
          .select('*')
          .eq('shop_id', shopId)
          .eq('is_active', true)
          .order('created_at');

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'select', table: 'users', responseTimeMs: sw.elapsedMilliseconds);
      return (response as List)
          .map((userData) => models.User.fromJson(userData))
          .toList();
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'select', table: 'users', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      return [];
    }
  }

  // Check if user is authenticated
  static bool get isAuthenticated {
    return _client.auth.currentSession != null;
  }

  // Get current user ID
  static String? get currentUserId {
    return _client.auth.currentUser?.id;
  }

  // Handle password reset completion
  static Future<models.AuthState> handlePasswordReset() async {
    try {
      final session = _client.auth.currentSession;

      if (session?.user == null) {
        return const models.AuthState(
          status: AuthStatus.unauthenticated,
          isInitialized: true,
        );
      }

      // Get user and shop data
      final user = await _getUserProfile(session!.user.id);
      final shop = await _getShopProfile(user.shopId);

      return models.AuthState(
        status: AuthStatus.authenticated,
        user: user,
        shop: shop,
        isInitialized: true,
      );
    } catch (e) {
      return models.AuthState(
        status: AuthStatus.error,
        errorMessage:
            'Failed to complete password reset. Please try signing in.',
        isInitialized: true,
      );
    }
  }

  // Helper methods
  static Future<models.User> _getUserProfile(String userId) async {
    final sw = Stopwatch()..start();
    try {
      final response = await _client
          .from('users')
          .select('*')
          .eq('id', userId)
          .single();

      if (response == null) {
        throw Exception('User profile not found');
      }

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'select', table: 'users', responseTimeMs: sw.elapsedMilliseconds);
      return models.User.fromJson(response);
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'select', table: 'users', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      rethrow;
    }
  }

  static Future<Shop> _getShopProfile(String shopId) async {
    final sw = Stopwatch()..start();
    try {
      final response = await _client
          .from('shops')
          .select('*')
          .eq('id', shopId)
          .single();

      if (response == null) {
        throw Exception('Shop profile not found');
      }

      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'select', table: 'shops', responseTimeMs: sw.elapsedMilliseconds);
      return Shop.fromJson(response);
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'select', table: 'shops', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      rethrow;
    }
  }

  static Future<void> _updateLastLogin(String userId) async {
    final sw = Stopwatch()..start();
    try {
      await _client
          .from('users')
          .update({'last_login_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', userId);
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'update', table: 'users', responseTimeMs: sw.elapsedMilliseconds);
    } catch (e) {
      sw.stop();
      LokiService.instance.logSupabaseError(operation: 'update', table: 'users', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString());
      // Non-critical, continue
    }
  }

  static String _formatErrorMessage(dynamic error) {
    if (error is AuthException) {
      switch (error.message.toLowerCase()) {
        case 'invalid login credentials':
          return 'Invalid email or password';
        case 'email not confirmed':
          return 'Please confirm your email address';
        case 'user already registered':
          return 'An account with this email already exists';
        default:
          return error.message;
      }
    }
    return error.toString();
  }

  // Listen to auth state changes
  static Stream<models.AuthState> get authStateChanges {
    return _client.auth.onAuthStateChange.asyncMap((data) async {
      final session = data.session;
      if (session?.user == null) {
        return const models.AuthState(
          status: AuthStatus.unauthenticated,
          isInitialized: true,
        );
      }

      try {
        final user = await _getUserProfile(session!.user.id);
        final shop = await _getShopProfile(user.shopId);

        return models.AuthState(
          status: AuthStatus.authenticated,
          user: user,
          shop: shop,
          isInitialized: true,
        );
      } catch (e) {
        // If user profile doesn't exist, treat as unauthenticated
        // This can happen if the user was deleted or database was reset
        if (e.toString().contains('not found') ||
            e.toString().contains('PGRST116')) {
          return const models.AuthState(
            status: AuthStatus.unauthenticated,
            isInitialized: true,
          );
        }

        return models.AuthState(
          status: AuthStatus.error,
          errorMessage: _formatErrorMessage(e),
          isInitialized: true,
        );
      }
    });
  }
}
