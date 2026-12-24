/// Application-wide configuration.
///
/// Sprint 1 runs entirely on mock data. The Supabase credentials are read from
/// `--dart-define` values so that wiring a real backend in Sprint 2 does not
/// require touching the UI layer.
class AppConfig {
  const AppConfig._();

  static const String appName = 'ArchNova 3D';
  static const String tagline = 'Design your land. Build your vision.';
  static const String appVersion = '1.0.0';

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// True when both Supabase defines were supplied at build time.
  static bool get hasSupabaseCredentials =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Master switch for the mock repositories used by the Sprint 1 build.
  static const bool useMockData = true;

  /// Simulated network latency so loading states are visible during demos.
  static const Duration mockLatency = Duration(milliseconds: 700);
}
