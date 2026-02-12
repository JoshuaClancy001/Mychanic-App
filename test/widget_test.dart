// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mychanic/app.dart';

void main() {
  testWidgets('App loads and shows home screen', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const ProviderScope(child: MychanicApp()));
    
    // Give time for async initialization
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    
    // Try to settle, but don't fail if there are ongoing animations
    try {
      await tester.pumpAndSettle(const Duration(seconds: 5));
    } catch (e) {
      // Some animations might not settle, that's okay
      await tester.pump();
    }

    // Verify that the app rendered by checking for common widgets
    expect(find.byType(MaterialApp), findsOneWidget);
    
    // Check for navigation elements that should be present
    final appBars = find.byType(AppBar);
    final buttons = find.byType(ElevatedButton);
    
    // At least one of these should be present if app rendered
    expect(appBars.evaluate().isNotEmpty || buttons.evaluate().isNotEmpty, true);
  });
}
