import 'package:material_ui/material_ui.dart' show immutable;

import 'room.dart';

/// The set of rooms drawn on top of a saved land boundary.
///
/// Persisted as a `jsonb` array on the project row and validated by
/// [BuildingRules] before it is saved, so the database only ever stores plans
/// that passed the same checks the UI shows.
@immutable
class FloorPlan {
  const FloorPlan({this.rooms = const <Room>[]});

  /// Rebuilds a plan from the `projects.floor_plan` column.
  factory FloorPlan.fromJson(Object? raw) {
    if (raw is! List) return FloorPlan.empty;
    return FloorPlan(
      rooms: raw
          .whereType<Map>()
          .map((Map<dynamic, dynamic> json) =>
              Room.fromJson(Map<String, dynamic>.from(json)))
          .toList(growable: false),
    );
  }

  static const FloorPlan empty = FloorPlan();

  final List<Room> rooms;

  bool get isEmpty => rooms.isEmpty;
  bool get isNotEmpty => rooms.isNotEmpty;
  int get count => rooms.length;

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
      FloorPlan(rooms: <Room>[...rooms, room]);

  FloorPlan withoutRoom(String roomId) => FloorPlan(
        rooms: rooms.where((Room room) => room.id != roomId).toList(growable: false),
      );

  FloorPlan replaceRoom(Room room) => FloorPlan(
        rooms: rooms
            .map((Room current) => current.id == room.id ? room : current)
            .toList(growable: false),
      );

  List<Map<String, dynamic>> toJson() =>
      rooms.map((Room room) => room.toJson()).toList(growable: false);

  @override
  bool operator ==(Object other) =>
      other is FloorPlan && _sameRooms(other.rooms, rooms);

  @override
  int get hashCode => Object.hashAll(rooms);

  static bool _sameRooms(List<Room> a, List<Room> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
