import 'package:material_ui/material_ui.dart' show debugPrint;
import 'package:shared_preferences/shared_preferences.dart';

import 'app_language.dart';

/// Remembers the interface language across reloads.
///
/// [load] runs once during bootstrap and caches the answer, so the very first
/// frame of [LanguageController] is already in the right language and the app
/// never flashes English before switching to Arabic. Writes are fire-and-forget
/// because a failed preference write must not block the toggle.
class LanguageStore {
  const LanguageStore._();

  static const String _key = 'archnova.language';

  static AppLanguage? _cached;

  /// Language saved by a previous run, or `null` on a first visit.
  static AppLanguage? get cached => _cached;

  static Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? stored = prefs.getString(_key);
      _cached = stored == null ? null : AppLanguage.fromCode(stored);
    } on Exception catch (error) {
      debugPrint('[ArchNova] language preference unavailable: $error');
    }
  }

  static Future<void> save(AppLanguage language) async {
    _cached = language;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, language.code);
    } on Exception catch (error) {
      debugPrint('[ArchNova] could not persist language: $error');
    }
  }
}
