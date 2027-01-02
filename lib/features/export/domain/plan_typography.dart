import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'arabic_shaper.dart';

/// The fonts a plan sheet draws with, and the text it is allowed to draw.
///
/// Latin text keeps using the built-in PDF core font: it needs no embedding and
/// keeps the file small. Arabic needs a real font with the Presentation
/// Forms-B glyphs plus shaping, so [PlanTypography] embeds Noto Naskh Arabic
/// when it can and falls back to the old behaviour when it cannot — a plan
/// still prints even if the asset is missing.
class PlanTypography {
  const PlanTypography({this.arabicFont});

  /// Only the core font: Arabic names degrade to their English fallback.
  static const PlanTypography latinOnly = PlanTypography();

  static const String arabicFontAsset =
      'assets/fonts/NotoNaskhArabic-Regular.ttf';

  final pw.Font? arabicFont;

  bool get canDrawArabic => arabicFont != null;

  /// Loads the bundled Arabic font. Never throws: a broken or missing asset
  /// must not stop an export.
  static Future<PlanTypography> load() async {
    try {
      final ByteData data = await rootBundle.load(arabicFontAsset);
      return PlanTypography(arabicFont: pw.Font.ttf(data));
    } on Object {
      return latinOnly;
    }
  }

  /// The string to draw for [value], and whether it needs the Arabic font.
  ///
  /// Latin names lose characters the core font cannot draw; Arabic names are
  /// shaped into positional forms and reordered for left-to-right drawing.
  ({String text, bool arabic}) resolve(String value, String fallback) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty) return (text: fallback, arabic: false);

    if (canDrawArabic && ArabicShaper.hasArabic(trimmed)) {
      return (text: ArabicShaper.shape(trimmed), arabic: true);
    }
    return (text: printable(trimmed, fallback), arabic: false);
  }

  /// A text widget that picks the right font by itself.
  ///
  /// Arabic runs right to left, so the paragraph is aligned to the right edge
  /// by default; Latin keeps the caller's alignment.
  pw.Widget text(
    String value, {
    required String fallback,
    double size = 8,
    PdfColor? color,
    bool bold = false,
    int? maxLines,
    pw.TextAlign? align,
  }) {
    final ({String text, bool arabic}) resolved = resolve(value, fallback);
    return pw.Text(
      resolved.text,
      style: pw.TextStyle(
        fontSize: size,
        color: color,
        font: resolved.arabic ? arabicFont : null,
        fontWeight: !resolved.arabic && bold ? pw.FontWeight.bold : null,
      ),
      maxLines: maxLines,
      textAlign: align ?? (resolved.arabic ? pw.TextAlign.right : null),
    );
  }

  /// Core-font safe text: ASCII, Latin-1 and the euro sign.
  static String printable(String value, String fallback) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty) return fallback;

    final StringBuffer out = StringBuffer();
    for (final int rune in trimmed.runes) {
      final bool drawable =
          rune == 0x20 ||
          (rune >= 0x21 && rune <= 0x7E) ||
          (rune >= 0xA1 && rune <= 0xFF) ||
          rune == 0x20AC;
      if (drawable) out.writeCharCode(rune);
    }
    final String cleaned = out.toString().trim();
    return cleaned.isEmpty ? fallback : cleaned;
  }
}
