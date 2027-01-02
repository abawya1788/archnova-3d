import 'dart:math' as math;

import '../../../core/geometry/plot_geometry.dart';
import '../../design/domain/entities/room.dart';
import '../../design/domain/entities/site_zone.dart';

/// Thrown when the text handed to [PlanDxfReader] is not a DXF drawing at all.
class DxfFormatException implements Exception {
  const DxfFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One entity of the drawing, as group code/value pairs.
///
/// Vertices of a POLYLINE are folded into [points] while parsing, so callers
/// never have to walk VERTEX/SEQEND themselves.
class DxfEntity {
  DxfEntity(this.type, this.layer, this._pairs);

  final String type;
  final String layer;
  final List<_DxfPair> _pairs;

  /// Every coordinate carried by a vertex entity, in drawing units.
  final List<PlotPoint> points = <PlotPoint>[];

  double? number(int code) {
    for (final _DxfPair pair in _pairs) {
      if (pair.code == code) return double.tryParse(pair.value.trim());
    }
    return null;
  }

  String? text(int code) {
    for (final _DxfPair pair in _pairs) {
      if (pair.code == code) return pair.value;
    }
    return null;
  }

  int? integer(int code) {
    final double? value = number(code);
    return value?.round();
  }

  /// Polyline closed bit (DXF group 70, bit 1).
  bool get isClosed => ((integer(70) ?? 0) & 1) == 1;

  PlotPoint? get start {
    if (points.isNotEmpty) return points.first;
    final double? x = number(10);
    final double? y = number(20);
    return x == null || y == null ? null : PlotPoint(x: x, y: y);
  }

  PlotPoint? get end {
    if (points.length > 1) return points.last;
    final double? x = number(11);
    final double? y = number(21);
    return x == null || y == null ? null : PlotPoint(x: x, y: y);
  }

  PlotPoint? get centre {
    final double? x = number(10);
    final double? y = number(20);
    return x == null || y == null ? null : PlotPoint(x: x, y: y);
  }

  double? get radius => number(40);

  /// Insertion point of a TEXT/MTEXT entity.
  PlotPoint? get insertion => centre;

  String get value {
    final StringBuffer buffer = StringBuffer();
    for (final _DxfPair pair in _pairs) {
      if (pair.code == 1 || pair.code == 3) buffer.write(pair.value);
    }
    return buffer.toString().trim();
  }
}

/// What came out of a DXF file, in plot coordinates: metres, y growing down
/// from the top-left corner, exactly like the editor's own space.
class DxfPlanReadResult {
  const DxfPlanReadResult({
    required this.rooms,
    required this.zones,
    required this.boundary,
    required this.notes,
  });

  final List<Room> rooms;
  final List<SiteZone> zones;

  /// Boundary found on the SITE layer, already translated so its top-left
  /// corner sits at the origin. Empty when the file has none.
  final List<PlotPoint> boundary;

  /// Everything the reader had to guess or drop, for the import preview.
  final List<String> notes;

  bool get isEmpty => rooms.isEmpty && zones.isEmpty;
  bool get hasBoundary => boundary.length >= 3;
}

/// Reads an AutoCAD ASCII DXF drawing (R12 and later) back into a floor plan.
///
/// The writer in `plan_dxf_writer.dart` defines the contract: layers WALLS,
/// DOORS, WINDOWS, ROOMS and SITE, metres, y pointing up. Reading is more
/// forgiving than writing: LWPOLYLINE, MTEXT and inch/millimetre drawings are
/// accepted too, because users bring files from other tools.
///
/// Only plan-view geometry is recovered. Text height, colours and linetypes are
/// presentation, so they are ignored rather than round-tripped.
class PlanDxfReader {
  const PlanDxfReader._();

  /// Tolerance, in metres, for deciding a door hinge or a window line belongs
  /// to a given wall. Imported files are rarely exact, so this is loose enough
  /// to catch a wall drawn 10 cm off and tight enough not to grab the far side.
  static const double wallToleranceM = 0.45;

