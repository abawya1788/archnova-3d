import 'package:material_ui/material_ui.dart' show Color, immutable;

/// Outdoor features that share the plan with the building footprint.
enum SiteZoneKind {
  entrance,
  garden,
  driveway,
  path;

  static SiteZoneKind fromDb(Object? value) => SiteZoneKind.values.firstWhere(
        (SiteZoneKind kind) => kind.name == value,
        orElse: () => SiteZoneKind.garden,
      );

  String get label => switch (this) {
        SiteZoneKind.entrance => 'Entrance',
        SiteZoneKind.garden => 'Garden',
        SiteZoneKind.driveway => 'Driveway',
        SiteZoneKind.path => 'Path',
      };

  /// Minimum sensible size, in metres, for each feature.
  double get minimumSizeM => switch (this) {
        SiteZoneKind.entrance => 1.0,
        SiteZoneKind.garden => 2.0,
        SiteZoneKind.driveway => 2.5,
        SiteZoneKind.path => 0.8,
      };

  Color get color => switch (this) {
        SiteZoneKind.entrance => const Color(0xFFE0B100),
        SiteZoneKind.garden => const Color(0xFF2E9E5B),
        SiteZoneKind.driveway => const Color(0xFF6B7280),
        SiteZoneKind.path => const Color(0xFFB08968),
      };
}

/// A rectangle of land given over to an outdoor use: the gate, the garden, the
/// drive or a path. Stored next to the rooms and drawn under them.
@immutable
class SiteZone {
  const SiteZone({
    required this.id,
    required this.kind,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  factory SiteZone.fromJson(Map<String, dynamic> json) => SiteZone(
        id: json['id'] as String? ?? '',
        kind: SiteZoneKind.fromDb(json['kind']),
        x: (json['x'] as num?)?.toDouble() ?? 0,
        y: (json['y'] as num?)?.toDouble() ?? 0,
        width: (json['width'] as num?)?.toDouble() ?? 0,
        height: (json['height'] as num?)?.toDouble() ?? 0,
      );

  final String id;
  final SiteZoneKind kind;
  final double x;
  final double y;
  final double width;
  final double height;

  double get area => width * height;
  double get right => x + width;
  double get bottom => y + height;

  String get label => kind.label;

  bool containsPoint(double px, double py) =>
      px >= x && px <= right && py >= y && py <= bottom;

  bool overlapsRect(double ox, double oy, double ow, double oh) {
    const double tolerance = 0.01;
    return x + tolerance < ox + ow &&
        ox + tolerance < right &&
        y + tolerance < oy + oh &&
        oy + tolerance < bottom;
  }

  SiteZone copyWith({
    SiteZoneKind? kind,
    double? x,
    double? y,
    double? width,
    double? height,
  }) {
    return SiteZone(
      id: id,
      kind: kind ?? this.kind,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'type': 'zone',
        'id': id,
        'kind': kind.name,
        'name': label,
        'x': _round(x),
        'y': _round(y),
        'width': _round(width),
        'height': _round(height),
      };

  @override
  bool operator ==(Object other) =>
      other is SiteZone &&
      other.id == id &&
      other.kind == kind &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(id, kind, x, y, width, height);
}

double _round(double value) => double.parse(value.toStringAsFixed(2));
