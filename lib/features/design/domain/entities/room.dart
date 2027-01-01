import 'package:material_ui/material_ui.dart' show immutable;

/// What a room is used for. Drives the default name and the canvas colour.
enum RoomKind {
  living,
  bedroom,
  kitchen,
  bathroom,
  office,
  garage,

  /// Circulation spine. Only plans that need one get it (the AI generator
  /// adds it between the public and private bands), but users can draw one by
  /// hand with the same tool.
  corridor;

  static RoomKind fromDb(Object? value) => RoomKind.values.firstWhere(
        (RoomKind kind) => kind.name == value,
        orElse: () => RoomKind.living,
      );

  String get label => switch (this) {
        RoomKind.living => 'Living',
        RoomKind.bedroom => 'Bedroom',
        RoomKind.kitchen => 'Kitchen',
        RoomKind.bathroom => 'Bathroom',
        RoomKind.office => 'Office',
        RoomKind.garage => 'Garage',
        RoomKind.corridor => 'Corridor',
      };
}

/// Which wall of an axis-aligned room an opening sits on.
///
/// Plot coordinates put the origin at the top-left of the land, with y growing
/// downwards, so [north] is the top edge (smallest y) and [south] the bottom.
enum WallSide {
  north,
  east,
  south,
  west;

  static WallSide fromDb(Object? value) => WallSide.values.firstWhere(
        (WallSide side) => side.name == value,
        orElse: () => WallSide.north,
      );

  String get label => switch (this) {
        WallSide.north => 'North',
        WallSide.east => 'East',
        WallSide.south => 'South',
        WallSide.west => 'West',
      };

  String get shortLabel => switch (this) {
        WallSide.north => 'N',
        WallSide.east => 'E',
        WallSide.south => 'S',
        WallSide.west => 'W',
      };

  bool get togglesWidth =>
      this == WallSide.north || this == WallSide.south;
}

/// Doors and windows are treated the same way structurally: a gap of a given
/// width at an offset along one wall.
enum OpeningKind {
  door,
  window;

  static OpeningKind fromDb(Object? value) => OpeningKind.values.firstWhere(
        (OpeningKind kind) => kind.name == value,
        orElse: () => OpeningKind.door,
      );

  String get label => switch (this) {
        OpeningKind.door => 'Door',
        OpeningKind.window => 'Window',
      };
}

/// A door or window cut into one wall of a [Room].
///
/// [offset] is the distance in metres from the wall's start corner and [width]
/// the clear opening. [sillHeight] is carried for the 3D pass; the 2D editor
/// only validates plan-view geometry.
@immutable
class RoomOpening {
  const RoomOpening({
    required this.id,
    required this.kind,
    required this.side,
    required this.offset,
    required this.width,
    this.sillHeight = 0,
  });

  factory RoomOpening.fromJson(Map<String, dynamic> json) => RoomOpening(
        id: json['id'] as String? ?? '',
        kind: OpeningKind.fromDb(json['kind']),
        side: WallSide.fromDb(json['side']),
        offset: (json['offset'] as num?)?.toDouble() ?? 0,
        width: (json['width'] as num?)?.toDouble() ?? 0,
        sillHeight: (json['sill_height'] as num?)?.toDouble() ?? 0,
      );

  final String id;
  final OpeningKind kind;
  final WallSide side;
  final double offset;
  final double width;
  final double sillHeight;

  double get endOffset => offset + width;

  RoomOpening copyWith({
    OpeningKind? kind,
    WallSide? side,
    double? offset,
    double? width,
  }) {
    return RoomOpening(
      id: id,
      kind: kind ?? this.kind,
      side: side ?? this.side,
      offset: offset ?? this.offset,
      width: width ?? this.width,
      sillHeight: sillHeight,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'kind': kind.name,
        'side': side.name,
        'offset': _round(offset),
        'width': _round(width),
        'sill_height': _round(sillHeight),
      };

  @override
  bool operator ==(Object other) =>
      other is RoomOpening &&
      other.id == id &&
      other.kind == kind &&
      other.side == side &&
      other.offset == offset &&
      other.width == width;

  @override
  int get hashCode => Object.hash(id, kind, side, offset, width);
}

/// Corner of a room the user is dragging to resize it.
enum RoomHandle {
  topLeft,
  topRight,
  bottomLeft,
  bottomRight;

  /// The corner that stays put while this one follows the pointer.
  RoomHandle get opposite => switch (this) {
        RoomHandle.topLeft => RoomHandle.bottomRight,
        RoomHandle.topRight => RoomHandle.bottomLeft,
        RoomHandle.bottomLeft => RoomHandle.topRight,
        RoomHandle.bottomRight => RoomHandle.topLeft,
      };

