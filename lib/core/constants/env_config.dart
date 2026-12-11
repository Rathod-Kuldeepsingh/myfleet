/// Environment configuration supplied via `--dart-define` or safe local defaults.
/// Never embed Supabase `service_role` keys in the Flutter client.
class EnvConfig {
  EnvConfig._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://biyrqslrhftixaiumwvq.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_XJ6vN1IB2lQXwJJnRCIRig_yc6hiZL5',
  );

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://myfleet-1bgw.onrender.com',
  );

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
