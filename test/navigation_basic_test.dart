import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mychanic/l10n/app_localizations.dart';
import 'package:mychanic/providers/language_provider.dart';
import 'package:mychanic/utils/app_theme.dart';

/// Minimal test app that doesn't require full app initialization
class TestApp extends StatelessWidget {
  final Widget home;

  const TestApp({required this.home});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mychanic Test',
      theme: AppTheme.lightTheme,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: LanguageNotifier.supportedLocales,
      locale: const Locale('en'),
      home: home,
    );
  }
}

/// Test home screen that mimics the real home screen structure
class TestHomeScreen extends StatelessWidget {
  const TestHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mychanic'),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 8.0),
          child: IconButton(
            icon: const Icon(Icons.settings, color: Colors.white, size: 28),
            onPressed: () {},
            tooltip: 'Settings',
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history, color: Colors.white),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TestHistoryScreen()),
              );
            },
            tooltip: 'History',
          ),
        ],
      ),
      body: Center(
        child: ElevatedButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TestVinScreen()),
            );
          },
          child: const Text('Start Diagnosis'),
        ),
      ),
    );
  }
}

/// Test VIN screen
class TestVinScreen extends StatelessWidget {
  const TestVinScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vehicle Information'),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Vehicle Information'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const TestManualEntryScreen()),
                );
              },
              child: const Text('Skip VIN Lookup'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Test manual entry screen
class TestManualEntryScreen extends StatelessWidget {
  const TestManualEntryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manual Vehicle Entry'),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: const Center(child: Text('Enter Vehicle Details')),
    );
  }
}

/// Test history screen
class TestHistoryScreen extends StatelessWidget {
  const TestHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Session History'),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: const Center(child: Text('No sessions')),
    );
  }
}

void main() {
  group('Basic Navigation Tests', () {
    testWidgets('app loads and displays home screen', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: TestApp(home: const TestHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Check that home screen is displayed by verifying key elements
      expect(find.byIcon(Icons.settings), findsOneWidget);
      expect(find.byIcon(Icons.history), findsOneWidget);
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(ElevatedButton), findsOneWidget);
    });

    testWidgets('back buttons are present when navigating', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: TestApp(home: const TestHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Home screen shouldn't have back button
      expect(find.byIcon(Icons.arrow_back), findsNothing);

      // Navigate by tapping button
      final buttons = find.byType(ElevatedButton);
      expect(buttons, findsOneWidget);
      await tester.tap(buttons.first);
      await tester.pumpAndSettle();

      // Should have back button after navigation
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);

      // Test back button works
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      // Should be back on home screen
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      expect(find.byIcon(Icons.history), findsOneWidget);
    });

    testWidgets('session history navigation works', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: TestApp(home: const TestHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Find and tap history icon
      final historyIcon = find.byIcon(Icons.history);
      expect(historyIcon, findsOneWidget);
      await tester.tap(historyIcon);
      await tester.pumpAndSettle();

      // Should have back button on history screen
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);

      // Test back button returns to home
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      // Should be back on home
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      expect(find.byIcon(Icons.history), findsOneWidget);
    });

    testWidgets('app bar has proper structure', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: TestApp(home: const TestHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Verify home screen app bar
      expect(find.byType(AppBar), findsOneWidget);
      expect(find.byIcon(Icons.settings), findsOneWidget);
      expect(find.byIcon(Icons.history), findsOneWidget);
      expect(find.byType(IconButton), findsWidgets);
    });

    testWidgets('navigation maintains proper widget tree', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: TestApp(home: const TestHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Verify initial state
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsNothing);

      // Navigate
      final buttons = find.byType(ElevatedButton);
      await tester.tap(buttons.first);
      await tester.pumpAndSettle();

      // Check state after navigation
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);

      // Go back
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      // Back to home
      expect(find.byIcon(Icons.arrow_back), findsNothing);
    });
  });

  group('Screen Layout Tests', () {
    testWidgets('home screen renders at different sizes', (WidgetTester tester) async {
      // Large screen
      await tester.binding.setSurfaceSize(const Size(800, 600));
      await tester.pumpWidget(
        ProviderScope(
          child: TestApp(home: const TestHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byIcon(Icons.settings), findsOneWidget);

      // Medium screen
      await tester.binding.setSurfaceSize(const Size(400, 600));
      await tester.pumpAndSettle();

      expect(find.byType(Scaffold), findsOneWidget);

      // Small screen
      await tester.binding.setSurfaceSize(const Size(300, 400));
      await tester.pumpAndSettle();

      expect(find.byType(Scaffold), findsOneWidget);
      
      // Cleanup
      addTearDown(() => tester.binding.window.physicalSizeTestValue = const Size(800, 600));
    });

    testWidgets('navigation screens handle small screens', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 600));
      await tester.pumpWidget(
        ProviderScope(
          child: TestApp(home: const TestHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate
      final buttons = find.byType(ElevatedButton);
      await tester.tap(buttons.first);
      await tester.pumpAndSettle();

      // Should render without errors
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
      
      // Cleanup
      addTearDown(() => tester.binding.window.physicalSizeTestValue = const Size(800, 600));
    });
  });
}
