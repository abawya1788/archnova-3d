import 'package:material_ui/material_ui.dart' show immutable;

import '../../../design/domain/entities/room.dart';

/// One entry of the requested programme: "three bedrooms", "one kitchen".
///
/// [targetAreaSqm] is what the layout engine aims for; the generator may scale
/// it down when the land cannot carry the whole programme.
@immutable
class RoomRequirement {
  const RoomRequirement({
    required this.kind,
    required this.count,
    required this.targetAreaSqm,
    this.essential = true,
  });

  final RoomKind kind;
  final int count;
  final double targetAreaSqm;

  /// Essential rooms are the last to be dropped when the plot is too small.
  final bool essential;

  RoomRequirement copyWith({int? count, double? targetAreaSqm}) =>
      RoomRequirement(
        kind: kind,
        count: count ?? this.count,
        targetAreaSqm: targetAreaSqm ?? this.targetAreaSqm,
        essential: essential,
      );
}

/// What the user asked for, in numbers the layout engine can act on.
///
/// Built from free text by [DesignBrief.parse], which understands Arabic and
/// English and Arabic-Indic digits. When the prompt carries no room counts the
/// brief is inferred from the land area instead, so "make me a villa" still
/// produces something sensible.
@immutable
class DesignBrief {
  const DesignBrief({
    this.bedrooms = 0,
    this.bathrooms = 0,
    this.livingRooms = 1,
    this.kitchens = 1,
    this.offices = 0,
    this.garages = 0,
    this.storeys = 1,
    this.requestedLandAreaSqm,
    this.rawPrompt = '',
    this.isInferred = false,
    this.notes = const <String>[],
  });

  final int bedrooms;
  final int bathrooms;
  final int livingRooms;
  final int kitchens;
  final int offices;
  final int garages;
  final int storeys;

  /// Area mentioned in the prompt, when there was one. Compared against the
  /// saved land so a mismatch can be surfaced instead of silently ignored.
  final double? requestedLandAreaSqm;

  final String rawPrompt;

  /// True when the prompt carried no room counts and the programme was derived
  /// from the plot size.
  final bool isInferred;

  final List<String> notes;

  int get roomCount =>
      bedrooms + bathrooms + livingRooms + kitchens + offices + garages;

  /// The programme in drawing order: public rooms first, then private, then
  /// service and vehicle spaces. The generator relies on this order for a
  /// readable front-to-back plan.
  List<RoomRequirement> get requirements {
    final List<RoomRequirement> list = <RoomRequirement>[
      RoomRequirement(
        kind: RoomKind.living,
        count: livingRooms,
        targetAreaSqm: 22,
      ),
      RoomRequirement(
        kind: RoomKind.kitchen,
        count: kitchens,
        targetAreaSqm: 12,
      ),
      if (garages > 0)
        RoomRequirement(
          kind: RoomKind.garage,
          count: garages,
          targetAreaSqm: 18,
          essential: false,
        ),
      if (offices > 0)
        RoomRequirement(
          kind: RoomKind.office,
          count: offices,
          targetAreaSqm: 9,
          essential: false,
        ),
      if (bedrooms > 0)
        RoomRequirement(
          kind: RoomKind.bedroom,
          count: bedrooms,
          targetAreaSqm: 13,
        ),
      if (bathrooms > 0)
        RoomRequirement(
          kind: RoomKind.bathroom,
          count: bathrooms,
          targetAreaSqm: 5.5,
        ),
    ];
    return list
        .where((RoomRequirement requirement) => requirement.count > 0)
        .toList(growable: false);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'bedrooms': bedrooms,
        'bathrooms': bathrooms,
        'living_rooms': livingRooms,
        'kitchens': kitchens,
        'offices': offices,
        'garages': garages,
        'storeys': storeys,
        'requested_land_area_sqm': requestedLandAreaSqm,
        'prompt': rawPrompt,
        'inferred': isInferred,
        'notes': notes,
      };