  static DxfPlanReadResult read(String source) {
    final _DxfDrawing drawing = _parse(source);
    final double unit = drawing.unitToMetres;
    final List<String> notes = <String>[...drawing.notes];

    List<PlotPoint> toPlot(List<PlotPoint> points) => <PlotPoint>[
      for (final PlotPoint point in points)
        PlotPoint(x: point.x * unit, y: -point.y * unit),
    ];

    final List<_ClosedShape> siteShapes = <_ClosedShape>[];
    final List<_ClosedShape> roomShapes = <_ClosedShape>[];
    final List<DxfEntity> doorArcs = <DxfEntity>[];
    final List<DxfEntity> windowLines = <DxfEntity>[];
    final List<_Label> labels = <_Label>[];

    for (final DxfEntity entity in drawing.entities) {
      switch (entity.type) {
        case 'POLYLINE':
        case 'LWPOLYLINE':
          if (!entity.isClosed || entity.points.length < 3) break;
          final _ClosedShape shape = _ClosedShape(toPlot(entity.points));
          if (entity.layer == PlanDxfReader.layerSite) {
            siteShapes.add(shape);
          } else if (entity.layer == PlanDxfReader.layerRooms) {
            roomShapes.add(shape);
          }
        case 'ARC':
          if (entity.layer == PlanDxfReader.layerDoors) doorArcs.add(entity);
        case 'LINE':
          if (entity.layer == PlanDxfReader.layerWindows) {
            windowLines.add(entity);
          }
        case 'TEXT':
        case 'MTEXT':
          final PlotPoint? at = entity.insertion;
          if (at == null || entity.value.isEmpty) break;
          labels.add(
            _Label(
              at: PlotPoint(x: at.x * unit, y: -at.y * unit),
              text: entity.value,
            ),
          );
      }
    }

    // The biggest closed shape on SITE is the plot; the rest are outdoor areas.
    siteShapes.sort(
      (_ClosedShape a, _ClosedShape b) => b.area.compareTo(a.area),
    );
    final List<PlotPoint> boundary = siteShapes.isEmpty
        ? const <PlotPoint>[]
        : siteShapes.first.points;
    final List<_ClosedShape> zoneShapes = siteShapes.length > 1
        ? siteShapes.sublist(1)
        : const <_ClosedShape>[];

    final List<Room> rooms = <Room>[];
    for (final _ClosedShape shape in roomShapes) {
      final PlotRect rect = shape.bounds;
      if (rect.width < 0.5 || rect.height < 0.5) {
        notes.add('Skipped a room outline smaller than 0.5 m.');
        continue;
      }
      final _Label? label = _labelInside(labels, rect);
      final String rawName = label?.text ?? '';
      final (String name, RoomKind kind) = _nameAndKind(rawName, rooms.length);
      rooms.add(
        Room(
          id: 'rm_dxf_${rooms.length + 1}',
          name: name,
          kind: kind,
          x: rect.left,
          y: rect.top,
          width: rect.width,
          height: rect.height,
        ),
      );
    }

    final List<SiteZone> zones = <SiteZone>[];
    for (final _ClosedShape shape in zoneShapes) {
      final PlotRect rect = shape.bounds;
      final _Label? label = _labelInside(labels, rect);
      final SiteZoneKind kind = _zoneKind(label?.text);
      if (rect.width < kind.minimumSizeM || rect.height < kind.minimumSizeM) {
        notes.add(
          'Skipped a ${kind.label} area smaller than its minimum size.',
        );
        continue;
      }
      zones.add(
        SiteZone(
          id: 'zn_dxf_${zones.length + 1}',
          kind: kind,
          x: rect.left,
          y: rect.top,
          width: rect.width,
          height: rect.height,
        ),
      );
    }

    final List<Room> withOpenings = <Room>[];
    for (final Room room in rooms) {
      final List<RoomOpening> openings = <RoomOpening>[
        ..._doorsInto(room, doorArcs, unit, notes),
        ..._windowsInto(room, windowLines, unit, notes),
      ];
      withOpenings.add(
        openings.isEmpty ? room : room.copyWith(openings: openings),
      );
    }

    if (rooms.isEmpty && zones.isEmpty) {
      notes.add('No closed outlines found on the ROOMS or SITE layers.');
    }

    return _normalise(
      DxfPlanReadResult(
        rooms: withOpenings,
        zones: zones,
        boundary: boundary,
        notes: notes,
      ),
    );
  }

