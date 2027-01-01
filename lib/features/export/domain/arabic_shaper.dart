/// Turns logical Arabic text into the visual string a PDF can draw.
///
/// `package:pdf` draws one glyph per code point: it has no HarfBuzz, so Arabic
/// arrives as disconnected letters in the wrong order. Two steps fix that:
///
/// 1. [join] replaces each letter with the positional form the font ships in
///    the Arabic Presentation Forms-B block (initial/medial/final/isolated) and
///    folds lam + alef into their ligature.
/// 2. [reorder] flips the result into left-to-right drawing order, keeping
///    embedded Latin words and numbers in their own reading order.
///
/// The font must actually contain those forms; `NotoNaskhArabic-Regular.ttf`
/// does. [missingForms] reports code points the font would have to draw.
class ArabicShaper {
  const ArabicShaper._();

  static const int _lam = 0x0644;
  static const int _tatweel = 0x0640;

  /// Isolated, final, initial, medial — in that order, the order the Unicode
  /// chart lists them. Letters that only join to the right carry two forms,
  /// non-joining letters one.
  static const Map<int, List<int>> _forms = <int, List<int>>{
    0x0621: <int>[0xFE80], // hamza
    0x0622: <int>[0xFE81, 0xFE82], // alef with madda
    0x0623: <int>[0xFE83, 0xFE84], // alef with hamza above
    0x0624: <int>[0xFE85, 0xFE86], // waw with hamza
    0x0625: <int>[0xFE87, 0xFE88], // alef with hamza below
    0x0626: <int>[0xFE89, 0xFE8A, 0xFE8B, 0xFE8C], // yeh with hamza
    0x0627: <int>[0xFE8D, 0xFE8E], // alef
    0x0628: <int>[0xFE8F, 0xFE90, 0xFE91, 0xFE92], // beh
    0x0629: <int>[0xFE93, 0xFE94], // teh marbuta
    0x062A: <int>[0xFE95, 0xFE96, 0xFE97, 0xFE98], // teh
    0x062B: <int>[0xFE99, 0xFE9A, 0xFE9B, 0xFE9C], // theh
    0x062C: <int>[0xFE9D, 0xFE9E, 0xFE9F, 0xFEA0], // jeem
    0x062D: <int>[0xFEA1, 0xFEA2, 0xFEA3, 0xFEA4], // hah
    0x062E: <int>[0xFEA5, 0xFEA6, 0xFEA7, 0xFEA8], // khah
    0x062F: <int>[0xFEA9, 0xFEAA], // dal
    0x0630: <int>[0xFEAB, 0xFEAC], // thal
    0x0631: <int>[0xFEAD, 0xFEAE], // reh
    0x0632: <int>[0xFEAF, 0xFEB0], // zain
    0x0633: <int>[0xFEB1, 0xFEB2, 0xFEB3, 0xFEB4], // seen
    0x0634: <int>[0xFEB5, 0xFEB6, 0xFEB7, 0xFEB8], // sheen
    0x0635: <int>[0xFEB9, 0xFEBA, 0xFEBB, 0xFEBC], // sad
    0x0636: <int>[0xFEBD, 0xFEBE, 0xFEBF, 0xFEC0], // dad
    0x0637: <int>[0xFEC1, 0xFEC2, 0xFEC3, 0xFEC4], // tah
    0x0638: <int>[0xFEC5, 0xFEC6, 0xFEC7, 0xFEC8], // zah
    0x0639: <int>[0xFEC9, 0xFECA, 0xFECB, 0xFECC], // ain
    0x063A: <int>[0xFECD, 0xFECE, 0xFECF, 0xFED0], // ghain
    0x0641: <int>[0xFED1, 0xFED2, 0xFED3, 0xFED4], // feh
    0x0642: <int>[0xFED5, 0xFED6, 0xFED7, 0xFED8], // qaf
    0x0643: <int>[0xFED9, 0xFEDA, 0xFEDB, 0xFEDC], // kaf
    0x0644: <int>[0xFEDD, 0xFEDE, 0xFEDF, 0xFEE0], // lam
    0x0645: <int>[0xFEE1, 0xFEE2, 0xFEE3, 0xFEE4], // meem
    0x0646: <int>[0xFEE5, 0xFEE6, 0xFEE7, 0xFEE8], // noon
    0x0647: <int>[0xFEE9, 0xFEEA, 0xFEEB, 0xFEEC], // heh
    0x0648: <int>[0xFEED, 0xFEEE], // waw
    0x0649: <int>[0xFEEF, 0xFEF0], // alef maksura
    0x064A: <int>[0xFEF1, 0xFEF2, 0xFEF3, 0xFEF4], // yeh
    0x0671: <int>[0xFB50, 0xFB51], // alef wasla
    0x0679: <int>[0xFB66, 0xFB67, 0xFB68, 0xFB69], // tteh
    0x067E: <int>[0xFB56, 0xFB57, 0xFB58, 0xFB59], // peh
    0x0686: <int>[0xFB7A, 0xFB7B, 0xFB7C, 0xFB7D], // tcheh
    0x0688: <int>[0xFB88, 0xFB89], // ddal
    0x0691: <int>[0xFB8C, 0xFB8D], // rreh
    0x0698: <int>[0xFB8A, 0xFB8B], // jeh
    0x06A9: <int>[0xFB8E, 0xFB8F, 0xFB90, 0xFB91], // keheh
    0x06AF: <int>[0xFB92, 0xFB93, 0xFB94, 0xFB95], // gaf
    0x06BA: <int>[0xFB9E, 0xFB9F], // noon ghunna
    0x06BE: <int>[0xFBAA, 0xFBAB, 0xFBAC, 0xFBAD], // heh doachashmee
    0x06C1: <int>[0xFBA6, 0xFBA7, 0xFBA8, 0xFBA9], // heh goal
    0x06CC: <int>[0xFBFC, 0xFBFD, 0xFBFE, 0xFBFF], // farsi yeh
    0x06D2: <int>[0xFBAE, 0xFBAF], // yeh barree
  };

