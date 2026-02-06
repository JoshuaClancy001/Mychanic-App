import 'user.dart';
import 'shop.dart';
import 'enums.dart';

class AuthState {
  final AuthStatus status;
  final User? user;
  final Shop? shop;
  final String? errorMessage;
  final bool isInitialized;

  const AuthState({
    this.status = AuthStatus.unauthenticated,
    this.user,
    this.shop,
    this.errorMessage,
    this.isInitialized = false,
  });

  bool get isAuthenticated => 
      status == AuthStatus.authenticated && user != null && shop != null;
  
  bool get isLoading => status == AuthStatus.loading;
  
  bool get hasError => status == AuthStatus.error && errorMessage != null;
  
  bool get isUnauthenticated => status == AuthStatus.unauthenticated;

  AuthState copyWith({
    AuthStatus? status,
    User? user,
    Shop? shop,
    String? errorMessage,
    bool? isInitialized,
    bool clearUser = false,
    bool clearShop = false,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      shop: clearShop ? null : (shop ?? this.shop),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isInitialized: isInitialized ?? this.isInitialized,
    );
  }

  @override
  String toString() {
    return 'AuthState(status: $status, user: ${user?.email}, shop: ${shop?.name}, error: $errorMessage)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AuthState &&
        other.status == status &&
        other.user == user &&
        other.shop == shop &&
        other.errorMessage == errorMessage &&
        other.isInitialized == isInitialized;
  }

  @override
  int get hashCode {
    return Object.hash(
      status,
      user,
      shop,
      errorMessage,
      isInitialized,
    );
  }
}

