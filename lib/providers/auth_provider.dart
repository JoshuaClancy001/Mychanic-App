import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/auth_state.dart';
import '../models/user.dart';
import '../models/shop.dart';
import '../models/enums.dart';
import '../services/auth_service.dart';
import '../services/shop_service.dart';
import 'session_history_provider.dart';

// Main auth state provider
final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref);
});

// Current user provider
final currentUserProvider = Provider<User?>((ref) {
  final authState = ref.watch(authProvider);
  return authState.user;
});

// Current shop provider
final currentShopProvider = Provider<Shop?>((ref) {
  final authState = ref.watch(authProvider);
  return authState.shop;
});

// Is authenticated provider
final isAuthenticatedProvider = Provider<bool>((ref) {
  final authState = ref.watch(authProvider);
  return authState.isAuthenticated;
});

// Shop users provider
final shopUsersProvider = FutureProvider<List<User>>((ref) async {
  final shop = ref.watch(currentShopProvider);
  if (shop == null) return [];

  return await AuthService.getShopUsers(shop.id);
});

// User role checks
final isAdminProvider = Provider<bool>((ref) {
  final user = ref.watch(currentUserProvider);
  return user?.isAdmin ?? false;
});

final isManagerProvider = Provider<bool>((ref) {
  final user = ref.watch(currentUserProvider);
  return user?.isManager ?? false;
});

final isTechnicianProvider = Provider<bool>((ref) {
  final user = ref.watch(currentUserProvider);
  return user?.isTechnician ?? false;
});

/// All shops in the system — only meaningful for admin users.
/// Automatically refreshed when the auth state changes (e.g. after creating a shop).
final allShopsProvider = FutureProvider<List<Shop>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null || !user.isAdmin) return [];
  return ShopService.getAllShops();
});

class AuthNotifier extends StateNotifier<AuthState> {
  final Ref _ref;
  // String? _pendingVerificationEmail; // Disabled - email verification not required

  AuthNotifier(this._ref) : super(const AuthState()) {
    _initializeAuth();
  }

  Future<void> _initializeAuth() async {
    state = state.copyWith(status: AuthStatus.loading);

    try {
      final authState = await AuthService.getCurrentSession();
      state = authState;

      // Industry standard: Refresh session data from Supabase after app initialization
      // This ensures the user sees their latest data when app starts
      if (authState.isAuthenticated) {
        _ref.read(sessionHistoryProvider.notifier).refreshSessions().catchError(
          (e) {
            // Silently handle error - user will see local data
          },
        );
      }
    } catch (e) {
      state = AuthState(
        status: AuthStatus.error,
        errorMessage: e.toString(),
        isInitialized: true,
      );
    }
  }

  Future<bool> signUpShop({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String shopName,
    required String address,
    required String city,
    required String stateOrProvince,
    required String zipCode,
    required String country,
    String? phoneNumber,
    String? shopEmail,
    String? inviteCode,
    String? shopCode,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);

    final authState = await AuthService.signUpShop(
      email: email,
      password: password,
      firstName: firstName,
      lastName: lastName,
      shopName: shopName,
      address: address,
      city: city,
      state: stateOrProvince,
      zipCode: zipCode,
      country: country,
      phoneNumber: phoneNumber,
      shopEmail: shopEmail,
      inviteCode: inviteCode,
      shopCode: shopCode,
    );

    state = authState;

    // Email verification disabled - users are signed up immediately
    // if (!authState.hasError) {
    //   _pendingVerificationEmail = email;
    // }

    // Return true if signup was successful (no error), false if there was an error
    return !authState.hasError;
  }

  Future<bool> signIn({required String email, required String password}) async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);

    final authState = await AuthService.signIn(
      email: email,
      password: password,
    );

    state = authState;

    // Industry standard: Refresh session data from Supabase after successful login
    // This ensures the user sees their latest data from the cloud
    if (authState.isAuthenticated) {
      _ref.read(sessionHistoryProvider.notifier).refreshSessions().catchError((
        e,
      ) {
        // Silently handle error - user will see local data
      });
    }

    return authState.isAuthenticated;
  }

  Future<void> signOut() async {
    await AuthService.signOut();
    state = const AuthState(
      status: AuthStatus.unauthenticated,
      isInitialized: true,
    );
  }

  Future<bool> resetPassword(String email) async {
    return await AuthService.resetPassword(email);
  }

  Future<bool> verifyOtpAndUpdatePassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    return await AuthService.verifyOtpAndUpdatePassword(
      email: email,
      token: token,
      newPassword: newPassword,
    );
  }

  Future<bool> updatePassword(String newPassword) async {
    return await AuthService.updatePassword(newPassword);
  }

  Future<User?> updateUserProfile({
    String? firstName,
    String? lastName,
    String? phoneNumber,
    String? department,
  }) async {
    final updatedUser = await AuthService.updateUserProfile(
      firstName: firstName,
      lastName: lastName,
      phoneNumber: phoneNumber,
      department: department,
    );

    if (updatedUser != null) {
      state = state.copyWith(user: updatedUser);
    }

    return updatedUser;
  }

  Future<User?> addUserToShop({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required UserRole role,
    String? phoneNumber,
    String? department,
  }) async {
    final shop = state.shop;
    if (shop == null) return null;

    return await AuthService.addUserToShop(
      email: email,
      password: password,
      firstName: firstName,
      lastName: lastName,
      shopId: shop.id,
      role: role,
      phoneNumber: phoneNumber,
      department: department,
    );
  }

  // Email verification methods disabled - keeping for potential future use
  // Future<bool> verifyEmail({
  //   required String email,
  //   required String otp,
  // }) async {
  //   state = state.copyWith(
  //     status: AuthStatus.loading,
  //     clearError: true,
  //   );
  //
  //   final authState = await AuthService.verifyEmailOtp(
  //     email: email,
  //     token: otp,
  //   );
  //
  //   state = authState;
  //   return authState.isAuthenticated;
  // }
  //
  // Future<bool> resendVerificationCode(String email) async {
  //   return await AuthService.resendVerificationOtp(email);
  // }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  void refresh() async {
    state = state.copyWith(status: AuthStatus.loading);
    await _initializeAuth();
  }

  // Email verification methods disabled - keeping for potential future use
  // Get pending verification email and clear it
  // String? getPendingVerificationEmail() {
  //   final email = _pendingVerificationEmail;
  //   _pendingVerificationEmail = null;
  //   return email;
  // }
  //
  // // Check if user needs email verification
  // bool get needsEmailVerification => _pendingVerificationEmail != null;

  Future<AuthState> getCurrentSession() async {
    return await AuthService.getCurrentSession();
  }
}
