import 'dart:math' as math;

import '../../../core/geometry/plot_geometry.dart';
import '../../design/domain/entities/floor_plan.dart';
import '../../design/domain/entities/room.dart';
import '../../design/domain/entities/site_zone.dart';
import '../../projects/domain/entities/land_plot.dart';

/// Writes a saved plan as an AutoCAD R12 (AC1009) ASCII DXF drawing.
///
/// R12 is the lowest common denominator: LibreCAD, QCAD, AutoCAD, BricsCAD,
/// Revit's importer and every DXF library read it, and the format is plain text
/// with no compression. The trade-off is no LWPOLYLINE and no $INSUNITS, so
/// polylines are written the R12 way (POLYLINE/VERTEX/SEQEND) and the drawing
/// declares itself metric through $MEASUREMENT.
///
/// Units are metres and the origin is the plot's top-left corner. DXF has y
/// pointing up while the editor's plot space points down, so y is negated:
/// what the user sees at the top of the canvas is +y in CAD, north up.
class PlanDxfWriter {
  const PlanDxfWriter._();

  static const String layerWalls = 'WALLS';
  static const String layerDoors = 'DOORS';
  static const String layerWindows = 'WINDOWS';
  static const String layerRooms = 'ROOMS';
  static const String layerSite = 'SITE';

  /// Layer name to AutoCAD Color Index. Blue walls read like a print plan.
  static const Map<String, int> layerColours = <String, int>{
    layerWalls: 5, // blue
    layerDoors: 30, // orange
    layerWindows: 4, // cyan
    layerRooms: 8, // dark grey
    layerSite: 3, // green
  };

  static String build({
    required String projectName,
    required LandPlot land,
    required FloorPlan plan,
    DateTime? generatedAt,
  }) {
    final _Drawing drawing = _Drawing();
    final DateTime stamp = generatedAt ?? DateTime.now();

    _writeSite(drawing, land);
    for (final SiteZone zone in plan.zones) {
      _writeZone(drawing, zone);
    }
    for (final Room room in plan.rooms) {
      _writeRoom(drawing, room);
    }

    return drawing.toDxf(
      comments: <String>[
        'ArchNova 3D floor plan',
        _ascii(projectName),
        'Units: metres. Generated ${stamp.toIso8601String()}',
      ],
    );
  }

  // --- SITE ---------------------------------------------------------------

  static void _writeSite(_Drawing drawing, LandPlot land) {
    final List<PlotPoint> corners = land.corners;
    if (corners.length < 3) return;

    drawing.polyline(
      layer: layerSite,
      points: <_Point>[
        for (final PlotPoint corner in corners) _Point(corner.x, -corner.y),
      ],
      closed: true,
    );
    // Inside the boundary, not on it: a label above the plot would sit outside
    // the drawing extents and get clipped by the viewer.
    drawing.text(
      layer: layerSite,
      at: _Point(corners.first.x + 0.15, -corners.first.y - 0.35),
      height: 0.28,
      value: '${land.areaSqm.toStringAsFixed(1)} m2',
    );
  }

  static void _writeZone(_Drawing drawing, SiteZone zone) {
    final _Point topLeft = _Point(zone.x, -zone.y);
    drawing.polyline(
      layer: layerSite,
      points: <_Point>[
        topLeft,
        _Point(zone.x + zone.width, -zone.y),
        _Point(zone.x + zone.width, -(zone.y + zone.height)),
        _Point(zone.x, -(zone.y + zone.height)),
      ],
      closed: true,
    );
    drawing.text(
      layer: layerSite,
      at: _Point(zone.x + 0.2, -zone.y - zone.height + 0.2),
      height: 0.25,
      value: _ascii(zone.kind.label),
    );
  }

  // --- ROOMS --------------------------------------------------------------

  static void _writeRoom(_Drawing drawing, Room room) {
    // ROOMS: the room outline as its own closed polyline, plus the label a
    // designer expects to see centred in it.
    drawing.polyline(layer: layerRooms, points: _corners(room), closed: true);
    drawing.text(
      layer: layerRooms,
      at: _Point(room.x + 0.2, -(room.y + room.height / 2)),
      height: 0.25,
      value: '${_ascii(room.name)} ${room.area.toStringAsFixed(1)}m2',
    );

    for (final WallSide side in WallSide.values) {
      _writeWallSide(drawing, room, side);
    }

    for (final RoomOpening opening in room.openings) {
      if (opening.kind == OpeningKind.door) {
        _writeDoor(drawing, room, opening);
      } else {
        _writeWindow(drawing, room, opening);
      }
    }
  }

