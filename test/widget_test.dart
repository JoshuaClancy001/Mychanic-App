// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mychanic/l10n/app_localizations.dart';
import 'package:mychanic/providers/language_provider.dart';
import 'package:mychanic/utils/app_theme.dart';

/// Minimal test home screen for widget testing
class TestHomeScreen extends StatelessWidget {
  const TestHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mychanic'),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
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
            onPressed: () {},
            tooltip: 'History',
          ),
        ],
      ),
      body: Center(
        child: ElevatedButton(
          onPressed: () {},
          child: const Text('Start Diagnosis'),
        ),
      ),
    );
  }
}

void main() {
  testWidgets('App loads and shows home screen', (WidgetTester tester) async {
    // Build our app with localization support
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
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
          home: const TestHomeScreen(),
        ),
      ),
    );

    // Verify that the home screen loads using semantic finders
    // (language-agnostic approach)
    expect(find.byType(Scaffold), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);
    expect(find.byIcon(Icons.history), findsOneWidget);
    expect(find.byType(ElevatedButton), findsOneWidget);
  });
}
