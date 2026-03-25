import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../utils/app_theme.dart';
import '../providers/diagnostic_session_provider.dart';

/// Root shell for the app that provides bottom navigation
class AppShell extends ConsumerWidget {
  final Widget child;
  final String currentLocation;

  const AppShell({
    required this.child,
    required this.currentLocation,
    super.key,
  });

  int _getSelectedIndex() {
    if (currentLocation.startsWith('/home')) return 0;
    if (currentLocation.startsWith('/sessions')) return 1;
    if (currentLocation.startsWith('/new-session') || 
        currentLocation.startsWith('/start-diagnostic-session')) return 2;
    if (currentLocation.startsWith('/settings')) return 3;
    return 0; // Default to home
  }

  Future<void> _onBottomNavTapped(
    BuildContext context,
    WidgetRef ref,
    int index,
  ) async {
    // Get the target route based on index
    final String targetRoute = _getTargetRoute(index);

    // If there's an active session with unsaved changes, prompt before leaving.
    // AppShell only renders within the ShellRoute (home/sessions/etc.), so this
    // catches the case where the user backed out of the session screen into the
    // shell while the session was still dirty.
    final sessionState = ref.read(diagnosticSessionProvider);
    if (sessionState.hasUnsavedChanges && sessionState.sessionId != null) {
      final shouldSave = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Unsaved Changes'),
          content: const Text(
            'This session has unsaved changes. Would you like to save before leaving?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Don\'t Save'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDB2777),
              ),
              child: const Text('Save & Leave'),
            ),
          ],
        ),
      );

      if (shouldSave == null) return; // Dismissed — don't navigate

      if (shouldSave) {
        try {
          await ref.read(diagnosticSessionProvider.notifier).saveSessionToDB();
          if (context.mounted) context.go(targetRoute);
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed to save: $e'),
                backgroundColor: AppTheme.errorRed,
              ),
            );
          }
        }
      } else {
        ref.read(diagnosticSessionProvider.notifier).revertUnsavedChanges();
        if (context.mounted) context.go(targetRoute);
      }
      return;
    }

    context.go(targetRoute);
  }

  String _getTargetRoute(int index) {
    switch (index) {
      case 0:
        return '/home';
      case 1:
        return '/sessions';
      case 2:
        return '/new-session';
      case 3:
        return '/settings';
      default:
        return '/home';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: child,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _getSelectedIndex(),
        onTap: (index) => _onBottomNavTapped(context, ref, index),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history),
            label: 'Sessions',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add_circle_outline),
            label: 'New Diagnostic',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: AppTheme.primaryColor,
        unselectedItemColor: AppTheme.mediumGray,
        elevation: 8,
      ),
    );
  }
}