  bool get movesLeft => this == topLeft || this == bottomLeft;
  bool get movesTop => this == topLeft || this == topRight;
}

/// A rectangular room placed on the saved land boundary.
///
/// Rooms are axis-aligned in Sprint 3: it keeps the rules engine exact and the
/// canvas readable. [x]/[y] are the top-left corner in plot metres, [width] and
/// [height] the outer dimensions, so [area] is gross.
@immutable
class Room {
  const Room({
    required this.id,
    required this.name,
    required this.kind,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.openings = const <RoomOpening>[],
    this.wallThicknessM = BuildingDefaults.wallThicknessM,
  });

  factory Room.fromJson(Map<String, dynamic> json) => Room(
        id: json['id'] as String? ?? '',
        name: (json['name'] as String?)?.trim().isNotEmpty == true
            ? (json['name'] as String).trim()
            : 'Room',
        kind: RoomKind.fromDb(json['kind']),
        x: (json['x'] as num?)?.toDouble() ?? 0,
        y: (json['y'] as num?)?.toDouble() ?? 0,
        width: (json['width'] as num?)?.toDouble() ?? 0,
        height: (json['height'] as num?)?.toDouble() ?? 0,
        openings: _openings(json['openings']),
        wallThicknessM: (json['wall_thickness'] as num?)?.toDouble() ??
            BuildingDefaults.wallThicknessM,
      );

  final String id;
  final String name;
  final RoomKind kind;
  final double x;
  final double y;
  final double width;
  final double height;
  final List<RoomOpening> openings;
  final double wallThicknessM;

  double get area => width * height;
  double get right => x + width;
  double get bottom => y + height;

  double get shortestSide => width < height ? width : height;

  /// Length of the wall an opening is cut into.
  double wallLength(WallSide side) => side.togglesWidth ? width : height;

  List<RoomOpening> openingsOn(WallSide side) =>
      openings.where((RoomOpening o) => o.side == side).toList(growable: false);

  bool get hasDoor => openings.any((RoomOpening o) => o.kind == OpeningKind.door);

  bool containsPoint(double px, double py) =>
      px >= x && px <= right && py >= y && py <= bottom;

  /// True when the two rooms share interior area (touching walls do not count).
  bool overlaps(Room other) {
    const double tolerance = 0.01;
    return x + tolerance < other.right &&
        other.x + tolerance < right &&
        y + tolerance < other.bottom &&
        other.y + tolerance < bottom;
  }

  Room copyWith({
    String? name,
    RoomKind? kind,
    double? x,
    double? y,
    double? width,
    double? height,
    List<RoomOpening>? openings,
  }) {
    return Room(
      id: id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      openings: openings ?? this.openings,
      wallThicknessM: wallThicknessM,
    );
  }

  Room withOpening(RoomOpening opening) =>
      copyWith(openings: <RoomOpening>[...openings, opening]);

  Room withoutOpening(String openingId) => copyWith(
        openings: openings
            .where((RoomOpening o) => o.id != openingId)
            .toList(growable: false),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'kind': kind.name,
        'x': _round(x),
        'y': _round(y),
        'width': _round(width),
        'height': _round(height),
        'wall_thickness': _round(wallThicknessM),
        'openings':
            openings.map((RoomOpening o) => o.toJson()).toList(growable: false),
      };

  static List<RoomOpening> _openings(Object? raw) {
    if (raw is! List) return const <RoomOpening>[];
    return raw
        .whereType<Map>()
        .map((Map<dynamic, dynamic> json) =>
            RoomOpening.fromJson(Map<String, dynamic>.from(json)))
        .toList(growable: false);
  }

  @override
  bool operator ==(Object other) =>
      other is Room &&
      other.id == id &&
      other.name == name &&
      other.kind == kind &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height &&
      _sameOpenings(other.openings, openings);

  @override
  int get hashCode => Object.hash(id, name, kind, x, y, width, height);

  static bool _sameOpenings(List<RoomOpening> a, List<RoomOpening> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Structural defaults shared by the model, the rules and the canvas.
class BuildingDefaults {
  const BuildingDefaults._();

  static const double wallThicknessM = 0.2;
  static const double doorWidthM = 0.9;
  static const double windowWidthM = 1.4;
  static const double windowSillM = 1.0;
}

double _round(double value) => double.parse(value.toStringAsFixed(2));
