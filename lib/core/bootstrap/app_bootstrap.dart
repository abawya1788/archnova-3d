import 'package:material_ui/material_ui.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';

/// Startup work that must finish before the first frame.
///
/// Supabase is only initialised when credentials were provided at build time.
/// `supabase_flutter` persists the session in secure local storage by default,
/// so a reload restores the signed-in user without a round trip to the login
/// screen.
class AppBootstrap {
  const AppBootstrap._();

  static Future<void> initialize() async {
    if (!AppConfig.hasSupabaseCredentials) {
      debugPrint(
        '[ArchNova] No Supabase credentials found — running on mock data. '
        'Run with --dart-define-from-file=.env to use the real backend.',
      );
      return;
    }

    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseKey,
      debug: false,
    );
    debugPrint('[ArchNova] Supabase initialised (${AppConfig.supabaseUrl}).');
  }
}
