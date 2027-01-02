import 'package:archnova_3d/core/localization/app_language.dart';
import 'package:archnova_3d/core/localization/app_localizations.dart';
import 'package:archnova_3d/core/localization/arabic_strings.dart';
import 'package:archnova_3d/core/localization/language_provider.dart';
import 'package:archnova_3d/shared/widgets/app_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Sprint 10: the English UI is translated through a dictionary, so every
/// screen can switch to Arabic without touching its widgets.
void main() {
  const AppLocalizations arabic = AppLocalizations(AppLanguage.arabic);
  const AppLocalizations english = AppLocalizations(AppLanguage.english);

  group('translate', () {
    test('leaves English untouched', () {
      expect(english.translate('My Projects'), 'My Projects');
      expect(english.translate('Unknown label'), 'Unknown label');
    });

    test('matches fixed labels exactly', () {
      expect(arabic.translate('My Projects'), 'مشاريعي');
      expect(arabic.translate('Subscription'), 'الاشتراك');
      expect(arabic.translate('New Project'), 'مشروع جديد');
    });

    test('fills templates from the English source text', () {
      expect(arabic.translate('3 rooms'), '3 غرف');
      expect(arabic.translate('Bedroom 2'), 'غرفة نوم 2');
    });

    test('keeps numbers when several placeholders are used', () {
      expect(arabic.translate('12 × 8 m'), '12 × 8 م');
      expect(arabic.translate('96 m²'), '96 م²');
    });

    test('fills a measured gap into its template', () {
      // Regression: the sides editor once rendered the raw "Gap {0} m" key.
      expect(arabic.translate('Gap 3.20 m'), 'الفارق 3.20 م');
      expect(arabic.translate('1 kitchen'), 'مطبخ واحد');
      expect(arabic.translate('5 bedrooms'), '5 غرف نوم');
    });

    test('prefers the most specific template', () {
      expect(arabic.translate('2.8 m walls · 3 rooms'), 'جدران 2.8 م · 3 غرف');
      expect(
        arabic.translate(
          '0 rooms planned · 0 m² built · data source: mock repository',
        ),
        '0 غرفة مخططة · 0 م² مبني · مصدر البيانات: مستودع تجريبي',
      );
    });

    test('translates the values it fills into a template', () {
      expect(
        arabic.translate('20 × 30 m · perimeter 100 m'),
        '20 × 30 م · المحيط 100 م',
      );
    });

    test('falls back to English for unknown strings', () {
      expect(
        arabic.translate('A label nobody translated yet'),
        'A label nobody translated yet',
      );
      expect(arabic.translate(''), '');
    });

    test('every dictionary entry is non-empty Arabic text', () {
      for (final MapEntry<String, String> entry in kArabicStrings.entries) {
        expect(entry.key.trim(), isNotEmpty);
        expect(entry.value.trim(), isNotEmpty, reason: entry.key);
      }
    });
  });

  group('language', () {
    test('knows its locale, direction and toggle label', () {
      expect(AppLanguage.arabic.locale.languageCode, 'ar');
      expect(AppLanguage.arabic.direction, TextDirection.rtl);
      expect(AppLanguage.english.direction, TextDirection.ltr);
      expect(AppLanguage.arabic.toggledLabel, 'English');
      expect(AppLanguage.english.toggledLabel, 'العربية');
    });

    test('the toggle flips the provider state', () {
      final ProviderContainer container = ProviderContainer(
        overrides: [languageProvider.overrideWith(_FixedLanguage.new)],
      );
      addTearDown(container.dispose);

      expect(container.read(languageProvider), AppLanguage.english);
      container.read(languageProvider.notifier).toggle();
      expect(container.read(languageProvider), AppLanguage.arabic);
      container.read(languageProvider.notifier).set(AppLanguage.english);
      expect(container.read(languageProvider), AppLanguage.english);
    });
  });

  group('AppText', () {
    Widget harness(AppLanguage language, Widget child) {
      return MaterialApp(
        locale: language.locale,
        supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
        localizationsDelegates: const <LocalizationsDelegate<Object>>[
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(body: child),
      );
    }

    testWidgets('renders Arabic copy and flips the reading direction', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        harness(AppLanguage.arabic, const AppText('My Projects')),
      );
      // The delegate resolves asynchronously, so the labels land on a later
      // frame than the first one.
      await tester.pump();

      expect(find.text('مشاريعي'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('مشاريعي'))),
        TextDirection.rtl,
      );
    });

    testWidgets('renders the English source when the language is English', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        harness(AppLanguage.english, const AppText('My Projects')),
      );
      await tester.pump();

      expect(find.text('My Projects'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('My Projects'))),
        TextDirection.ltr,
      );
    });
  });
}

/// Provider override that starts in English regardless of the host locale.
class _FixedLanguage extends LanguageController {
  @override
  AppLanguage build() => AppLanguage.english;
}
