import '../../design/domain/entities/floor_plan.dart';
import '../../design/domain/entities/room.dart';
import '../../design/domain/entities/site_zone.dart';
import 'failures/assistant_failure.dart';

/// Parsed model output: the plan plus the model's own commentary.
class ParsedLayout {
  const ParsedLayout({required this.plan, this.notes = const <String>[]});

  final FloorPlan plan;
  final List<String> notes;
}

/// Reads the JSON a language model returns into domain objects.
///
/// Kept separate from the HTTP client so the contract with the model is
/// unit-testable without a network, and so a stricter prompt later means
/// touching one file.
class PlanPayloadParser {
  const PlanPayloadParser._();

  /// Accepts the documented shape:
  ///
  /// ```json
  /// {
  ///   "rooms": [
  ///     {"name": "Living", "kind": "living",
  ///      "x": 0.5, "y": 0.5, "width": 5, "height": 4,
  ///      "openings": [{"kind": "door", "side": "south",
  ///                    "offset": 1.5, "width": 0.9}]}
  ///   ],
  ///   "zones": [{"kind": "garden", "x": 0, "y": 6, "width": 4, "height": 3}],
  ///   "notes": ["Kept the kitchen next to the entrance."]
  /// }
  /// ```
  ///
  /// Anything malformed is skipped rather than thrown, so one bad room does not
  /// waste a whole generation. Throws [AssistantFailure] only when nothing
  /// usable is left.
  static ParsedLayout parse(Object? payload) {
    if (payload is! Map) {
      throw const AssistantFailure(
        'The assistant did not return a floor plan.',
        code: 'bad_response',
      );
    }

    final List<Room> rooms = <Room>[];
    final List<SiteZone> zones = <SiteZone>[];
    final List<String> notes = <String>[];

    final Object? rawNotes = payload['notes'];
    if (rawNotes is List) {
      for (final Object? note in rawNotes) {
        if (note is String && note.trim().isNotEmpty) {
          notes.add(note.trim());
        }
      }
    }

    final Object? rawRooms = payload['rooms'];
    if (rawRooms is List) {
      int index = 0;
      for (final Object? element in rawRooms) {
        if (element is! Map) continue;
        final Room? room = _room(element, index);
        if (room == null) continue;
        rooms.add(room);
        index++;
      }
    }

    final Object? rawZones = payload['zones'];
    if (rawZones is List) {
      int index = 0;
      for (final Object? element in rawZones) {
        if (element is! Map) continue;
        final SiteZone? zone = _zone(element, index);
        if (zone == null) continue;
        zones.add(zone);
        index++;
      }
    }

    if (rooms.isEmpty) {
      throw const AssistantFailure(
        'The assistant returned no usable rooms.',
        code: 'bad_response',
      );
    }

    return ParsedLayout(
      plan: FloorPlan(rooms: rooms, zones: zones),
      notes: notes,
    );
  }

  static Room? _room(Map<dynamic, dynamic> json, int index) {
    final double width = _number(json['width']);
    final double height = _number(json['height']);
    if (width <= 0 || height <= 0) return null;

    return Room(
      id: 'ai_r${json['id'] ?? index}',
      name: _string(json['name']) ?? RoomKind.fromDb(json['kind']).label,
      kind: _kind(json['kind']),
      x: _number(json['x']),
      y: _number(json['y']),
      width: width,
      height: height,
      openings: _openings(json['openings'], index),
      wallThicknessM: _number(
        json['wall_thickness'],
        fallback: BuildingDefaults.wallThicknessM,
      ),
    );
  }

  static SiteZone? _zone(Map<dynamic, dynamic> json, int index) {
    final double width = _number(json['width']);
    final double height = _number(json['height']);
    if (width <= 0 || height <= 0) return null;
    return SiteZone(
      id: 'ai_z${json['id'] ?? index}',
      kind: SiteZoneKind.fromDb(json['kind']),
      x: _number(json['x']),
      y: _number(json['y']),
      width: width,
      height: height,
    );
  }

  static List<RoomOpening> _openings(Object? raw, int roomIndex) {
    if (raw is! List) return const <RoomOpening>[];
    final List<RoomOpening> openings = <RoomOpening>[];
    int index = 0;
    for (final Object? element in raw) {
      if (element is! Map) continue;
      final double width = _number(element['width']);
      if (width <= 0) continue;
      openings.add(
        RoomOpening(
          id: 'ai_o${roomIndex}_$index',
          kind: OpeningKind.fromDb(element['kind']),
          side: WallSide.fromDb(element['side']),
          offset: _number(element['offset']),
          width: width,
          sillHeight: _number(element['sill_height']),
        ),
      );
      index++;
    }
    return openings;
  }

  /// Models like to answer with synonyms; map them onto the enum we store.
  static RoomKind _kind(Object? value) {
    final String raw = (value ?? '').toString().toLowerCase().trim();
    const Map<String, RoomKind> aliases = <String, RoomKind>{
      'bed': RoomKind.bedroom,
      'master bedroom': RoomKind.bedroom,
      'bedroom': RoomKind.bedroom,
      'living room': RoomKind.living,
      'lounge': RoomKind.living,
      'salon': RoomKind.living,
      'family': RoomKind.living,
      'bath': RoomKind.bathroom,
      'wc': RoomKind.bathroom,
      'toilet': RoomKind.bathroom,
      'dining': RoomKind.kitchen,
      'study': RoomKind.office,
      'carport': RoomKind.garage,
      'parking': RoomKind.garage,
    };
    return aliases[raw] ?? RoomKind.fromDb(raw);
  }

  static String? _string(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }

  static double _number(Object? value, {double fallback = 0}) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? fallback;
    return fallback;
  }
}
