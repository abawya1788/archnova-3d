import 'package:flutter/foundation.dart' show kIsWeb;

/// Application-wide configuration and build-time feature switches.
///
/// Values marked `String.fromEnvironment` are baked in at compile time. Pass
/// them with `--dart-define-from-file=.env` (see `.env.example`), which keeps
/// secrets out of the repository and out of the compiled bundle's source.
class AppConfig {
  const AppConfig._();

  static const String appName = 'ArchNova 3D';
  static const String tagline = 'Design your land. Build your vision.';
  static const String appVersion = '1.0.0';

  /// Supabase project URL, e.g. `https://abcdefgh.supabase.co`.
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// New-style publishable key (`sb_publishable_...`). Safe to ship to clients;
  /// it only unlocks what Row Level Security allows.
  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Legacy anon key (`eyJ...`), still accepted for older projects.
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  static String get supabaseKey => supabasePublishableKey.isNotEmpty
      ? supabasePublishableKey
      : supabaseAnonKey;

  /// True when the build can talk to a real backend.
  static bool get hasSupabaseCredentials =>
      supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;

  /// Mock repositories are only used for builds without credentials, which
  /// keeps widget tests and offline UI work deterministic.
  static bool get useMockData => !hasSupabaseCredentials;

  /// Simulated network latency used by the mock repositories.
  static const Duration mockLatency = Duration(milliseconds: 700);

  /// Largest plot, in metres, the polygon editor can draw. It also bounds the
  /// canvas and keeps the drawing scale predictable.
  static const double maxPlotExtentMeters = 40;

  /// Where Supabase sends the browser back after an OAuth round trip.
  ///
  /// Web builds return to the page that started the flow, which must be listed
  /// under *Authentication → URL configuration → Redirect URLs*. Native builds
  /// need the `archnova3d` scheme registered in the platform manifests.
  static String get oauthRedirectUrl =>
      kIsWeb ? Uri.base.origin : 'archnova3d://login-callback';

  /// Edge Function that opens a Stripe Checkout session.
  static const String stripeCheckoutFunction = 'stripe-checkout';

  /// Edge Function that opens the Stripe customer portal (cancel / invoices).
  static const String stripePortalFunction = 'stripe-portal';
}
