import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user.dart' as models;
import '../models/shop.dart';
import '../models/auth_state.dart' as models;
import '../models/enums.dart';
import '../utils/environment_config.dart';
import 'supabase_service.dart';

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
    try {
      // Step 1: Validate that shop code is provided
      if (shopCode == null || shopCode.trim().isEmpty) {
        throw Exception('Shop code is required. Please contact your account owner to get a shop code.');
      }

      // Step 2: Verify shop code exists in database
      // Normalize shop code: uppercase and add dash if missing (e.g., MOB41DD4 -> MOB-41DD4)
      String normalizedCode = shopCode.trim().toUpperCase().replaceAll('-', '');
      // Add dash after first 3 characters if code is longer than 3 chars
      if (normalizedCode.length > 3) {
        normalizedCode = '${normalizedCode.substring(0, 3)}-${normalizedCode.substring(3)}';
      }
      
      Map<String, dynamic>? shopResponse;
      try {
        final shopQuery = await _client
            .from('shops')
            .select('id, name, address, city, state, zip_code, country, phone_number, email, status, mobile_shop_code')
            .eq('mobile_shop_code', normalizedCode)
            .maybeSingle();
        
        shopResponse = shopQuery as Map<String, dynamic>?;
      } catch (shopError) {
        // Log the actual error for debugging
        print('Shop lookup error: $shopError');
        throw Exception('Unable to verify shop code. This may be a database permission issue. Error: ${shopError.toString()}');
      }

      if (shopResponse == null) {
        throw Exception('Invalid shop code "$normalizedCode". Please check your code or contact your account owner.');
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
        'phone_number': phoneNumber,
        'is_active': true,
      });

      // Step 5: Add user to shop with admin role in user_shop_access
      await _client.from('user_shop_access').insert({
        'user_id': userId,
        'shop_id': shopId,
        'role': UserRole.admin.toJson(),
      });

      // Step 6: Return authenticated status - user is signed in immediately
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
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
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
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        }),
        isInitialized: true,
      );
    } catch (e) {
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

      return models.AuthState(
        status: AuthStatus.authenticated,
        user: user,
        shop: shop,
        isInitialized: true,
      );
    } catch (e) {
      return models.AuthState(
        status: AuthStatus.error,
        errorMessage: _formatErrorMessage(e),
        isInitialized: true,
      );
    }
  }

  // Sign out
  static Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (e) {
      // Continue anyway - clear local state
    }
  }

  // Get current user session
  static Future<models.AuthState> getCurrentSession() async {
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
      return models.AuthState(
        status: AuthStatus.error,
        errorMessage: _formatErrorMessage(e),
        isInitialized: true,
      );
    }
  }

  // Reset password - sends OTP email
  static Future<bool> resetPassword(String email) async {
    try {
      // Check if Supabase is available
      if (!SupabaseService.isAvailable) {
        return false;
      }
      
      // Send password reset OTP email
      await _client.auth.resetPasswordForEmail(email);
      
      return true;
    } catch (e) {
      return false;
    }
  }

  // Verify OTP and update password
  static Future<bool> verifyOtpAndUpdatePassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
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
      await _client.auth.updateUser(
        UserAttributes(password: newPassword),
      );

      return true;
    } catch (e) {
      return false;
    }
  }

  // Update password
  static Future<bool> updatePassword(String newPassword) async {
    try {
      await _client.auth.updateUser(
        UserAttributes(password: newPassword),
      );
      return true;
    } catch (e) {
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
    try {
      final currentUser = _client.auth.currentUser;
      if (currentUser == null) return null;

      final updates = <String, dynamic>{};
      if (firstName != null) updates['first_name'] = firstName;
      if (lastName != null) updates['last_name'] = lastName;
      if (phoneNumber != null) updates['phone_number'] = phoneNumber;
      if (department != null) updates['department'] = department;

      await _client
          .from('users')
          .update(updates)
          .eq('id', currentUser.id);

      return await _getUserProfile(currentUser.id);
    } catch (e) {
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
    try {
      final authResponse = await _client.auth.signUp(
        email: email,
        password: password,
      );

      if (authResponse.user == null) {
        throw Exception('Failed to create user account');
      }

      final userId = authResponse.user!.id;

      // Create user profile
      await _client.from('users').insert({
        'id': userId,
        'email': email,
        'first_name': firstName,
        'last_name': lastName,
        'shop_id': shopId,
        'phone_number': phoneNumber,
        'department': department,
        'is_active': true,
      });

      // Add user to shop with their role in user_shop_access
      await _client.from('user_shop_access').insert({
        'user_id': userId,
        'shop_id': shopId,
        'role': role.toJson(),
      });

      return await _getUserProfile(userId);
    } catch (e) {
      return null;
    }
  }

  // Get users in shop
  static Future<List<models.User>> getShopUsers(String shopId) async {
    try {
      final response = await _client
          .from('user_shop_access')
          .select('users(*), role')
          .eq('shop_id', shopId)
          .order('created_at');

      return (response as List).map((accessData) {
        final userData = accessData['users'] as Map<String, dynamic>;
        final shopAccessRole = accessData['role'] as String;
        
        // Override role with shop-specific role from user_shop_access
        userData['role'] = shopAccessRole;
        
        return models.User.fromJson(userData);
      }).toList();
    } catch (e) {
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
        errorMessage: 'Failed to complete password reset. Please try signing in.',
        isInitialized: true,
      );
    }
  }

  // Helper methods
  static Future<models.User> _getUserProfile(String userId) async {
    final response = await _client
        .from('users')
        .select('*')
        .eq('id', userId)
        .single();

    if (response == null) {
      throw Exception('User profile not found');
    }

    // Get the user's shop and role from user_shop_access
    final accessResponse = await _client
        .from('user_shop_access')
        .select('*')
        .eq('user_id', userId)
        .single();

    if (accessResponse == null) {
      throw Exception('User does not have access to any shop');
    }

    final shopId = accessResponse['shop_id'] as String?;
    final shopAccessRole = accessResponse['role'] as String?;
    
    if (shopId == null || shopId.isEmpty) {
      throw Exception('User shop_id is missing in user_shop_access');
    }
    
    if (shopAccessRole == null || shopAccessRole.isEmpty) {
      throw Exception('User does not have a valid role in user_shop_access');
    }

    // Build user object with role and shop_id from user_shop_access
    final userData = Map<String, dynamic>.from(response);
    userData['role'] = shopAccessRole;
    userData['shop_id'] = shopId;

    return models.User.fromJson(userData);
  }

  static Future<Shop> _getShopProfile(String shopId) async {
    final response = await _client
        .from('shops')
        .select('*')
        .eq('id', shopId)
        .single();

    if (response == null) {
      throw Exception('Shop profile not found');
    }

    return Shop.fromJson(response);
  }

  static Future<void> _updateLastLogin(String userId) async {
    try {
      await _client
          .from('users')
          .update({'last_login_at': DateTime.now().toIso8601String()})
          .eq('id', userId);
    } catch (e) {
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
        if (e.toString().contains('not found') || e.toString().contains('PGRST116')) {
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

