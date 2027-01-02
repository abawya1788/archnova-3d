import 'dart:async' show unawaited;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_language.dart';
import 'language_store.dart';

/// Holds the interface language.
///
/// The saved choice wins, so Arabic survives a reload or a cold start; a first
/// visit follows the device language — an Arabic phone or browser opens the app
/// in Arabic with a right-to-left layout. Every change is persisted.
class LanguageController extends Notifier<AppLanguage> {
  @override
  AppLanguage build() =>
      LanguageStore.cached ??
      AppLanguage.fromLocale(PlatformDispatcher.instance.locale);

  void set(AppLanguage language) {
    if (state == language) return;
    state = language;
    unawaited(LanguageStore.save(language));
  }

  void toggle() =>
      set(state.isArabic ? AppLanguage.english : AppLanguage.arabic);
}

final languageProvider = NotifierProvider<LanguageController, AppLanguage>(
  LanguageController.new,
);