  static const String layerSite = 'SITE';
  static const String layerRooms = 'ROOMS';
  static const String layerDoors = 'DOORS';
  static const String layerWindows = 'WINDOWS';

  // --- openings -----------------------------------------------------------

  /// Door arcs carry the hinge (centre) and the clear width (radius).
  static List<RoomOpening> _doorsInto(
    Room room,
    List<DxfEntity> arcs,
    double unit,
    List<String> notes,
  ) {
    final List<RoomOpening> openings = <RoomOpening>[];
    for (final DxfEntity arc in arcs) {
      final PlotPoint? centre = arc.centre;
      final double? radius = arc.radius;
      if (centre == null || radius == null || radius <= 0) continue;
      final PlotPoint hinge = PlotPoint(
        x: centre.x * unit,
        y: -centre.y * unit,
      );
      final _WallHit? hit = _hit(room, hinge, 0);
      if (hit == null) continue;

      final RoomOpening? opening = _opening(
        room: room,
        hit: hit,
        width: radius * unit,
        kind: OpeningKind.door,
        notes: notes,
      );
      if (opening == null) continue;
      if (openings.any(
        (RoomOpening other) =>
            other.side == opening.side &&
            (other.offset - opening.offset).abs() < 0.05,
      )) {
        continue;
      }
      openings.add(opening);
    }
    return openings;
  }

  /// A window is two glass lines across the wall; both describe the same span,
  /// so the second one is dropped by the duplicate check.
  static List<RoomOpening> _windowsInto(
    Room room,
    List<DxfEntity> lines,
    double unit,
    List<String> notes,
  ) {
    final List<RoomOpening> openings = <RoomOpening>[];
    for (final DxfEntity line in lines) {
      final PlotPoint? start = line.start;
      final PlotPoint? end = line.end;
      if (start == null || end == null) continue;
      final PlotPoint a = PlotPoint(x: start.x * unit, y: -start.y * unit);
      final PlotPoint b = PlotPoint(x: end.x * unit, y: -end.y * unit);
      final double width = math.sqrt(
        math.pow(b.x - a.x, 2) + math.pow(b.y - a.y, 2),
      );
      if (width < 0.2) continue;

      final _WallHit? hit = _hit(
        room,
        PlotPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2),
        0,
      );
      if (hit == null) continue;

      // A window line spans the whole opening, so the wall hit is its centre.
      final RoomOpening? opening = _opening(
        room: room,
        hit: hit.shifted(-width / 2),
        width: width,
        kind: OpeningKind.window,
        notes: notes,
      );
      if (opening == null) continue;
      if (openings.any(
        (RoomOpening other) =>
            other.side == opening.side &&
            (other.offset - opening.offset).abs() < 0.05,
      )) {
        continue;
      }
      openings.add(opening);
    }
    return openings;
  }

  static RoomOpening? _opening({
    required Room room,
    required _WallHit hit,
    required double width,
    required OpeningKind kind,
    required List<String> notes,
  }) {
    final double wallLength = hit.side.togglesWidth ? room.width : room.height;
    if (width <= 0 || width > wallLength) {
      notes.add(
        'Dropped a ${kind.label.toLowerCase()} wider than the wall in '
        '${room.name}.',
      );
      return null;
    }
    // Slide the opening back inside the wall instead of rejecting the room:
    // foreign files draw jamb lines slightly outside the wall face.
    final double offset = hit.offset.clamp(0, math.max(wallLength - width, 0));
    if ((offset - hit.offset).abs() > 0.01) {
      notes.add(
        'Moved a ${kind.label.toLowerCase()} in ${room.name} back '
        'inside its wall.',
      );
    }
    return RoomOpening(
      id: 'op_dxf_${room.id}_${kind.name}_${(offset * 100).round()}',
      kind: kind,
      side: hit.side,
      offset: offset,
      width: width,
    );
  }