  /// Human readable programme, used in the UI chips.
  String get summary {
    final List<String> parts = <String>[
      if (livingRooms > 0) _plural(livingRooms, 'living room', 'living rooms'),
      if (kitchens > 0) _plural(kitchens, 'kitchen', 'kitchens'),
      if (bedrooms > 0) _plural(bedrooms, 'bedroom', 'bedrooms'),
      if (bathrooms > 0) _plural(bathrooms, 'bathroom', 'bathrooms'),
      if (offices > 0) _plural(offices, 'office', 'offices'),
      if (garages > 0) _plural(garages, 'garage', 'garages'),
    ];
    return parts.join(' · ');
  }

  /// Reads a free-text request. Missing counts fall back to a programme sized
  /// for [landAreaSqm].
  ///
  /// The parser is deliberately forgiving: users write "فيلا 3 غرف نوم مع مطبخ
  /// وصالة" or "3 bed villa with kitchen, 2 baths", and both must work.
  factory DesignBrief.parse(String prompt, {required double landAreaSqm}) {
    final String text = _normalize(prompt);
    final List<String> notes = <String>[];

    final int? bedrooms =
        _countFor(text, _bedroomPattern) ?? _countFor(text, _bedroomFallback);
    final int? bathrooms = _countFor(text, _bathroomPattern);
    final int livingRooms = _presenceCount(text, _livingPattern);
    final int kitchens = _presenceCount(text, _kitchenPattern);
    final int offices = _presenceCount(text, _officePattern);
    final int garages = _presenceCount(text, _garagePattern);
    final int? storeys = _countFor(text, _storeyPattern);
    final double? requestedArea = _areaFor(text);

    final bool nothingParsed = bedrooms == null &&
        bathrooms == null &&
        livingRooms == 0 &&
        kitchens == 0 &&
        offices == 0 &&
        garages == 0;

    if (nothingParsed) {
      final DesignBrief inferred = DesignBrief.inferred(landAreaSqm);
      return inferred.copyWith(
        rawPrompt: prompt,
        requestedLandAreaSqm: requestedArea,
        notes: <String>[
          ...inferred.notes,
          'No room counts in the request, so the programme was sized for '
              '${landAreaSqm.toStringAsFixed(0)} m² of land.',
        ],
      );
    }

    final int resolvedBedrooms = bedrooms ?? 0;
    final int resolvedBathrooms = bathrooms ??
        (resolvedBedrooms == 0 ? 1 : (resolvedBedrooms / 2).ceil());

    if (resolvedBedrooms == 0) {
      notes.add('No bedrooms were mentioned; the plan is living space only.');
    }
    if (storeys != null && storeys > 1) {
      notes.add('Only the ground floor is generated for now; the rest of the '
          '$storeys-storey brief is kept for a later pass.');
    }
    if (requestedArea != null &&
        landAreaSqm > 0 &&
        (requestedArea - landAreaSqm).abs() / landAreaSqm > 0.15) {
      notes.add('The request mentions '
          '${requestedArea.toStringAsFixed(0)} m² but the saved land is '
          '${landAreaSqm.toStringAsFixed(0)} m²; the saved boundary wins.');
    }

    return DesignBrief(
      bedrooms: resolvedBedrooms,
      bathrooms: resolvedBathrooms,
      livingRooms: livingRooms == 0 ? 1 : livingRooms,
      kitchens: kitchens == 0 ? 1 : kitchens,
      offices: offices,
      garages: garages,
      storeys: storeys ?? 1,
      requestedLandAreaSqm: requestedArea,
      rawPrompt: prompt,
      notes: notes,
    );
  }

  /// Programme implied by the plot size, used when the prompt has no counts.
  factory DesignBrief.inferred(double landAreaSqm) {
    final int bedrooms = landAreaSqm < 150
        ? 1
        : landAreaSqm < 250
            ? 2
            : landAreaSqm < 400
                ? 3
                : landAreaSqm < 700
                    ? 4
                    : 5;
    return DesignBrief(
      bedrooms: bedrooms,
      bathrooms: bedrooms <= 1 ? 1 : (bedrooms / 2).ceil(),
      livingRooms: 1,
      kitchens: 1,
      garages: landAreaSqm >= 250 ? 1 : 0,
      isInferred: true,
      notes: <String>[
        'Programme inferred from a ${landAreaSqm.toStringAsFixed(0)} m² plot.',
      ],
    );
  }

