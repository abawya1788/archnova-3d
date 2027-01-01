import 'package:material_ui/material_ui.dart' show immutable;

import 'room.dart';
import 'site_zone.dart';

/// The set of rooms drawn on top of a saved land boundary.
///
/// Persisted as a `jsonb` array on the project row and validated by
/// [BuildingRules] before it is saved, so the database only ever stores plans
/// that passed the same checks the UI shows.
@immutable
class FloorPlan {
  const FloorPlan({
    this.rooms = const <Room>[],
    this.zones = const <SiteZone>[],
  });

  /// Rebuilds a plan from the `projects.floor_plan` column.
  ///
  /// Rows written before Sprint 4 only hold rooms; site zones are tagged with
  /// `"type": "zone"` so one array can carry both without a second column.
  factory FloorPlan.fromJson(Object? raw) {
    if (raw is! List) return FloorPlan.empty;
    final List<Room> rooms = <Room>[];
    final List<SiteZone> zones = <SiteZone>[];
    for (final Object? element in raw) {
      if (element is! Map) continue;
      final Map<String, dynamic> json = Map<String, dynamic>.from(element);
      if (json['type'] == 'zone') {
        zones.add(SiteZone.fromJson(json));
      } else {
        rooms.add(Room.fromJson(json));
      }
    }
    return FloorPlan(rooms: rooms, zones: zones);
  }

  static const FloorPlan empty = FloorPlan();

  final List<Room> rooms;
  final List<SiteZone> zones;

  bool get isEmpty => rooms.isEmpty;
  bool get isNotEmpty => rooms.isNotEmpty;
  int get count => rooms.length;
  int get zoneCount => zones.length;

  SiteZone? zoneById(String? id) {
    if (id == null) return null;
    for (final SiteZone zone in zones) {
      if (zone.id == id) return zone;
    }
    return null;
  }

  /// Topmost zone under a plot-space point.
  SiteZone? zoneAt(double x, double y) {
    for (final SiteZone zone in zones.reversed) {
      if (zone.containsPoint(x, y)) return zone;
    }
    return null;
  }

  FloorPlan withZone(SiteZone zone) =>
      FloorPlan(rooms: rooms, zones: <SiteZone>[...zones, zone]);

  FloorPlan withoutZone(String zoneId) => FloorPlan(
        rooms: rooms,
        zones: zones
            .where((SiteZone zone) => zone.id != zoneId)
            .toList(growable: false),
      );

  FloorPlan replaceZone(SiteZone zone) => FloorPlan(
        rooms: rooms,
        zones: zones
            .map((SiteZone current) => current.id == zone.id ? zone : current)
            .toList(growable: false),
      );

  FloorPlan copyWith({
    List<Room>? rooms,
    List<SiteZone>? zones,
  }) =>
      FloorPlan(rooms: rooms ?? this.rooms, zones: zones ?? this.zones);

  double get builtArea =>
      rooms.fold(0, (double sum, Room room) => sum + room.area);

  /// Plan footprint bounding box, or a degenerate box for empty plans.
  (double, double, double, double) get bounds {
    if (rooms.isEmpty) return (0, 0, 0, 0);
    double minX = rooms.first.x;
    double minY = rooms.first.y;
    double maxX = rooms.first.right;
    double maxY = rooms.first.bottom;
    for (final Room room in rooms) {
      if (room.x < minX) minX = room.x;
      if (room.y < minY) minY = room.y;
      if (room.right > maxX) maxX = room.right;
      if (room.bottom > maxY) maxY = room.bottom;
    }
    return (minX, minY, maxX, maxY);
  }

  Room? roomById(String? id) {
    if (id == null) return null;
    for (final Room room in rooms) {
      if (room.id == id) return room;
    }
    return null;
  }

  /// Topmost room under a plot-space point, used for hit testing on the canvas.
  Room? roomAt(double x, double y) {
    for (final Room room in rooms.reversed) {
      if (room.containsPoint(x, y)) return room;
    }
    return null;
  }

  FloorPlan withRoom(Room room) =>
      FloorPlan(rooms: <Room>[...rooms, room], zones: zones);

  FloorPlan withoutRoom(String roomId) => FloorPlan(
        rooms:
            rooms.where((Room room) => room.id != roomId).toList(growable: false),
        zones: zones,
      );

  FloorPlan replaceRoom(Room room) => FloorPlan(
        rooms: rooms
            .map((Room current) => current.id == room.id ? room : current)
            .toList(growable: false),
        zones: zones,
      );

  List<Map<String, dynamic>> toJson() => <Map<String, dynamic>>[
        for (final Room room in rooms) room.toJson(),
        for (final SiteZone zone in zones) zone.toJson(),
      ];

  @override
  bool operator ==(Object other) =>
      other is FloorPlan &&
      _sameItems(other.rooms, rooms) &&
      _sameItems(other.zones, zones);

  @override
  int get hashCode => Object.hash(Object.hashAll(rooms), Object.hashAll(zones));

  static bool _sameItems<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
