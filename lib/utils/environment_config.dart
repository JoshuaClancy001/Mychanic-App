import 'package:flutter_dotenv/flutter_dotenv.dart';

class EnvironmentConfig {
  // Industry standard: Use dart-define for production builds, .env for development
  static String get openAIApiKey {
    // Try dart-define first (production), fallback to .env (development)
    const dartDefineKey = String.fromEnvironment('OPENAI_API_KEY');
    if (dartDefineKey.isNotEmpty) {
      return dartDefineKey;
    }

    final key = dotenv.env['OPENAI_API_KEY'];
    if (key == null || key.isEmpty) {
      throw Exception('OPENAI_API_KEY not found in environment variables');
    }
    return key;
  }

  static String get supabaseUrl {
    // Try dart-define first (production), fallback to .env (development)
    const dartDefineUrl = String.fromEnvironment('SUPABASE_URL');
    if (dartDefineUrl.isNotEmpty) {
      return dartDefineUrl;
    }

    final url = dotenv.env['SUPABASE_URL'];
    if (url == null || url.isEmpty) {
      throw Exception('SUPABASE_URL not found in environment variables');
    }
    return url;
  }

  static String get supabaseAnonKey {
    // Try dart-define first (production), fallback to .env (development)
    const dartDefineKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    if (dartDefineKey.isNotEmpty) {
      return dartDefineKey;
    }

    final key = dotenv.env['SUPABASE_ANON_KEY'];
    if (key == null || key.isEmpty) {
      throw Exception('SUPABASE_ANON_KEY not found in environment variables');
    }
    return key;
  }

  static String get apiBaseUrl {
    const dartDefineUrl = String.fromEnvironment('API_BASE_URL');
    if (dartDefineUrl.isNotEmpty) {
      return dartDefineUrl;
    }
    final url = dotenv.env['API_BASE_URL'];
    if (url != null && url.isNotEmpty) {
      return url;
    }
    return 'https://api.mychanic.com';
  }

  static bool get isOpenAIConfigured {
    try {
      openAIApiKey;
      return true;
    } catch (e) {
      return false;
    }
  }

  static bool get isSupabaseConfigured {
    try {
      supabaseUrl;
      supabaseAnonKey;
      return true;
    } catch (e) {
      return false;
    }
  }

  static Map<String, String> get allEnvironmentVariables {
    return Map<String, String>.from(dotenv.env);
  }

  static bool isConfigured(String key) {
    final value = dotenv.env[key];
    return value != null && value.isNotEmpty;
  }

  static String? getOptional(String key) {
    return dotenv.env[key];
  }

  static String getRequired(String key) {
    final value = dotenv.env[key];
    if (value == null || value.isEmpty) {
      throw Exception('$key not found in environment variables');
    }
    return value;
  }
}
