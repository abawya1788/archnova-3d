import 'package:material_ui/material_ui.dart';

/// Stage of a land-planning project.
enum ProjectStatus { planning, inProgress, completed }

/// A single land-planning project.
///
/// `paletteIndex` selects one of the cover gradients defined in the UI layer,
/// keeping this entity free of Flutter `Color` values.
@immutable
class Project {
  const Project({
    required this.id,
    required this.name,
    required this.location,
    required this.plotWidthMeters,
    required this.plotLengthMeters,
    required this.rooms,
    required this.updatedAt,
    required this.status,
    this.paletteIndex = 0,
  });

  final String id;
  final String name;
  final String location;
  final double plotWidthMeters;
  final double plotLengthMeters;
  final int rooms;
  final DateTime updatedAt;
  final ProjectStatus status;
  final int paletteIndex;

  /// Plot area in square metres.
  double get areaSquareMeters => plotWidthMeters * plotLengthMeters;

  bool get hasLayout => rooms > 0;

  Project copyWith({
    String? name,
    String? location,
    double? plotWidthMeters,
    double? plotLengthMeters,
    int? rooms,
    DateTime? updatedAt,
    ProjectStatus? status,
    int? paletteIndex,
  }) {
    return Project(
      id: id,
      name: name ?? this.name,
      location: location ?? this.location,
      plotWidthMeters: plotWidthMeters ?? this.plotWidthMeters,
      plotLengthMeters: plotLengthMeters ?? this.plotLengthMeters,
      rooms: rooms ?? this.rooms,
      updatedAt: updatedAt ?? this.updatedAt,
      status: status ?? this.status,
      paletteIndex: paletteIndex ?? this.paletteIndex,
    );
  }
}
