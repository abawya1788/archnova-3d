import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_language.dart';

/// Holds the interface language.
///
/// The first frame follows the device language — an Arabic phone or browser
/// opens the app in Arabic with a right-to-left layout — and the toggle in the
/// top bar overrides it for the rest of the session.
class LanguageController extends Notifier<AppLanguage> {
  @override
  AppLanguage build() =>
      AppLanguage.fromLocale(PlatformDispatcher.instance.locale);

  void set(AppLanguage language) => state = language;

  void toggle() =>
      state = state.isArabic ? AppLanguage.english : AppLanguage.arabic;
}

final languageProvider = NotifierProvider<LanguageController, AppLanguage>(
  LanguageController.new,
);
