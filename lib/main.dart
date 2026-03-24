import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'app.dart';
import 'services/supabase_service.dart';
import 'services/notification_service.dart';
import 'providers/language_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables
  await dotenv.load(fileName: ".env");

  // Preload language preference before app starts to avoid flash of wrong language
  final initialLocale = await preloadLanguagePreference();

  // Initialize Supabase (required for app functionality)
  try {
    await SupabaseService.initialize();
  } catch (e) {
    // Supabase initialization failed - app requires internet
  }

  // Initialize notifications and request permissions
  await NotificationService.initialize();
  NotificationService.testNow(); // TODO: remove after testing — fires 3s after launch

  runApp(
    ProviderScope(
      overrides: [
        // Override the language provider with the preloaded locale
        languageProvider.overrideWith((ref) => LanguageNotifier(initialLocale)),
      ],
      child: const MychanicApp(),
    ),
  );
}
