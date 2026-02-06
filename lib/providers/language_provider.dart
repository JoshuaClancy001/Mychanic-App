import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _languagePreferenceKey = 'language_preference';

/// Provider that manages the current app locale.
/// 
/// IMPORTANT: This provider should be overridden in main.dart with the preloaded
/// locale to avoid flash of wrong language on startup. The default English locale
/// is only used as a fallback if the override is missing.
/// 
/// Usage in main.dart:
/// ```dart
/// final initialLocale = await preloadLanguagePreference();
/// runApp(
///   ProviderScope(
///     overrides: [
///       languageProvider.overrideWith((ref) => LanguageNotifier(initialLocale)),
///     ],
///     child: const MychanicApp(),
///   ),
/// );
/// ```
final languageProvider = StateNotifierProvider<LanguageNotifier, Locale>((ref) {
  // Default to English - this should be overridden in main.dart with preloaded locale
  return LanguageNotifier(const Locale('en'));
});

class LanguageNotifier extends StateNotifier<Locale> {
  LanguageNotifier(super.initialLocale);

  /// Change the app language and persist the preference
  Future<void> setLanguage(Locale locale) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_languagePreferenceKey, locale.languageCode);
      state = locale;
    } catch (e) {
      debugPrint('Error saving language preference: $e');
    }
  }

  /// Get list of supported locales
  static List<Locale> get supportedLocales => const [
    Locale('en'), // English
    Locale('es'), // Spanish
  ];

  /// Get display name for a locale
  static String getLanguageDisplayName(Locale locale) {
    switch (locale.languageCode) {
      case 'en':
        return 'English';
      case 'es':
        return 'Español';
      default:
        return locale.languageCode;
    }
  }
}

/// Helper function to preload language preference before app starts.
/// Call this in main() before runApp() and use the result to override languageProvider.
/// 
/// This ensures the correct language is available synchronously when the first
/// frame renders, avoiding any flash of wrong language.
Future<Locale> preloadLanguagePreference() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final languageCode = prefs.getString(_languagePreferenceKey);
    if (languageCode != null) {
      return Locale(languageCode);
    }
  } catch (e) {
    debugPrint('Error preloading language preference: $e');
  }
  return const Locale('en');
}
