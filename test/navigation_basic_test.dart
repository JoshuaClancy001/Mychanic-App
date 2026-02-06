import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mychanic/app.dart';

void main() {
  group('Basic Navigation Tests', () {
    testWidgets('app loads and displays home screen', (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: MychanicApp()));
      await tester.pumpAndSettle();

      // Check that home screen elements are present
      expect(find.text('Mychanic'), findsOneWidget);
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.text('Start Diagnosis'), findsOneWidget);
    });

    testWidgets('back buttons are present in all app bars', (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: MychanicApp()));
      await tester.pumpAndSettle();

      // Home screen shouldn't have back button (it's the root)
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      
      // Navigate to VIN entry
      await tester.tap(find.text('Start Diagnosis'));
      await tester.pumpAndSettle();

      // VIN entry should have back button
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
      expect(find.text('Vehicle Information'), findsOneWidget);

      // Test back button works
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      // Should be back on home screen
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
    });

    testWidgets('session history has working back button', (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: MychanicApp()));
      await tester.pumpAndSettle();

      // Find and tap the history icon in app bar
      final historyIcon = find.byIcon(Icons.history);
      expect(historyIcon, findsOneWidget);
      await tester.tap(historyIcon);
      await tester.pumpAndSettle();

      // Should be on session history screen with back button
      expect(find.text('Session History'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);

      // Test back button
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      // Should be back on home
      expect(find.text('Welcome Back'), findsOneWidget);
    });

    testWidgets('about dialog opens and closes properly', (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: MychanicApp()));
      await tester.pumpAndSettle();

      // Find and tap the About card
      await tester.tap(find.text('About'));
      await tester.pumpAndSettle();

      // Dialog should appear
      expect(find.text('About Mychanic'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);

      // Close dialog
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Should be back on home screen
      expect(find.text('Welcome Back'), findsOneWidget);
    });

    testWidgets('navigation flow maintains proper structure', (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: MychanicApp()));
      await tester.pumpAndSettle();

      // Start diagnosis flow
      await tester.tap(find.text('Start Diagnosis'));
      await tester.pumpAndSettle();

      // Should be on VIN entry with back button
      expect(find.text('Vehicle Information'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);

      // Use skip to go to manual entry
      await tester.tap(find.text('Skip VIN Lookup'));
      await tester.pumpAndSettle();

      // Should still be on VIN entry but with manual form
      expect(find.text('Manual Vehicle Entry'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);

      // Test back button still works
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      // Should be back on home
      expect(find.text('Welcome Back'), findsOneWidget);
    });

    testWidgets('all screens have proper app bar structure', (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: MychanicApp()));
      await tester.pumpAndSettle();

      // Test each screen by navigation
      
      // 1. Home screen - should have title and history icon
      expect(find.text('Mychanic'), findsOneWidget);
      expect(find.byIcon(Icons.history), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsNothing);

      // 2. VIN Entry screen
      await tester.tap(find.text('Start Diagnosis'));
      await tester.pumpAndSettle();
      
      expect(find.text('Vehicle Information'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);

      // Go back to test other screens
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      // 3. Session History screen
      await tester.tap(find.byIcon(Icons.history));
      await tester.pumpAndSettle();
      
      expect(find.text('Session History'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);

      // Test back button
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      
      expect(find.text('Welcome Back'), findsOneWidget);
    });
  });

  group('Screen Overflow Tests', () {
    testWidgets('home screen has no overflow issues', (WidgetTester tester) async {
      // Test with different screen sizes
      await tester.binding.setSurfaceSize(const Size(800, 600));
      await tester.pumpWidget(const ProviderScope(child: MychanicApp()));
      await tester.pumpAndSettle();

      // Should render without overflow
      expect(find.text('Welcome Back'), findsOneWidget);

      // Test with smaller screen
      await tester.binding.setSurfaceSize(const Size(400, 600));
      await tester.pumpAndSettle();

      // Should still render properly
      expect(find.text('Welcome Back'), findsOneWidget);

      // Test with very small screen
      await tester.binding.setSurfaceSize(const Size(300, 400));
      await tester.pumpAndSettle();

      // Should still render (content might be scrollable)
      expect(find.text('Welcome Back'), findsOneWidget);
    });

    testWidgets('VIN entry screen handles small screens', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 600));
      await tester.pumpWidget(const ProviderScope(child: MychanicApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start Diagnosis'));
      await tester.pumpAndSettle();

      // Should render without overflow
      expect(find.text('Vehicle Information'), findsOneWidget);
      expect(find.text('Enter Vehicle Details'), findsOneWidget);
    });

  });
}
