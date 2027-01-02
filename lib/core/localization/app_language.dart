import 'package:material_ui/material_ui.dart';

/// Languages the app ships with.
///
/// The code is the ISO code handed to [Locale]; [nativeLabel] is what the
/// toggle shows, so a reader always recognises their own language.
enum AppLanguage {
  english('en', 'English', 'English'),
  arabic('ar', 'العربية', 'Arabic');

  const AppLanguage(this.code, this.nativeLabel, this.englishLabel);

  final String code;
  final String nativeLabel;
  final String englishLabel;

  Locale get locale => Locale(code);

  bool get isArabic => this == AppLanguage.arabic;

  /// Right-to-left for Arabic, left-to-right for everything else.
  TextDirection get direction =>
      isArabic ? TextDirection.rtl : TextDirection.ltr;

  /// Label of the *other* language, for a toggle that switches away.
  String get toggledLabel => isArabic
      ? AppLanguage.english.nativeLabel
      : AppLanguage.arabic.nativeLabel;

  static AppLanguage fromCode(String? code) =>
      code != null && code.toLowerCase().startsWith('ar')
      ? AppLanguage.arabic
      : AppLanguage.english;

  /// Language of the device, used as the first-run default.
  static AppLanguage fromLocale(Locale locale) => fromCode(locale.languageCode);
}
