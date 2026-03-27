class EnvironmentConfig {
  static String get openAIApiKey {
    const key = String.fromEnvironment('OPENAI_API_KEY');
    if (key.isEmpty) throw Exception('OPENAI_API_KEY not configured');
    return key;
  }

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

  static String get lokiHost {
    const value = String.fromEnvironment('LOKI_HOST');
    if (value.isEmpty) throw Exception('LOKI_HOST not configured');
    return value;
  }

  static String get lokiUsername {
    const value = String.fromEnvironment('LOKI_USERNAME');
    if (value.isEmpty) throw Exception('LOKI_USERNAME not configured');
    return value;
  }

  static String get lokiApiKey {
    const value = String.fromEnvironment('LOKI_API_KEY');
    if (value.isEmpty) throw Exception('LOKI_API_KEY not configured');
    return value;
  }

  static String get environment {
    const value = String.fromEnvironment('ENVIRONMENT');
    return value.isEmpty ? 'development' : value;
  }

  static bool get isOpenAIConfigured {
    const key = String.fromEnvironment('OPENAI_API_KEY');
    return key.isNotEmpty;
  }

  static bool get isSupabaseConfigured {
    const url = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_ANON_KEY');
    return url.isNotEmpty && key.isNotEmpty;
  }
}