  /// Which wall of [room], if any, passes through [point].
  static _WallHit? _hit(Room room, PlotPoint point, double tolerance) {
    final double slack = math.max(wallToleranceM, tolerance);
    _WallHit? best;
    void consider(WallSide side, double wallY, double from, double length) {
      final bool horizontal = side.togglesWidth;
      final double perpendicular = horizontal
          ? (point.y - wallY).abs()
          : (point.x - wallY).abs();
      final double along = horizontal ? point.x - from : point.y - from;
      if (perpendicular > slack) return;
      if (along < -slack || along > length + slack) return;
      final double distance = perpendicular + (along < 0 ? -along : 0) * 0.5;
      if (best == null || distance < best!.distance) {
        best = _WallHit(side: side, offset: along, distance: distance);
      }
    }

    consider(WallSide.north, room.y, room.x, room.width);
    consider(WallSide.south, room.bottom, room.x, room.width);
    consider(WallSide.west, room.x, room.y, room.height);
    consider(WallSide.east, room.right, room.y, room.height);
    return best;
  }

  // --- labels -------------------------------------------------------------

  static _Label? _labelInside(List<_Label> labels, PlotRect rect) {
    _Label? best;
    double bestDistance = double.infinity;
    for (final _Label label in labels) {
      if (!rect.contains(label.at)) continue;
      final double distance =
          (label.at.x - rect.centreX).abs() + (label.at.y - rect.centreY).abs();
      if (distance < bestDistance) {
        bestDistance = distance;
        best = label;
      }
    }
    return best;
  }

  /// The exporter writes `Living 1 24.0m2`, so the trailing area is dropped and
  /// the leading word maps back to a [RoomKind].
  static (String, RoomKind) _nameAndKind(String raw, int index) {
    String name = raw;
    final int areaAt = name.indexOf(RegExp(r'\s+\d+(\.\d+)?\s*m2\s*$'));
    if (areaAt > 0) name = name.substring(0, areaAt);
    name = name.trim();
    if (name.isEmpty) return ('Room ${index + 1}', RoomKind.living);

    final String lower = name.toLowerCase();
    for (final RoomKind kind in RoomKind.values) {
      if (lower.startsWith(kind.label.toLowerCase())) return (name, kind);
    }
    return (name, RoomKind.living);
  }

  static SiteZoneKind _zoneKind(String? raw) {
    final String lower = (raw ?? '').toLowerCase();
    for (final SiteZoneKind kind in SiteZoneKind.values) {
      if (lower.startsWith(kind.label.toLowerCase())) return kind;
    }
    return SiteZoneKind.garden;
  }

  /// Slides the whole drawing so its top-left corner is the origin, using the
  /// plot outline when the file has one and the building extents otherwise.
  /// The importer maps that corner onto the project land.
  static DxfPlanReadResult _normalise(DxfPlanReadResult result) {
    List<PlotPoint> points = result.boundary;
    if (points.length < 3) {
      points = <PlotPoint>[
        for (final Room room in result.rooms) ...<PlotPoint>[
          PlotPoint(x: room.x, y: room.y),
          PlotPoint(x: room.right, y: room.bottom),
        ],
        for (final SiteZone zone in result.zones) ...<PlotPoint>[
          PlotPoint(x: zone.x, y: zone.y),
          PlotPoint(x: zone.right, y: zone.bottom),
        ],
      ];
    }
    if (points.isEmpty) return result;

    final PlotBounds bounds = PlotBounds.of(points);
    double shiftX(double x) => x - bounds.minX;
    double shiftY(double y) => y - bounds.minY;

    return DxfPlanReadResult(
      rooms: <Room>[
        for (final Room room in result.rooms)
          room.copyWith(x: shiftX(room.x), y: shiftY(room.y)),
      ],
      zones: <SiteZone>[
        for (final SiteZone zone in result.zones)
          zone.copyWith(x: shiftX(zone.x), y: shiftY(zone.y)),
      ],
      boundary: result.boundary.length < 3
          ? const <PlotPoint>[]
          : <PlotPoint>[
              for (final PlotPoint point in result.boundary)
                PlotPoint(x: shiftX(point.x), y: shiftY(point.y)),
            ],
      notes: result.notes,
    );
  }