  /// Both faces of one wall, broken into the segments the openings leave.
  static void _writeWallSide(_Drawing drawing, Room room, WallSide side) {
    final double thickness = room.wallThicknessM <= 0
        ? 0.2
        : room.wallThicknessM;
    final bool horizontal = side.togglesWidth;
    final double length = horizontal ? room.width : room.height;

    // Offsets along the side, in plot metres, that a door or window removes.
    final List<List<double>> gaps = <List<double>>[
      for (final RoomOpening opening in room.openingsOn(side))
        <double>[opening.offset, opening.endOffset],
    ]..sort((List<double> a, List<double> b) => a.first.compareTo(b.first));

    for (final double face in <double>[0, thickness]) {
      double cursor = 0;
      for (final List<double> gap in gaps) {
        final double start = gap.first.clamp(0, length);
        final double end = gap.last.clamp(0, length);
        if (start > cursor) {
          drawing.line(
            layer: layerWalls,
            a: _along(room, side, cursor, face),
            b: _along(room, side, start, face),
          );
        }
        cursor = math.max(cursor, end);
      }
      if (cursor < length) {
        drawing.line(
          layer: layerWalls,
          a: _along(room, side, cursor, face),
          b: _along(room, side, length, face),
        );
      }
    }

    // End caps of the strip, so the two faces read as one wall.
    drawing.line(
      layer: layerWalls,
      a: _along(room, side, 0, 0),
      b: _along(room, side, 0, thickness),
    );
    drawing.line(
      layer: layerWalls,
      a: _along(room, side, length, 0),
      b: _along(room, side, length, thickness),
    );
  }

  static void _writeDoor(_Drawing drawing, Room room, RoomOpening opening) {
    final double hingeAlong = opening.offset;
    final _Point hinge = _along(room, opening.side, hingeAlong, 0);
    // Positive inset is inward on every side, so the leaf always swings into
    // the room, the way the canvas draws it.
    final _Point leafEnd = _along(
      room,
      opening.side,
      hingeAlong,
      opening.width,
    );

    drawing.line(layer: layerDoors, a: hinge, b: leafEnd);

    // The swing: the quarter circle between the leaf tip and the far jamb.
    // DXF arcs always run counter-clockwise, so the endpoints are ordered to
    // keep the sweep to 90° instead of 270°.
    final _Point jamb = _along(room, opening.side, opening.endOffset, 0);
    double start = _angle(hinge, leafEnd);
    double sweep = (_angle(hinge, jamb) - start) % 360;
    if (sweep < 0) sweep += 360;
    if (sweep > 180) {
      start = _angle(hinge, jamb);
      sweep = 360 - sweep;
    }
    drawing.arc(
      layer: layerDoors,
      centre: hinge,
      radius: opening.width,
      startAngle: start,
      endAngle: (start + sweep) % 360,
    );
  }

  static void _writeWindow(_Drawing drawing, Room room, RoomOpening opening) {
    // The glass: two lines across the gap, at a third and two thirds of the
    // wall thickness.
    final double thickness = room.wallThicknessM <= 0
        ? 0.2
        : room.wallThicknessM;
    for (final double face in <double>[thickness / 3, thickness * 2 / 3]) {
      drawing.line(
        layer: layerWindows,
        a: _along(room, opening.side, opening.offset, face),
        b: _along(room, opening.side, opening.endOffset, face),
      );
    }
  }

  // --- geometry helpers ---------------------------------------------------

  /// Point [distance] along a wall of [room], [inset] metres inward.
  ///
  /// Plot space puts the origin at the top-left with y growing down; the
  /// writer flips y once here so every entity above is plain DXF.
  static _Point _along(
    Room room,
    WallSide side,
    double distance,
    double inset,
  ) {
    switch (side) {
      case WallSide.north:
        return _Point(room.x + distance, -(room.y + inset));
      case WallSide.south:
        return _Point(room.x + distance, -(room.bottom - inset));
      case WallSide.west:
        return _Point(room.x + inset, -(room.y + distance));
      case WallSide.east:
        return _Point(room.right - inset, -(room.y + distance));
    }
  }

