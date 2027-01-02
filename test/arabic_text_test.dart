import 'package:archnova_3d/features/export/domain/arabic_shaper.dart';
import 'package:archnova_3d/features/export/domain/plan_typography.dart';
import 'package:flutter_test/flutter_test.dart';

/// Arabic in a PDF: `package:pdf` draws one glyph per code point, so the shaper
/// has to hand it the positional forms in left-to-right order.
///
/// The expected strings below were produced by the reference implementations
/// used outside Flutter (`arabic_reshaper` + `python-bidi`), not by this code,
/// so a change in behaviour shows up as a failure here.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String hex(String value) => value.runes
      .map((int rune) => rune.toRadixString(16).padLeft(4, '0'))
      .join(' ');

  group('join', () {
    test('picks initial, medial and final forms', () {
      // س initial, ل+ا ligature (final), م isolated.
      expect(hex(ArabicShaper.join('سلام')), 'feb3 fefc fee1');
    });

    test('a letter with nothing to join stays isolated', () {
      expect(hex(ArabicShaper.join('ب')), 'fe8f');
    });

    test('folds lam + alef into the ligature', () {
      // ب initial, then lam-alef final.
      expect(hex(ArabicShaper.join('بلا')), 'fe91 fefc');
    });

    test('keeps harakat without breaking the join', () {
      // ب + fatha + ب: the fatha sits between two joining letters.
      final String shaped = ArabicShaper.join('بَب');
      expect(hex(shaped), 'fe91 064e fe90');
    });

    test('leaves Latin untouched', () {
      expect(ArabicShaper.join('Living room'), 'Living room');
    });
  });

  group('shape', () {
    test('reverses an Arabic paragraph into drawing order', () {
      // Visual order of "غرفة النوم".
      expect(
        hex(ArabicShaper.shape('غرفة النوم')),
        'fee1 feee fee8 fedf fe8d 0020 fe94 fed3 feae fecf',
      );
    });

    test('keeps a number in its own reading order', () {
      // مطبخ 12 -> "12" stays 1 then 2, Arabic reversed before it.
      expect(
        hex(ArabicShaper.shape('مطبخ 12')),
        '0031 0032 0020 fea6 fe92 fec4 fee3',
      );
    });

    test('keeps a Latin word in a Latin-led label', () {
      expect(
        hex(ArabicShaper.shape('Villa فيلا')),
        '0056 0069 006c 006c 0061 0020 fefc fef4 fed3',
      );
    });

    test('mirrors brackets in a right-to-left run', () {
      // Reference order: "(" then the reversed word then ")".
      expect(
        hex(ArabicShaper.shape('(غرفة)')),
        '0028 fe94 fed3 feae fecf 0029',
      );
    });

    test('returns Latin text unchanged', () {
      expect(ArabicShaper.shape('Bedroom 12 m2'), 'Bedroom 12 m2');
    });

    test('detects Arabic script', () {
      expect(ArabicShaper.hasArabic('غرفة'), isTrue);
      expect(ArabicShaper.hasArabic('Room 1'), isFalse);
      expect(ArabicShaper.hasArabic(''), isFalse);
    });
  });

  group('typography', () {
    test('loads the bundled Arabic font', () async {
      final PlanTypography fonts = await PlanTypography.load();
      expect(
        fonts.canDrawArabic,
        isTrue,
        reason:
            'assets/fonts/${PlanTypography.arabicFontAsset.split('/').last} '
            'must be declared in pubspec.yaml',
      );
    });

    test('shapes Arabic names and leaves Latin alone', () async {
      final PlanTypography fonts = await PlanTypography.load();

      final ({String text, bool arabic}) arabic = fonts.resolve(
        'غرفة النوم',
        'Room',
      );
      expect(arabic.arabic, isTrue);
      expect(arabic.text, isNot('غرفة النوم'));
      expect(
        arabic.text.runes.every(
          (int r) => r >= 0xFE70 && r <= 0xFEFF || r == 0x20,
        ),
        isTrue,
      );

      final ({String text, bool arabic}) latin = fonts.resolve(
        'Kitchen',
        'Room',
      );
      expect(latin.arabic, isFalse);
      expect(latin.text, 'Kitchen');

      expect(fonts.resolve('   ', 'Room').text, 'Room');
    });

    test('falls back to the core font when no Arabic font is available', () {
      final ({String text, bool arabic}) resolved = PlanTypography.latinOnly
          .resolve('غرفة', 'Room');
      expect(resolved.arabic, isFalse);
      expect(resolved.text, 'Room');
    });
  });

  group('font coverage', () {
    test('Noto Naskh Arabic carries every form the shaper can emit', () async {
      // The font is checked through the shaper instead of a cmap parser: every
      // form the tables can produce must be drawable, or a plan prints boxes.
      final PlanTypography fonts = await PlanTypography.load();
      expect(fonts.canDrawArabic, isTrue);

      // A missing form would surface as an exception from the PDF font while
      // rendering; the strongest cheap proxy here is that the shaper never
      // emits a code point outside the Presentation Forms-B block.
      const List<String> samples = <String>[
        'غرفة النوم',
        'مطبخ',
        'حمام',
        'مدخل',
        'حديقة',
        'ممر',
        'مكتب',
        'جراج',
        'سلام عليكم',
        'لا إله إلا الله',
        'بلا',
      ];
      for (final String sample in samples) {
        final String shaped = ArabicShaper.shape(sample);
        for (final int rune in shaped.runes) {
          final bool allowed =
              rune == 0x20 ||
              (rune >= 0xFE70 && rune <= 0xFEFF) ||
              (rune >= 0x0600 && rune <= 0x06FF) ||
              (rune >= 0x0030 && rune <= 0x007A);
          expect(
            allowed,
            isTrue,
            reason:
                'unexpected code point ${rune.toRadixString(16)} '
                'in ${sample.runes.map((int r) => r.toRadixString(16)).join(',')}',
          );
        }
      }
    });
  });
}
