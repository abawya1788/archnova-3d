import 'package:material_ui/material_ui.dart' show immutable;

import '../../../design/domain/entities/floor_plan.dart';
import 'land_plot.dart';

/// Stage of a land-planning project.
enum ProjectStatus {
  planning,
  inProgress,
  completed;

  static ProjectStatus fromDb(String? value) => switch (value) {
        'in_progress' => ProjectStatus.inProgress,
        'completed' => ProjectStatus.completed,
        _ => ProjectStatus.planning,
      };

  String get dbValue => switch (this) {
        ProjectStatus.planning => 'planning',
        ProjectStatus.inProgress => 'in_progress',
        ProjectStatus.completed => 'completed',
      };
}

/// A land-planning project.
///
/// `land` is required: every project starts as a boundary. `paletteIndex`
/// selects one of the cover gradients in the UI layer, keeping this entity free
/// of Flutter `Color` values.
@immutable
class Project {
  const Project({
    required this.id,
    required this.name,
    required this.location,
    required this.land,
    required this.rooms,
    required this.updatedAt,
    required this.status,
    this.createdAt,
    this.paletteIndex = 0,
    this.floorPlan = FloorPlan.empty,
  });

  final String id;
  final String name;
  final String location;
  final LandPlot land;
  final int rooms;
  final DateTime updatedAt;
  final DateTime? createdAt;
  final ProjectStatus status;
  final int paletteIndex;

  /// Rooms drawn in the Sprint 3 designer, stored as `projects.floor_plan`.
  final FloorPlan floorPlan;

  double get areaSquareMeters => land.areaSqm;

  bool get hasLayout => rooms > 0;

  /// Room design is only reachable once the boundary is stored.
  bool get canDesignRooms => land.isValid;

  Project copyWith({
    String? name,
    String? location,
    LandPlot? land,
    int? rooms,
    DateTime? updatedAt,
    ProjectStatus? status,
    int? paletteIndex,
    FloorPlan? floorPlan,
  }) {
    return Project(
      id: id,
      name: name ?? this.name,
      location: location ?? this.location,
      land: land ?? this.land,
      rooms: rooms ?? this.rooms,
      updatedAt: updatedAt ?? this.updatedAt,
      createdAt: createdAt,
      status: status ?? this.status,
      paletteIndex: paletteIndex ?? this.paletteIndex,
      floorPlan: floorPlan ?? this.floorPlan,
    );
  }
}