  static List<_Point> _corners(Room room) => <_Point>[
    _Point(room.x, -room.y),
    _Point(room.right, -room.y),
    _Point(room.right, -room.bottom),
    _Point(room.x, -room.bottom),
  ];

  static double _angle(_Point from, _Point to) {
    final double degrees =
        math.atan2(to.y - from.y, to.x - from.x) * 180 / math.pi;
    return (degrees + 360) % 360;
  }

  /// DXF r12 text is ASCII; accents and Arabic are dropped rather than
  /// written as mojibake. Names are also carried in the PDF export.
  static String _ascii(String value) {
    final StringBuffer out = StringBuffer();
    for (final int rune in value.trim().runes) {
      if (rune == 0x20 || (rune >= 0x21 && rune <= 0x7E)) {
        out.writeCharCode(rune);
      }
    }
    return out.toString();
  }
}

class _Point {
  const _Point(this.x, this.y);

  final double x;
  final double y;
}

/// Accumulates entities, then emits one R12 document.
class _Drawing {
  final List<_Entity> _entities = <_Entity>[];

  void line({required String layer, required _Point a, required _Point b}) =>
      _entities.add(_Line(layer, a, b));

  void arc({
    required String layer,
    required _Point centre,
    required double radius,
    required double startAngle,
    required double endAngle,
  }) => _entities.add(_Arc(layer, centre, radius, startAngle, endAngle));

  void polyline({
    required String layer,
    required List<_Point> points,
    bool closed = false,
  }) => _entities.add(_Polyline(layer, points, closed));

  void text({
    required String layer,
    required _Point at,
    required double height,
    required String value,
  }) => _entities.add(_Text(layer, at, height, value));

  String toDxf({required List<String> comments}) {
    final double minX = _entities.isEmpty
        ? 0
        : _entities.map((_Entity e) => e.minX).reduce(math.min);
    final double maxX = _entities.isEmpty
        ? 0
        : _entities.map((_Entity e) => e.maxX).reduce(math.max);
    final double minY = _entities.isEmpty
        ? 0
        : _entities.map((_Entity e) => e.minY).reduce(math.min);
    final double maxY = _entities.isEmpty
        ? 0
        : _entities.map((_Entity e) => e.maxY).reduce(math.max);

    final _DxfBuffer out = _DxfBuffer();
    for (final String comment in comments) {
      out.comment(comment);
    }

    // HEADER
    out.pair(0, 'SECTION');
    out.pair(2, 'HEADER');
    out.pair(9, r'$ACADVER');
    out.pair(1, 'AC1009');
    out.pair(9, r'$INSBASE');
    out.point(0, 0);
    out.pair(9, r'$EXTMIN');
    out.point(minX, minY);
    out.pair(9, r'$EXTMAX');
    out.point(maxX, maxY);
    out.pair(9, r'$MEASUREMENT');
    out.pair(70, 1); // metric
    out.pair(9, r'$LUNITS');
    out.pair(70, 2); // decimal
    out.pair(0, 'ENDSEC');

    // TABLES: one layer per drawing group.
    out.pair(0, 'SECTION');
    out.pair(2, 'TABLES');
    out.pair(0, 'TABLE');
    out.pair(2, 'LAYER');
    out.pair(70, PlanDxfWriter.layerColours.length);
    PlanDxfWriter.layerColours.forEach((String name, int colour) {
      out.pair(0, 'LAYER');
      out.pair(2, name);
      out.pair(70, 0); // not frozen, not locked
      out.pair(62, colour);
      out.pair(6, 'CONTINUOUS');
    });
    out.pair(0, 'ENDTAB');
    out.pair(0, 'ENDSEC');

    // ENTITIES
    out.pair(0, 'SECTION');
    out.pair(2, 'ENTITIES');
    for (final _Entity entity in _entities) {
      entity.write(out);
    }
    out.pair(0, 'ENDSEC');

    out.pair(0, 'EOF');
    return out.toString();
  }
}

