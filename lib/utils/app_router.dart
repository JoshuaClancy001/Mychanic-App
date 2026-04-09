import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../screens/app_shell.dart';
import '../screens/home_screen.dart';
import '../screens/chat_screen.dart';
import '../screens/vin_entry_screen.dart';
import '../screens/dtc_entry_screen.dart';
import '../screens/diagnostic_stepper_screen.dart';
import '../screens/diagnostic_summary_screen.dart';
import '../screens/session_history_screen.dart';
import '../screens/comprehensive_diagnosis_setup_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/interactive_diagnostic_sessions/start_diagnostic_session_screen.dart';
import '../screens/interactive_diagnostic_sessions/select_diagnostic_version_screen.dart';
import '../screens/interactive_diagnostic_sessions/diagnostic_session_flow_screen.dart';
import '../screens/interactive_diagnostic_sessions/diagnostic_tree_view_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/subscription_inactive_screen.dart';
import '../l10n/app_localizations.dart';
// import '../screens/auth/signup_screen.dart'; // Disabled - registration now handled via website
// import '../screens/auth/email_verification_screen.dart'; // Disabled - keeping for potential future use
import '../screens/auth/password_reset_otp_screen.dart';

/// Bridges a Riverpod provider to a [Listenable] so GoRouter can use
/// refreshListenable without being recreated on every state change.
/// This prevents modals/dialogs from being auto-dismissed when auth state updates.
class _GoRouterRefreshNotifier extends ChangeNotifier {
  late final ProviderSubscription<dynamic> _subscription;

