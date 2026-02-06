import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'app.dart';
import 'services/supabase_service.dart';
import 'services/sync_service.dart';
import 'providers/language_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Load environment variables
  await dotenv.load(fileName: ".env");
  
  // Preload language preference before app starts to avoid flash of wrong language
  final initialLocale = await preloadLanguagePreference();
  
  // Initialize Supabase (if credentials are available)
  try {
    await SupabaseService.initialize();
  } catch (e) {
    // App will continue with local-only functionality
  }
  
  // Initialize sync service
  try {
    final syncService = SyncService();
    await syncService.initialize();
  } catch (e) {
    // Sync functionality may be limited
  }
  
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