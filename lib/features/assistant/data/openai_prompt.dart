import 'dart:convert';

import '../../design/domain/building_rules.dart';
import '../domain/entities/layout_request.dart';

/// Prompt text for the layout model.
///
/// Kept in one place, and inside the data layer, so tightening the contract with
/// the model never means touching the UI or the domain.
class OpenAiPrompt {
  const OpenAiPrompt._();

  static const String system = '''
You are a residential architect. You turn a short brief into a single-storey
floor plan placed inside an existing land boundary.

Answer with JSON only, no prose, exactly in this shape:
{
  "rooms": [
    {"name": "Living", "kind": "living", "x": 0.5, "y": 0.5,
     "width": 5.0, "height": 4.0,
     "openings": [{"kind": "door", "side": "south", "offset": 1.8, "width": 0.9},
                  {"kind": "window", "side": "north", "offset": 2.0, "width": 1.8}]}
  ],
  "zones": [{"kind": "garden", "x": 0.5, "y": 8.0, "width": 4.0, "height": 3.0}],
  "notes": ["one sentence per design decision"]
}

Rules that are checked by the app and must be respected:
- kind is one of: living, bedroom, kitchen, bathroom, office, garage.
- zone kind is one of: entrance, garden, driveway, path.
- side is one of: north, east, south, west. north is the smallest y.
- Coordinates are metres from the top-left of the land, y grows downwards.
- Rooms are axis-aligned rectangles and must not overlap each other.
- Keep at least 0.5 m from the land boundary on every side.
- The building footprint must stay under 60% of the land area.
- Minimum room side 1.5 m, minimum room area 4 m2, at most 12 rooms.
- Doors are 0.7-2.4 m wide, windows 0.4-4.0 m wide, and an opening must not
  overlap another opening on the same wall.
- Every room needs at least one door. Prefer windows on outside walls.
''';

  /// User message: the brief as JSON plus the plot geometry the model must fit
  /// into.
  static String userMessage(LayoutRequest request) {
    final List<List<double>> corners = request.land.corners
        .map((point) => <double>[
              double.parse(point.x.toStringAsFixed(2)),
              double.parse(point.y.toStringAsFixed(2)),
            ])
        .toList(growable: false);

    final Map<String, dynamic> payload = <String, dynamic>{
      'project': request.projectName,
      'land': <String, dynamic>{
        'area_sqm': double.parse(request.land.areaSqm.toStringAsFixed(1)),
        'width_m': request.land.widthMeters,
        'length_m': request.land.lengthMeters,
        'boundary_corners': corners,
      },
      'brief': request.brief.toJson(),
      'user_request': request.brief.rawPrompt,
      'material_tier': request.tier.name,
    };

    return 'Design this home:\n${jsonEncode(payload)}';
  }

  /// Convenience wrapper: the full `messages` array for the Chat Completions
  /// endpoint.
  static List<Map<String, String>> messages(LayoutRequest request) =>
      <Map<String, String>>[
        <String, String>{'role': 'system', 'content': system},
        <String, String>{'role': 'user', 'content': userMessage(request)},
      ];

  /// Human readable reason for a rejected plan, used in the proposal notes.
  static String describeViolations(List<RuleViolation> violations) {
    final List<RuleViolation> errors = BuildingRules.errorsOf(violations);
    if (errors.isEmpty) return '';
    return errors.map((RuleViolation v) => v.message).join(' ');
  }
}