  DesignBrief copyWith({
    int? bedrooms,
    int? bathrooms,
    int? livingRooms,
    int? kitchens,
    int? offices,
    int? garages,
    int? storeys,
    double? requestedLandAreaSqm,
    String? rawPrompt,
    bool? isInferred,
    List<String>? notes,
  }) =>
      DesignBrief(
        bedrooms: bedrooms ?? this.bedrooms,
        bathrooms: bathrooms ?? this.bathrooms,
        livingRooms: livingRooms ?? this.livingRooms,
        kitchens: kitchens ?? this.kitchens,
        offices: offices ?? this.offices,
        garages: garages ?? this.garages,
        storeys: storeys ?? this.storeys,
        requestedLandAreaSqm:
            requestedLandAreaSqm ?? this.requestedLandAreaSqm,
        rawPrompt: rawPrompt ?? this.rawPrompt,
        isInferred: isInferred ?? this.isInferred,
        notes: notes ?? this.notes,
      );
}

const Map<String, String> _digitMap = <String, String>{
  '٠': '0', '١': '1', '٢': '2', '٣': '3', '٤': '4',
  '٥': '5', '٦': '6', '٧': '7', '٨': '8', '٩': '9',
  '۰': '0', '۱': '1', '۲': '2', '۳': '3', '۴': '4',
  '۵': '5', '۶': '6', '۷': '7', '۸': '8', '۹': '9',
  '٫': '.', ',': ' ',
};

/// Arabic-Indic digits and diacritics are folded away so one regex set covers
/// every way a user can type a number.
String _normalize(String input) {
  final StringBuffer buffer = StringBuffer();
  for (final int rune in input.runes) {
    final String char = String.fromCharCode(rune);
    buffer.write(_digitMap[char] ?? char);
  }
  return buffer
      .toString()
      .replaceAll(RegExp(r'[\u064B-\u0652\u0670]'), '')
      .replaceAll('\u0640', '')
      .toLowerCase();
}

final RegExp _bedroomPattern = RegExp(
  r'(\d+)\s*(?:غرف\s*(?:ة)?\s*(?:نوم|ضيوف|ضيافة)|bed\s*-?\s*rooms?|bedrooms?|br\b)',
);
final RegExp _bedroomFallback = RegExp(r'(\d+)\s*(?:غرف|غرفة|غرفه)\b');
final RegExp _bathroomPattern = RegExp(
  r'(\d+)\s*(?:حمامات?|دورات?\s*مياه|bath\s*-?\s*rooms?|bathrooms?|wc\b)',
);
final RegExp _livingPattern = RegExp(
  r'صاله|صالون|صالة|معيشه|معيشة|living|lounge|salon',
);
final RegExp _kitchenPattern = RegExp(r'مطبخ|مطابخ|kitchen');
final RegExp _officePattern = RegExp(r'مكتب|مكاتب|office|study');
final RegExp _garagePattern = RegExp(r'جراج|كراج|مرآب|مراب|garage|carport|parking');
final RegExp _storeyPattern = RegExp(
  r'(\d+)\s*(?:طوابق|طابق|ادوار|أدوار|دور\b|floors?|storeys?|stories)',
);
final RegExp _areaPattern = RegExp(
  r'(\d+(?:\.\d+)?)\s*(?:م2|م²|متر\s*مربع|متر|sqm|sq\.?\s*m|m2|m²)',
);

/// Number in front of one of the noun patterns, or `null` when absent.
int? _countFor(String text, RegExp pattern) {
  final RegExpMatch? match = pattern.firstMatch(text);
  if (match == null) return null;
  if (match.groupCount < 1) return 1;
  final int? value = int.tryParse(match.group(1) ?? '');
  if (value == null || value <= 0) return null;
  return value > 20 ? 20 : value; // keeps "2024" from reading as a count
}

/// 0/1 for things the user only needs to mention once (kitchen, garden...).
int _presenceCount(String text, RegExp pattern) {
  final RegExpMatch? match = pattern.firstMatch(text);
  if (match == null) return 0;
  return _countFor(text, pattern) ?? 1;
}

double? _areaFor(String text) {
  final RegExpMatch? match = _areaPattern.firstMatch(text);
  if (match == null) return null;
  final double? value = double.tryParse(match.group(1) ?? '');
  if (value == null || value <= 0) return null;
  return value;
}

String _plural(int count, String single, String many) =>
    count == 1 ? '1 $single' : '$count $many';