  /// Lam followed by one of these alefs is one glyph, not two letters.
  static const Map<int, List<int>> _lamAlef = <int, List<int>>{
    0x0622: <int>[0xFEF5, 0xFEF6],
    0x0623: <int>[0xFEF7, 0xFEF8],
    0x0625: <int>[0xFEF9, 0xFEFA],
    0x0627: <int>[0xFEFB, 0xFEFC],
  };

  /// Harakat and Quranic marks: they sit on a letter without breaking the
  /// join between the letters on either side.
  static const Set<int> _marks = <int>{
    0x064B, 0x064C, 0x064D, 0x064E, 0x064F, 0x0650, 0x0651, 0x0652, //
    0x0653, 0x0654, 0x0655, 0x0656, 0x0657, 0x0658, 0x0670,
  };

  static final Map<int, int> _mirrors = <int, int>{
    0x0028: 0x0029, // ( )
    0x0029: 0x0028,
    0x005B: 0x005D, // [ ]
    0x005D: 0x005B,
    0x007B: 0x007D, // { }
    0x007D: 0x007B,
    0x003C: 0x003E, // < >
    0x003E: 0x003C,
    0x00AB: 0x00BB, // « »
    0x00BB: 0x00AB,
  };

  /// True when [value] holds at least one letter the shaper can joint.
  static bool hasArabic(String value) {
    for (final int rune in value.runes) {
      if (_forms.containsKey(rune) || _lamAlef.containsKey(rune)) return true;
      if (rune >= 0x0600 && rune <= 0x06FF) return true;
    }
    return false;
  }

  /// Logical Arabic text to the visual, left-to-right drawing order.
  static String shape(String value) {
    if (value.isEmpty) return value;
    if (!hasArabic(value)) return value;
    return reorder(join(value));
  }

  /// Step 1: contextual forms, ligatures, logical order preserved.
  static String join(String value) {
    final List<int> runes = value.runes.toList(growable: false);
    final List<int> out = <int>[];

    for (int i = 0; i < runes.length; i++) {
      final int rune = runes[i];

      if (_marks.contains(rune)) {
        out.add(rune);
        continue;
      }

      final List<int>? forms = _forms[rune];
      if (forms == null) {
        out.add(rune);
        continue;
      }

      final bool joinsPrevious =
          _previousLetter(runes, i) != null &&
              _joinsForward(_previousLetter(runes, i)!);

      if (rune == _lam) {
        final int? next = _nextLetter(runes, i);
        final List<int>? ligature = next == null ? null : _lamAlef[next];
        if (ligature != null) {
          out.add(joinsPrevious ? ligature[1] : ligature[0]);
          // The alef is part of the ligature; its marks still belong to the
          // text, so skip only the alef itself.
          i = _indexOfNextLetter(runes, i);
          continue;
        }
      }

      final int? next = _nextLetter(runes, i);
      final bool joinsNext = next != null && _joinsBackward(next);

      final int form;
      if (joinsPrevious && joinsNext && forms.length == 4) {
        form = forms[3]; // medial
      } else if (joinsPrevious) {
        form = forms[1]; // final
      } else if (joinsNext && forms.length == 4) {
        form = forms[2]; // initial
      } else {
        form = forms[0]; // isolated
      }
      out.add(form);
    }

    return String.fromCharCodes(out);
  }

