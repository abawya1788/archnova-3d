import 'package:material_ui/material_ui.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';

/// Startup work that must finish before the first frame.
///
/// Supabase is only initialised when `SUPABASE_URL` and `SUPABASE_ANON_KEY`
/// were provided at build time, so the Sprint 1 app runs fully offline.
class AppBootstrap {
  const AppBootstrap._();

  static Future<void> initialize() async {
    if (!AppConfig.hasSupabaseCredentials) {
      debugPrint(
        '[ArchNova] No Supabase credentials found — running on mock data.',
      );
      return;
    }

    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
      debug: false,
    );
  }
}