  // --- parsing ------------------------------------------------------------

  static _DxfDrawing _parse(String source) {
    final List<_DxfPair> pairs = _pairs(source);
    if (pairs.isEmpty) {
      throw const DxfFormatException(
        'This file has no DXF group codes — it is not a DXF drawing.',
      );
    }

    double unitToMetres = 1;
    bool sawEntities = false;
    final List<DxfEntity> entities = <DxfEntity>[];
    final List<String> notes = <String>[];

    String section = '';
    int i = 0;
    while (i < pairs.length) {
      final _DxfPair pair = pairs[i];
      if (pair.code == 0 && pair.value.trim() == 'SECTION') {
        section = i + 1 < pairs.length ? pairs[i + 1].value.trim() : '';
        i += 2;
        continue;
      }
      if (pair.code == 0 && pair.value.trim() == 'ENDSEC') {
        section = '';
        i++;
        continue;
      }
      if (pair.code == 9 && pair.value.trim() == r'$INSUNITS') {
        // 1 inch, 2 feet, 4 mm, 5 cm, 6 m; anything else is left as metres.
        final int? insunits = i + 1 < pairs.length
            ? int.tryParse(pairs[i + 1].value.trim())
            : null;
        unitToMetres = switch (insunits) {
          1 => 0.0254,
          2 => 0.3048,
          4 => 0.001,
          5 => 0.01,
          6 => 1,
          _ => 1,
        };
        if (unitToMetres != 1) {
          notes.add('Drawing units detected and converted to metres.');
        }
        i += 2;
        continue;
      }
      if (section == 'ENTITIES' && pair.code == 0) {
        sawEntities = true;
        final String type = pair.value.trim();
        if (type == 'ENDSEC') {
          section = '';
          i++;
          continue;
        }
        if (type == 'SEQEND' || type == 'VERTEX') {
          // Leftover from a polyline whose vertices were already folded in.
          i++;
          continue;
        }
        final int next = _nextEntityStart(pairs, i + 1);
        final List<_DxfPair> body = pairs.sublist(i + 1, next);
        final DxfEntity entity = DxfEntity(
          type,
          _layerOf(body),
          body.where((_DxfPair p) => p.code != 0).toList(growable: false),
        );
        if (type == 'POLYLINE') {
          // Vertices follow as separate VERTEX entities until SEQEND.
          int cursor = next;
          while (cursor < pairs.length) {
            final _DxfPair head = pairs[cursor];
            if (head.code != 0) {
              cursor++;
              continue;
            }
            final String vertexType = head.value.trim();
            if (vertexType == 'VERTEX') {
              final int vertexEnd = _nextEntityStart(pairs, cursor + 1);
              final List<_DxfPair> vertexBody = pairs.sublist(
                cursor + 1,
                vertexEnd,
              );
              final double? x = _firstNumber(vertexBody, 10);
              final double? y = _firstNumber(vertexBody, 20);
              if (x != null && y != null) {
                entity.points.add(PlotPoint(x: x, y: y));
              }
              cursor = vertexEnd;
              continue;
            }
            break;
          }
          i = cursor;
        } else if (type == 'LWPOLYLINE') {
          final List<double> xs = <double>[];
          final List<double> ys = <double>[];
          for (final _DxfPair item in body) {
            final double? value = double.tryParse(item.value.trim());
            if (value == null) continue;
            if (item.code == 10) xs.add(value);
            if (item.code == 20) ys.add(value);
          }
          for (int v = 0; v < math.min(xs.length, ys.length); v++) {
            entity.points.add(PlotPoint(x: xs[v], y: ys[v]));
          }
          i = next;
        } else {
          i = next;
        }
        entities.add(entity);
        continue;
      }
      i++;
    }

    if (!sawEntities) {
      throw const DxfFormatException(
        'No ENTITIES section found. Drawings saved as DXF binary (not ASCII) '
        'have to be re-saved as ASCII DXF.',
      );
    }

    final int ignored = entities
        .where(
          (DxfEntity e) => !const <String>{
            'LINE',
            'ARC',
            'TEXT',
            'MTEXT',
            'POLYLINE',
            'LWPOLYLINE',
          }.contains(e.type),
        )
        .length;
    if (ignored > 0) {
      notes.add('Ignored $ignored entity type(s) the plan view does not use.');
    }

    return _DxfDrawing(
      entities: entities,
      unitToMetres: unitToMetres,
      notes: notes,
    );
  }