  _GoRouterRefreshNotifier(Ref ref) {
    _subscription = ref.listen(authProvider, (_, __) {
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _GoRouterRefreshNotifier(ref);
  ref.onDispose(() => refreshNotifier.dispose());

  return GoRouter(
    initialLocation: '/home',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final isAuthenticated = authState.isAuthenticated;
      final isInitialized = authState.isInitialized;
      final isLoading = authState.isLoading;

      // Wait for auth to initialize
      if (!isInitialized && isLoading) {
        return null;
      }

      // Allow auth routes without authentication
      final isPublicRoute =
          state.matchedLocation.startsWith('/login') ||
          state.matchedLocation.startsWith('/password-reset-otp');

      // If not authenticated and trying to access protected route, go to login
      if (!isAuthenticated && !isPublicRoute) {
        return '/login';
      }

      // If authenticated and trying to access login, go to home
      if (isAuthenticated && state.matchedLocation.startsWith('/login')) {
        return '/home';
      }

      // Subscription gate: block non-admins when subscription is inactive
      if (isAuthenticated) {
        final authState = ref.read(authProvider);
        final isAdmin = authState.user?.isAdmin ?? false;
        final isSubscriptionActive = authState.shop?.subscriptionActive ?? true;
        final isSubscriptionRoute = state.matchedLocation == '/subscription-inactive';

        if (!isSubscriptionActive && !isAdmin && !isSubscriptionRoute) {
          return '/subscription-inactive';
        }
        if ((isSubscriptionActive || isAdmin) && isSubscriptionRoute) {
          return '/home';
        }
      }

      // No redirect needed
      return null;
    },
    routes: [
      // Auth routes (public)
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/password-reset-otp',
        name: 'password-reset-otp',
        builder: (context, state) => const PasswordResetOtpScreen(),
      ),
      // Signup route disabled - registration now handled via website (https://mychanic-site.vercel.app/register)
      // GoRoute(
      //   path: '/signup',
      //   name: 'signup',
      //   builder: (context, state) => const SignupScreen(),
      // ),
      // Email verification route disabled - keeping for potential future use
      // GoRoute(
      //   path: '/verify-email',
      //   name: 'verify-email',
      //   builder: (context, state) {
      //     final email = state.uri.queryParameters['email'] ?? '';
      //     return EmailVerificationScreen(email: email);
      //   },
      // ),

      // Protected routes with bottom navigation shell
      ShellRoute(
        builder: (context, state, child) {
          return AppShell(currentLocation: state.matchedLocation, child: child);
        },
        routes: [
          GoRoute(
            path: '/',
            name: 'chat',
            builder: (context, state) {
              final sessionId = state.uri.queryParameters['sessionId'];
              return ChatScreen(sessionId: sessionId);
            },
          ),
          GoRoute(
            path: '/home',
            name: 'home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/sessions',
            name: 'sessions',
            builder: (context, state) => const SessionHistoryScreen(),
          ),
          GoRoute(
            path: '/settings',
            name: 'settings',
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      ),

      // Subscription gate (no bottom nav, blocks app access)
      GoRoute(
        path: '/subscription-inactive',
        name: 'subscription-inactive',
        builder: (context, state) => const SubscriptionInactiveScreen(),
      ),

      // Other protected routes (without bottom nav)
      GoRoute(
        path: '/new-session',
        name: 'new-session',
        builder: (context, state) => const ComprehensiveDiagnosisSetupScreen(),
      ),
      GoRoute(
        path: '/vin-entry',
        name: 'vin-entry',
        builder: (context, state) => const VinEntryScreen(),
      ),
      GoRoute(
        path: '/dtc-entry',
        name: 'dtc-entry',
        builder: (context, state) => const DtcEntryScreen(),
      ),
      GoRoute(
        path: '/diagnosis-setup',
        name: 'diagnosis-setup',
        builder: (context, state) => const ComprehensiveDiagnosisSetupScreen(),
      ),
      GoRoute(
        path: '/diagnostic-stepper',
        name: 'diagnostic-stepper',
        builder: (context, state) => const DiagnosticStepperScreen(),
      ),
      GoRoute(
        path: '/diagnostic-summary',
        name: 'diagnostic-summary',
        builder: (context, state) => const DiagnosticSummaryScreen(),
      ),
      GoRoute(
        path: '/session-history',
        name: 'session-history',
        builder: (context, state) => const SessionHistoryScreen(),
      ),
      GoRoute(
        path: '/start-diagnostic-session',
        name: 'start-diagnostic-session',
        builder: (context, state) => const StartDiagnosticSessionScreen(),
      ),
      GoRoute(
        path: '/select-diagnostic-version',
        name: 'select-diagnostic-version',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return SelectDiagnosticVersionScreen(
            vehicle: extra?['vehicle'],
            dtcCodes: extra?['dtcCodes'] ?? [],
            symptoms: extra?['symptoms'] ?? '',
          );
        },
      ),
      GoRoute(
        path: '/interactive-diagnostic-flow',
        name: 'interactive-diagnostic-flow',
        builder: (context, state) => const DiagnosticSessionFlowScreen(),
      ),
      GoRoute(
        path: '/diagnostic-tree-view',
        name: 'diagnostic-tree-view',
        builder: (context, state) {
          final isResuming = state.uri.queryParameters['resuming'] == 'true';
          return DiagnosticTreeViewScreen(isResuming: isResuming);
        },
      ),
    ],
    errorBuilder: (context, state) {
      final l10n = AppLocalizations.of(context)!;
      return Scaffold(
        appBar: AppBar(title: Text(l10n.pageNotFoundTitle)),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 66, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                'Page not found: ${state.uri}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => context.go('/'),
                child: Text(l10n.goHomeButton),
              ),
            ],
          ),
        ),
      );
    },
  );
});

// Legacy AppRouter class for backward compatibility
class AppRouter {
  static const String chat = '/';
  static const String home = '/home';
  static const String sessions = '/sessions';
  static const String login = '/login';
  static const String newSession = '/new-session';
  static const String settings = '/settings';
  // static const String signup = '/signup'; // Disabled - registration now handled via website
  // static const String verifyEmail = '/verify-email'; // Disabled
  static const String vinEntry = '/vin-entry';
  static const String dtcEntry = '/dtc-entry';
  static const String diagnosisSetup = '/diagnosis-setup';
  static const String diagnosticStepper = '/diagnostic-stepper';
  static const String diagnosticSummary = '/diagnostic-summary';
  static const String sessionHistory = '/session-history';
  static const String startDiagnosticSession = '/start-diagnostic-session';
  static const String selectDiagnosticVersion = '/select-diagnostic-version';
  static const String interactiveDiagnosticFlow =
      '/interactive-diagnostic-flow';
  static const String diagnosticTreeView = '/diagnostic-tree-view';
}