  /// Step 2: right-to-left text into left-to-right drawing order.
  ///
  /// A full bidi implementation is out of scope; this handles what the plan
  /// sheet needs — Arabic paragraphs with Latin names, numbers and units mixed
  /// in — by flipping the run order and keeping Latin runs intact.
  static String reorder(String value) {
    final List<int> runes = value.runes.toList(growable: false);
    if (runes.isEmpty) return value;

    int base = 0;
    for (final int rune in runes) {
      final int strong = _strength(rune);
      if (strong != 0) {
        base = strong;
        break;
      }
    }
    final List<int> kinds = <int>[
      for (final int rune in runes)
        _strength(rune) == 0 ? base : _strength(rune),
    ];
    if (!kinds.contains(_rtl)) return value;

    final List<List<int>> runs = <List<int>>[];
    final List<int> runKinds = <int>[];
    for (int i = 0; i < runes.length; i++) {
      if (runs.isEmpty || runKinds.last != kinds[i]) {
        runs.add(<int>[]);
        runKinds.add(kinds[i]);
      }
      runs.last.add(runes[i]);
    }

    // A right-to-left paragraph is drawn from its last run to its first; a
    // left-to-right one keeps its run order. Either way an Arabic run inside it
    // is reversed, because the page is drawn left to right.
    final List<int> out = <int>[];
    final Iterable<int> order = base == _rtl
        ? List<int>.generate(runs.length, (int i) => runs.length - 1 - i)
        : List<int>.generate(runs.length, (int i) => i);
    for (final int i in order) {
      if (runKinds[i] == _rtl) {
        for (final int rune in runs[i].reversed) {
          out.add(_mirrors[rune] ?? rune);
        }
      } else {
        out.addAll(runs[i]);
      }
    }
    return String.fromCharCodes(out);
  }

  /// Presentation forms the shaper would need that [hasGlyph] does not know.
  ///
  /// Lets a test prove the bundled font covers every form the tables above can
  /// produce, instead of discovering a blank box in a printed plan.
  static Set<int> missingForms(bool Function(int codePoint) hasGlyph) {
    final Set<int> required = <int>{};
    for (final List<int> forms in _forms.values) {
      required.addAll(forms);
    }
    for (final List<int> forms in _lamAlef.values) {
      required.addAll(forms);
    }
    return required.where((int code) => !hasGlyph(code)).toSet();
  }

  // --- helpers ------------------------------------------------------------

  static const int _rtl = 1;
  static const int _ltr = 2;

  static bool _joinsForward(int rune) =>
      rune == _tatweel || (_forms[rune]?.length ?? 0) == 4;

  static bool _joinsBackward(int rune) =>
      rune == _tatweel || (_forms[rune]?.length ?? 0) >= 2;

  static int? _previousLetter(List<int> runes, int index) {
    for (int i = index - 1; i >= 0; i--) {
      if (!_marks.contains(runes[i])) return runes[i];
    }
    return null;
  }

  static int? _nextLetter(List<int> runes, int index) {
    final int next = _indexOfNextLetter(runes, index);
    return next < 0 ? null : runes[next];
  }

  static int _indexOfNextLetter(List<int> runes, int index) {
    for (int i = index + 1; i < runes.length; i++) {
      if (!_marks.contains(runes[i])) return i;
    }
    return -1;
  }

  static int _strength(int rune) {
    if ((rune >= 0x0600 && rune <= 0x06FF) ||
        (rune >= 0x0750 && rune <= 0x077F) ||
        (rune >= 0x08A0 && rune <= 0x08FF) ||
        (rune >= 0xFB50 && rune <= 0xFDFF) ||
        (rune >= 0xFE70 && rune <= 0xFEFF)) {
      return _rtl;
    }
    if ((rune >= 0x0030 && rune <= 0x0039) ||
        (rune >= 0x0041 && rune <= 0x005A) ||
        (rune >= 0x0061 && rune <= 0x007A) ||
        (rune >= 0x00C0 && rune <= 0x024F)) {
      return _ltr;
    }
    return 0;
  }
}