abstract class _Entity {
  const _Entity(this.layer);

  final String layer;

  void write(_DxfBuffer out);

  double get minX;
  double get maxX;
  double get minY;
  double get maxY;
}

class _Line extends _Entity {
  const _Line(super.layer, this.a, this.b);

  final _Point a;
  final _Point b;

  @override
  void write(_DxfBuffer out) {
    out.pair(0, 'LINE');
    out.pair(8, layer);
    out.pair(10, a.x);
    out.pair(20, a.y);
    out.pair(30, 0);
    out.pair(11, b.x);
    out.pair(21, b.y);
    out.pair(31, 0);
  }

  @override
  double get minX => math.min(a.x, b.x);
  @override
  double get maxX => math.max(a.x, b.x);
  @override
  double get minY => math.min(a.y, b.y);
  @override
  double get maxY => math.max(a.y, b.y);
}

class _Arc extends _Entity {
  const _Arc(
    super.layer,
    this.centre,
    this.radius,
    this.startAngle,
    this.endAngle,
  );

  final _Point centre;
  final double radius;
  final double startAngle;
  final double endAngle;

  @override
  void write(_DxfBuffer out) {
    out.pair(0, 'ARC');
    out.pair(8, layer);
    out.pair(10, centre.x);
    out.pair(20, centre.y);
    out.pair(30, 0);
    out.pair(40, radius);
    out.pair(50, startAngle);
    out.pair(51, endAngle);
  }

  @override
  double get minX => centre.x - radius;
  @override
  double get maxX => centre.x + radius;
  @override
  double get minY => centre.y - radius;
  @override
  double get maxY => centre.y + radius;
}

class _Polyline extends _Entity {
  const _Polyline(super.layer, this.points, this.closed);

  final List<_Point> points;
  final bool closed;

  @override
  void write(_DxfBuffer out) {
    out.pair(0, 'POLYLINE');
    out.pair(8, layer);
    out.pair(66, 1); // vertices follow
    out.pair(70, closed ? 1 : 0);
    out.point(0, 0);
    for (final _Point point in points) {
      out.pair(0, 'VERTEX');
      out.pair(8, layer);
      out.point(point.x, point.y);
    }
    out.pair(0, 'SEQEND');
    out.pair(8, layer);
  }

  @override
  double get minX => points.map((_Point p) => p.x).reduce(math.min);
  @override
  double get maxX => points.map((_Point p) => p.x).reduce(math.max);
  @override
  double get minY => points.map((_Point p) => p.y).reduce(math.min);
  @override
  double get maxY => points.map((_Point p) => p.y).reduce(math.max);
}

class _Text extends _Entity {
  const _Text(super.layer, this.at, this.height, this.value);

  final _Point at;
  final double height;
  final String value;

  @override
  void write(_DxfBuffer out) {
    out.pair(0, 'TEXT');
    out.pair(8, layer);
    out.pair(10, at.x);
    out.pair(20, at.y);
    out.pair(30, 0);
    out.pair(40, height);
    out.pair(1, value);
  }

  @override
  double get minX => at.x;
  @override
  double get maxX => at.x;
  @override
  double get minY => at.y;
  @override
  double get maxY => at.y;
}

/// Group code / value pairs, the only thing DXF really is.
class _DxfBuffer {
  final StringBuffer _buffer = StringBuffer();

  void pair(int code, Object value) {
    // CRLF pairs: what AutoCAD itself writes, and what older readers expect.
    _buffer
      ..write(code)
      ..write('\r\n')
      ..write(value)
      ..write('\r\n');
  }

  /// Group 10/20/30 for X/Y/Z, with the decimals DXF readers expect.
  void point(double x, double y) {
    pair(10, _number(x));
    pair(20, _number(y));
    pair(30, _number(0));
  }

  /// 999 is the comment group code: every reader ignores it.
  void comment(String value) {
    for (final String line in value.split('\n')) {
      pair(999, line);
    }
  }

  static String _number(double value) {
    if (value == value.roundToDouble() && value.abs() < 1e9) {
      return value.toStringAsFixed(1);
    }
    return value.toStringAsFixed(4);
  }

  @override
  String toString() => _buffer.toString();
}
