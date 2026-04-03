import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'providers/language_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Preload language preference before app starts to avoid flash of wrong language
  final initialLocale = await preloadLanguagePreference();

  // Initialize API client (loads persisted tokens from storage)
  await ApiClient.instance.initialize();

  // Restore auth session from stored tokens (no-op if no tokens saved)
  await AuthService.getCurrentSession();

  // Initialize notifications and request permissions
  await NotificationService.initialize();

  runApp(
    ProviderScope(
      overrides: [
        languageProvider.overrideWith((ref) => LanguageNotifier(initialLocale)),
      ],
      child: const MychanicApp(),
    ),
  );
}