  /// Group codes are one per line, values the next line: the whole format.
  /// A non-numeric line means the file was mangled, so the scanner resyncs
  /// instead of throwing the rest away.
  static List<_DxfPair> _pairs(String source) {
    final List<String> lines = source.split(RegExp(r'\r\n|\r|\n'));
    final List<_DxfPair> pairs = <_DxfPair>[];
    int i = 0;
    while (i < lines.length) {
      final int? code = int.tryParse(lines[i].trim());
      if (code == null || i + 1 >= lines.length) {
        i++;
        continue;
      }
      pairs.add(_DxfPair(code, lines[i + 1]));
      i += 2;
    }
    return pairs;
  }

  static int _nextEntityStart(List<_DxfPair> pairs, int from) {
    for (int i = from; i < pairs.length; i++) {
      if (pairs[i].code == 0) return i;
    }
    return pairs.length;
  }

  static String _layerOf(List<_DxfPair> body) {
    for (final _DxfPair pair in body) {
      if (pair.code == 8) return pair.value.trim().toUpperCase();
    }
    return '0';
  }

  static double? _firstNumber(List<_DxfPair> body, int code) {
    for (final _DxfPair pair in body) {
      if (pair.code == code) return double.tryParse(pair.value.trim());
    }
    return null;
  }
}

class _DxfPair {
  const _DxfPair(this.code, this.value);

  final int code;
  final String value;
}

class _DxfDrawing {
  const _DxfDrawing({
    required this.entities,
    required this.unitToMetres,
    required this.notes,
  });

  final List<DxfEntity> entities;
  final double unitToMetres;
  final List<String> notes;
}

class _ClosedShape {
  _ClosedShape(this.points);

  final List<PlotPoint> points;

  PlotRect get bounds {
    double minX = points.first.x, maxX = points.first.x;
    double minY = points.first.y, maxY = points.first.y;
    for (final PlotPoint point in points) {
      minX = math.min(minX, point.x);
      maxX = math.max(maxX, point.x);
      minY = math.min(minY, point.y);
      maxY = math.max(maxY, point.y);
    }
    return PlotRect(
      left: minX,
      top: minY,
      width: maxX - minX,
      height: maxY - minY,
    );
  }

  /// Shoelace area of the polygon, used to pick the plot outline.
  double get area {
    double sum = 0;
    for (int i = 0; i < points.length; i++) {
      final PlotPoint a = points[i];
      final PlotPoint b = points[(i + 1) % points.length];
      sum += a.x * b.y - b.x * a.y;
    }
    return sum.abs() / 2;
  }
}

class _WallHit {
  const _WallHit({
    required this.side,
    required this.offset,
    required this.distance,
  });

  final WallSide side;
  final double offset;
  final double distance;

  _WallHit shifted(double by) =>
      _WallHit(side: side, offset: offset + by, distance: distance);
}

class _Label {
  const _Label({required this.at, required this.text});

  final PlotPoint at;
  final String text;
}

/// Axis-aligned rectangle in plot space, the shape every imported room has.
class PlotRect {
  const PlotRect({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;
  double get bottom => top + height;
  double get centreX => left + width / 2;
  double get centreY => top + height / 2;

  bool contains(PlotPoint point) =>
      point.x >= left &&
      point.x <= right &&
      point.y >= top &&
      point.y <= bottom;
}
