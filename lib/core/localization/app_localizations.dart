import 'package:material_ui/material_ui.dart';

import 'app_language.dart';
import 'arabic_strings.dart';

/// Resolves an English UI string to the active language.
///
/// The app is written in English and translated through a dictionary keyed by
/// the English source text ([kArabicStrings]). Two lookups happen, in order:
///
/// 1. an exact match, for fixed labels;
/// 2. a template match, for interpolated text such as `"3 rooms"`, where the
///    dictionary holds `"{0} rooms"` and `{n}` captures the nth value.
///
/// An unknown string falls back to English, so a new label never renders as a
/// raw key.
class AppLocalizations {
  const AppLocalizations(this.language);

  final AppLanguage language;

  static const AppLocalizations fallback = AppLocalizations(
    AppLanguage.english,
  );

  static AppLocalizations of(BuildContext context) =>
      Localizations.of<AppLocalizations>(context, AppLocalizations) ?? fallback;

  /// Translates [input] for the active language.
  ///
  /// Matched values are translated too (one level), so a label such as
  /// `"20 × 30 m · perimeter 100 m"` turns the measured size into Arabic as
  /// well instead of leaving `"20 × 30 m"` in an otherwise Arabic line.
  String translate(String input, {bool nested = false}) {
    if (input.isEmpty || language == AppLanguage.english) return input;
    final String? exact = kArabicStrings[input];
    if (exact != null) return exact;
    for (final _TranslationTemplate template in _templates) {
      final Match? match = template.pattern.firstMatch(input);
      if (match == null) continue;
      return template.render(
        match,
        nested ? null : (String value) => translate(value, nested: true),
      );
    }
    return input;
  }

  /// Templates are tried most-specific first: a template with more literal
  /// text wins over a looser one, so `"{0} m walls · {1} rooms"` is not
  /// swallowed by the generic `"{0} · {1}"` entry.
  static final List<_TranslationTemplate> _templates =
      (kArabicStrings.entries
          .where((MapEntry<String, String> entry) => entry.key.contains('{'))
          .map(
            (MapEntry<String, String> entry) =>
                _TranslationTemplate(entry.key, entry.value),
          )
          .toList()
        ..sort(
          (_TranslationTemplate a, _TranslationTemplate b) =>
              b.literalLength.compareTo(a.literalLength),
        ));

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();
}

/// Interpolated dictionary entry: `"{0} rooms"` matches `"3 rooms"`.
class _TranslationTemplate {
  _TranslationTemplate(this.source, this.translation)
    : pattern = RegExp(
        '^${source.split(RegExp(r'\{\d+\}')).map(RegExp.escape).join('(.+?)')}\$',
        dotAll: true,
      );

  final String source;
  final String translation;
  final RegExp pattern;

  /// Characters that have to match literally, used to order the templates.
  int get literalLength =>
      source.replaceAll(RegExp(r'\{\d+\}'), '').trim().length;

  String render(Match match, String Function(String input)? translateValue) {
    return translation.replaceAllMapped(RegExp(r'\{(\d+)\}'), (
      Match placeholder,
    ) {
      final int index = int.parse(placeholder.group(1)!) + 1;
      final String value = index < match.groupCount + 1
          ? (match.group(index) ?? '')
          : '';
      return translateValue == null ? value : translateValue(value);
    });
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == AppLanguage.arabic.code ||
      locale.languageCode == AppLanguage.english.code;

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(AppLanguage.fromLocale(locale));

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

extension AppLocalizationsContext on BuildContext {
  /// Shorthand for translating non-[Text] strings: hints, tooltips, labels and
  /// validator messages.
  String tr(String input) => AppLocalizations.of(this).translate(input);

  AppLanguage get language => AppLocalizations.of(this).language;
}
