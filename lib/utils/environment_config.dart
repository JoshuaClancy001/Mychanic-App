class EnvironmentConfig {
  static String get apiBaseUrl {
    const url = String.fromEnvironment('API_BASE_URL');
    if (url.isEmpty) throw Exception('API_BASE_URL not configured');
    return url;
  }

  // Safe to expose — scoped by Row Level Security on the database.
  static String get supabaseUrl {
    const url = String.fromEnvironment('SUPABASE_URL');
    if (url.isEmpty) throw Exception('SUPABASE_URL not configured');
    return url;
  }

  static String get supabaseAnonKey {
    const key = String.fromEnvironment('SUPABASE_ANON_KEY');
    if (key.isEmpty) throw Exception('SUPABASE_ANON_KEY not configured');
    return key;
  }

  static String get environment {
    const value = String.fromEnvironment('ENVIRONMENT');
    return value.isEmpty ? 'development' : value;
  }
}
