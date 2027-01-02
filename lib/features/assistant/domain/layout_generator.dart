import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' show immutable;

import '../../../core/geometry/plot_geometry.dart';
import '../../design/domain/building_rules.dart';
import '../../design/domain/entities/floor_plan.dart';
import '../../design/domain/entities/room.dart';
import '../../design/domain/entities/site_zone.dart';
import '../../projects/domain/entities/land_plot.dart';
import 'entities/design_brief.dart';

/// Result of one generation pass: the plan plus everything the UI needs to
/// explain how it was produced.
@immutable
class LayoutDraft {
  const LayoutDraft({
    required this.plan,
    required this.brief,
    required this.footprintAreaSqm,
    this.notes = const <String>[],
  });

  final FloorPlan plan;
  final DesignBrief brief;
  final double footprintAreaSqm;
  final List<String> notes;

  bool get isEmpty => plan.isEmpty;
}

/// Turns a [DesignBrief] into a complete floor plan inside a saved boundary.
///
/// The engine is deterministic pure Dart: no network, no randomness. That makes
/// demo mode reproducible, the proposal unit-testable, and gives the OpenAI path
/// a sane fallback when the model answers with something that does not fit.
///
/// Geometry approach: the footprint is split into a **public band** facing the
/// street (living, kitchen, garage, office), a **corridor spine** and a private
/// band at the back (bedrooms, bathrooms). Each band is filled with a squarified
/// treemap of the requested room areas, so rooms tile the footprint exactly — no
/// overlaps, no gaps, every wall shared. Split lines are snapped to the same
/// 0.25 m grid the canvas uses and kept far enough from the edges that no room
/// ends up as a sliver. Doors are then cut into the wall each room shares with
/// the room it opens off, which is what makes a corridor worth having.
class LayoutGenerator {
  const LayoutGenerator._();

  /// Drawing grid, identical to `FloorPlanController.snapStepM`.
  static const double gridStepM = 0.25;

  /// Door/window placement keeps this much clear of each wall end.
  static const double _wallMarginM = BuildingRules.openingEndMarginM + 0.05;

  /// Extra safety on top of the legal setback so a snapped edge can never drift
  /// inside the boundary.
  static const double _insetM = BuildingRules.boundarySetbackM + gridStepM;

  /// Share of the footprint given over to walls and circulation.
  static const double _circulationFactor = 1.12;

  /// Corridor clear width. The legal minimum side is 1.5 m, so a spine this
  /// wide passes `BuildingRules` exactly.
  static const double corridorWidthM = BuildingRules.minRoomSideM;

  /// A band thinner than this is not worth splitting into rooms.
  static const double _minBandHeightM = 2.5;

  /// Nobody wants a room shallower than this, even when the rules allow 1.5 m.
  static const double _minRoomDepth = BuildingRules.minRoomSideM * 1.2;

  /// Rooms are kept above the rule minimum so rounding cannot push them under.
  static const double _minRoomArea = BuildingRules.minRoomAreaSqm * 1.15;

  /// Smallest rectangle worth calling a building envelope.
  static const double _minFootprintM = 4;

  static const double _eps = 0.02;

  static LayoutDraft generate({
    required LandPlot land,
    required DesignBrief brief,
  }) {
    final List<String> notes = <String>[...brief.notes];
    final List<PlotPoint> boundary = land.corners;

    if (boundary.length < 3 || land.areaSqm <= 0) {
      return LayoutDraft(
        plan: FloorPlan.empty,
        brief: brief,
        footprintAreaSqm: 0,
        notes: <String>[...notes, 'The land boundary is missing.'],
      );
    }

    final PlotBounds bounds = PlotBounds.of(boundary);
    final double left = _ceilToGrid(bounds.minX + _insetM);
    final double top = _ceilToGrid(bounds.minY + _insetM);
    final double right = _floorToGrid(bounds.maxX - _insetM);
    final double bottom = _floorToGrid(bounds.maxY - _insetM);
    final double buildableW = right - left;
    final double buildableH = bottom - top;

    if (buildableW < _minFootprintM || buildableH < _minFootprintM) {
      return LayoutDraft(
        plan: FloorPlan.empty,
        brief: brief,
        footprintAreaSqm: 0,
        notes: <String>[
          ...notes,
          'The plot is too small to build on after the '
              '${BuildingRules.boundarySetbackM.toStringAsFixed(1)} m setback.',
        ],
      );
    }

    // Building envelope: the whole buildable rectangle for rectangular plots,
    // the largest inscribed rectangle for irregular ones.
    final _Box buildable = _Box(left, top, buildableW, buildableH);
    final _Box? envelope = _boxInside(buildable, boundary)
        ? buildable
        : _largestInscribedRect(boundary, buildable);
    if (envelope == null) {
      return LayoutDraft(
        plan: FloorPlan.empty,
        brief: brief,
        footprintAreaSqm: 0,
        notes: <String>[
          ...notes,
          'The boundary shape leaves no rectangular building envelope.',
        ],
      );
    }

    final List<_Request> requests = _expand(brief.requirements);
    final int corridorIndex = _corridorIndexFor(requests);
    final int roomBudget = corridorIndex >= 0
        ? BuildingRules.maxRooms - 1
        : BuildingRules.maxRooms;
    while (requests.length > roomBudget) {
      if (!_dropOne(requests, notes)) break;
    }
    if (requests.isEmpty) {
      return LayoutDraft(
        plan: FloorPlan.empty,
        brief: brief,
        footprintAreaSqm: 0,
        notes: <String>[...notes, 'The request did not name any rooms.'],
      );
    }

    final double maxFootprint = math.min(
      land.areaSqm * BuildingRules.maxCoverageRatio,
      envelope.w * envelope.h * 0.85,
    );
    final _Programme programme = _fitProgramme(requests, maxFootprint, notes);

    // Footprint: landscape by default, then fitted to the envelope.
    double w = math.sqrt(programme.footprintArea * 1.45);
    double h = programme.footprintArea / w;
    if (h > envelope.h) {
      h = envelope.h;
      w = programme.footprintArea / h;
    }
    if (w > envelope.w) {
      w = envelope.w;
      h = programme.footprintArea / w;
    }
    w = _floorToGrid(math.min(w, envelope.w));
    h = _floorToGrid(math.min(h, envelope.h));

    if (w < _minFootprintM || h < _minFootprintM) {
      return LayoutDraft(
        plan: FloorPlan.empty,
        brief: brief,
        footprintAreaSqm: 0,
        notes: <String>[
          ...notes,
          'Not enough clear land for a building after the setbacks.',
        ],
      );
    }

    // Centred across the plot, pushed to the back so the front yard stays
    // usable for the entrance and the garden.
    final _Box footprint = _Box(
      _floorToGrid(envelope.x + (envelope.w - w) / 2),
      _floorToGrid(envelope.y + (envelope.h - h) * 0.2),
      w,
      h,
    );

    final _Placement placement = _placeRooms(
      footprint,
      envelope,
      programme.footprintArea,
      programme.requests,
      programme.areas,
      corridorIndex,
    );
    final _Box building = placement.footprint;
    final double footprintArea = building.w * building.h;
    if (placement.hasCorridor) {
      notes.add(
        'A ${corridorWidthM.toStringAsFixed(1)} m corridor runs between '
        'the living side and the bedrooms, so every private room opens onto '
        'circulation instead of another room.',
      );
    }

    final List<Room> rooms = <Room>[];
    final Map<RoomKind, int> counters = <RoomKind, int>{};
    for (int i = 0; i < placement.requests.length; i++) {
      final _Request request = placement.requests[i];
      final _Box box = placement.rooms[i];
      final int index = (counters[request.kind] ?? 0) + 1;
      counters[request.kind] = index;
      rooms.add(
        Room(
          id: 'ai_r$i',
          name: _roomName(request.kind, index),
          kind: request.kind,
          x: box.x,
          y: box.y,
          width: box.w,
          height: box.h,
        ),
      );
    }

    final List<Room> withOpenings = rooms
        .map(
          (Room room) => room.copyWith(
            openings: _openings(room: room, rooms: rooms, footprint: building),
          ),
        )
        .toList(growable: false);

    final FloorPlan plan = FloorPlan(
      rooms: withOpenings,
      zones: _zones(building, envelope, withOpenings, boundary),
    );

    return LayoutDraft(
      plan: plan,
      brief: brief,
      footprintAreaSqm: _round(footprintArea),
      notes: notes,
    );
  }

  /// Fits the programme to the plot: optional rooms are dropped, then every
  /// room is scaled down but never below the legal minimum area.
  static _Programme _fitProgramme(
    List<_Request> requests,
    double maxFootprint,
    List<String> notes,
  ) {
    List<double> areas = const <double>[];
    double footprintArea = 0;

    while (true) {
      final double total = _sumAreas(
        requests.map((_Request r) => r.area).toList(growable: false),
      );
      final double scale = math.min(
        1.0,
        maxFootprint / (total * _circulationFactor),
      );
      areas = requests
          .map((_Request r) => math.max(r.area * scale, _minRoomArea))
          .toList(growable: false);
      footprintArea = _sumAreas(areas) * _circulationFactor;
      if (footprintArea <= maxFootprint + 0.01) break;
      if (!_dropOne(requests, notes)) break;
    }

    if (areas.any((double area) => area <= _minRoomArea + 0.001)) {
      notes.add(
        'Some rooms are at the minimum legal size to keep the '
        'footprint inside the plot.',
      );
    }

    return _Programme(
      requests: requests,
      areas: areas,
      footprintArea: footprintArea,
    );
  }

  /// Removes the least important remaining room. Returns false when only the
  /// core of the plan is left.
  static bool _dropOne(List<_Request> requests, List<String> notes) {
    int candidate = requests.length - 1;
    while (candidate >= 0 && requests[candidate].essential) {
      candidate--;
    }

    if (candidate < 0) {
      final int extraBedroom = requests.lastIndexWhere(
        (_Request r) => r.kind == RoomKind.bedroom,
      );
      final int bedroomCount = requests
          .where((_Request r) => r.kind == RoomKind.bedroom)
          .length;
      if (extraBedroom < 0 || bedroomCount <= 2) return false;
      notes.add('Removed one bedroom to keep the footprint inside the plot.');
      requests.removeAt(extraBedroom);
      return true;
    }

    notes.add(
      'The plot cannot carry ${_describe(requests[candidate])}, so it '
      'was left out of this proposal.',
    );
    requests.removeAt(candidate);
    return true;
  }

  // --- envelope ----------------------------------------------------------

  /// Largest axis-aligned rectangle that fits inside an irregular boundary.
  ///
  /// Scans candidate bands on a coarse grid; good enough for the grid-snapped
  /// polygons the land editor produces, and it only runs when the plain
  /// bounding box does not fit.
  static _Box? _largestInscribedRect(List<PlotPoint> boundary, _Box bounds) {
    const double step = 0.5;
    const double minSide = 4;
    _Box? best;

    for (
      double y0 = bounds.y;
      y0 + minSide <= bounds.bottom + _eps;
      y0 += step
    ) {
      for (double y1 = y0 + minSide; y1 <= bounds.bottom + _eps; y1 += step) {
        double runStart = 0;
        bool inRun = false;
        double bestStart = 0;
        double bestEnd = 0;

        for (double x = bounds.x; x + step <= bounds.right + _eps; x += step) {
          final bool inside = _rectInside(x, y0, x + step, y1, boundary);
          if (inside) {
            if (!inRun) {
              inRun = true;
              runStart = x;
            }
            if (x + step - runStart > bestEnd - bestStart) {
              bestStart = runStart;
              bestEnd = x + step;
            }
          } else {
            inRun = false;
          }
        }

        if (bestEnd - bestStart < minSide) continue;
        final double area = (bestEnd - bestStart) * (y1 - y0);
        if (best != null && area <= best.w * best.h) continue;

        final double x0 = _ceilToGrid(bestStart);
        final double x1 = _floorToGrid(bestEnd);
        final double ny0 = _ceilToGrid(y0);
        final double ny1 = _floorToGrid(y1);
        if (x1 - x0 < minSide || ny1 - ny0 < minSide) continue;
        best = _Box(x0, ny0, x1 - x0, ny1 - ny0);
      }
    }
    return best;
  }

  /// Rectangle test with corner and centre probes, which is enough for the
  /// orthogonal polygons the app can store.
  static bool _rectInside(
    double x0,
    double y0,
    double x1,
    double y1,
    List<PlotPoint> boundary,
  ) {
    final List<PlotPoint> probes = <PlotPoint>[
      PlotPoint(x: x0, y: y0),
      PlotPoint(x: x1, y: y0),
      PlotPoint(x: x1, y: y1),
      PlotPoint(x: x0, y: y1),
      PlotPoint(x: (x0 + x1) / 2, y: (y0 + y1) / 2),
    ];
    return probes.every((PlotPoint p) => polygonContainsPoint(boundary, p));
  }

  static bool _boxInside(_Box box, List<PlotPoint> boundary) {
    const double probe = 0.02;
    return _rectInside(
      box.x + probe,
      box.y + probe,
      box.right - probe,
      box.bottom - probe,
      boundary,
    );
  }

  // --- rooms -------------------------------------------------------------

  /// Expands counts into individual rooms.
  ///
  /// Only the first bathroom and the first two bedrooms count as essential: a
  /// small plot should lose the third bathroom before it loses the kitchen.
  static List<_Request> _expand(List<RoomRequirement> requirements) {
    final List<_Request> requests = <_Request>[];
    for (final RoomRequirement requirement in requirements) {
      for (int i = 0; i < requirement.count; i++) {
        final bool essential =
            requirement.essential &&
            switch (requirement.kind) {
              RoomKind.bathroom => i == 0,
              RoomKind.bedroom => i < 2,
              _ => true,
            };
        requests.add(
          _Request(
            kind: requirement.kind,
            area: requirement.targetAreaSqm,
            essential: essential,
          ),
        );
      }
    }
    return requests;
  }

  static String _roomName(RoomKind kind, int index) => switch (kind) {
    RoomKind.living => index == 1 ? 'Living' : 'Living $index',
    RoomKind.kitchen => index == 1 ? 'Kitchen' : 'Kitchen $index',
    RoomKind.bedroom => 'Bedroom $index',
    RoomKind.bathroom => 'Bathroom $index',
    RoomKind.office => index == 1 ? 'Office' : 'Office $index',
    RoomKind.garage => index == 1 ? 'Garage' : 'Garage $index',
    RoomKind.corridor => 'Corridor',
  };

  static String _describe(_Request request) => request.kind == RoomKind.garage
      ? 'a garage'
      : 'the ${request.kind.label.toLowerCase()}';

  // --- openings ----------------------------------------------------------

  /// Cuts a door into the wall a room shares with what it opens off, and a
  /// window into its longest outside wall.
  ///
  /// Doors are placed on the *shared* segment of the wall, so a bedroom door
  /// really lands on the corridor and a kitchen door really lands on the living
  /// room. The living room also gets an entrance door on the street side.
  static List<RoomOpening> _openings({
    required Room room,
    required List<Room> rooms,
    required _Box footprint,
  }) {
    final List<RoomOpening> openings = <RoomOpening>[];
    final Set<WallSide> exterior = <WallSide>{
      if ((room.y - footprint.y).abs() < _eps) WallSide.north,
      if ((room.right - footprint.right).abs() < _eps) WallSide.east,
      if ((room.bottom - footprint.bottom).abs() < _eps) WallSide.south,
      if ((room.x - footprint.x).abs() < _eps) WallSide.west,
    };

    final double doorWidth = switch (room.kind) {
      RoomKind.living => 1.1,
      RoomKind.bathroom || RoomKind.office => 0.8,
      RoomKind.garage => 1.2,
      RoomKind.corridor => 0.9,
      _ => 0.9,
    };

    bool placedInterior = false;
    for (final Room target in _doorTargets(room, rooms)) {
      final _SharedWall? shared = _sharedWall(room, target);
      if (shared == null) continue;
      final RoomOpening? door = _placeAt(
        room,
        shared.side,
        OpeningKind.door,
        doorWidth,
        shared.start,
        shared.end,
      );
      if (door == null) continue;
      openings.add(door);
      placedInterior = true;
      break;
    }

    // The living room opens to the street: the entrance is in the south wall,
    // which is the side the garden and entrance zone sit on.
    if (room.kind == RoomKind.living && exterior.contains(WallSide.south)) {
      final RoomOpening? entrance = _placeAt(
        room,
        WallSide.south,
        OpeningKind.door,
        1.2,
        room.x,
        room.right,
      );
      if (entrance != null &&
          !openings.any((RoomOpening o) => o.side == WallSide.south)) {
        openings.add(entrance);
      }
    }

    if (!placedInterior && openings.isEmpty) {
      // Nothing to open onto (single-room plan): face the middle of the plan.
      final _Point centre = _Point(
        footprint.x + footprint.w / 2,
        footprint.y + footprint.h / 2,
      );
      final RoomOpening? door = _place(
        room,
        _doorSide(room, centre, exterior),
        OpeningKind.door,
        doorWidth,
      );
      if (door != null) openings.add(door);
    }

    final Set<WallSide> doorSides = openings
        .map((RoomOpening o) => o.side)
        .toSet();
    final List<WallSide> windowSides =
        exterior
            .where((WallSide side) => !doorSides.contains(side))
            .toList(growable: false)
          ..sort(
            (WallSide a, WallSide b) =>
                room.wallLength(b).compareTo(room.wallLength(a)),
          );

    if (windowSides.isNotEmpty && room.kind != RoomKind.corridor) {
      final WallSide side = windowSides.first;
      final double wall = room.wallLength(side);
      final double width = switch (room.kind) {
        RoomKind.bathroom => 0.6,
        RoomKind.kitchen => math.min(wall * 0.35, 1.2),
        RoomKind.living => math.min(wall * 0.45, 2.4),
        RoomKind.garage => math.min(wall * 0.5, 2.4),
        _ => math.min(wall * 0.4, 1.8),
      };
      final RoomOpening? window = _place(room, side, OpeningKind.window, width);
      if (window != null) openings.add(window);
    }

    return openings;
  }

  /// Rooms this one should open off, best first.
  ///
  /// Bedrooms and bathrooms open onto the corridor — that is the whole point of
  /// having one — while the public rooms open off the living room. Anything
  /// else is a last resort so no room ends up without a door.
  static List<Room> _doorTargets(Room room, List<Room> rooms) {
    bool notSelf(Room other) => other.id != room.id;
    final bool private =
        room.kind == RoomKind.bedroom || room.kind == RoomKind.bathroom;
    final List<Room> corridor = rooms
        .where((Room r) => notSelf(r) && r.kind == RoomKind.corridor)
        .toList(growable: false);
    final List<Room> living = rooms
        .where((Room r) => notSelf(r) && r.kind == RoomKind.living)
        .toList(growable: false);
    final List<Room> rest = rooms
        .where(
          (Room r) =>
              notSelf(r) &&
              r.kind != RoomKind.living &&
              r.kind != RoomKind.corridor,
        )
        .toList(growable: false);

    return private
        ? <Room>[...corridor, ...living, ...rest]
        : <Room>[...living, ...corridor, ...rest];
  }

  /// The stretch of wall two rooms have in common, in [room]'s own wall
  /// coordinates, or null when fewer than a door width of wall is shared.
  static _SharedWall? _sharedWall(Room room, Room other) {
    const double overlapNeeded = BuildingRules.minDoorWidthM + 0.3;

    _SharedWall? build(WallSide side, double start, double end) {
      final double from = math.max(start, 0);
      final double to = math.min(end, room.wallLength(side));
      if (to - from < overlapNeeded) return null;
      return _SharedWall(side, _round(from), _round(to));
    }

    // North/south neighbours share a length of wall in x.
    final double xStart = math.max(room.x, other.x);
    final double xEnd = math.min(room.right, other.right);
    if ((room.y - other.bottom).abs() < _eps) {
      return build(WallSide.north, xStart - room.x, xEnd - room.x);
    }
    if ((room.bottom - other.y).abs() < _eps) {
      return build(WallSide.south, xStart - room.x, xEnd - room.x);
    }

    // East/west neighbours share a length of wall in y.
    final double yStart = math.max(room.y, other.y);
    final double yEnd = math.min(room.bottom, other.bottom);
    if ((room.x - other.right).abs() < _eps) {
      return build(WallSide.west, yStart - room.y, yEnd - room.y);
    }
    if ((room.right - other.x).abs() < _eps) {
      return build(WallSide.east, yStart - room.y, yEnd - room.y);
    }

    return null;
  }

  static WallSide _doorSide(Room room, _Point anchor, Set<WallSide> exterior) {
    final double dx = anchor.x - (room.x + room.width / 2);
    final double dy = anchor.y - (room.y + room.height / 2);
    if (dx.abs() >= dy.abs()) {
      return dx >= 0 ? WallSide.east : WallSide.west;
    }
    return dy >= 0 ? WallSide.south : WallSide.north;
  }

  /// Centres an opening on [side], shrinking it when the wall is short, and
  /// keeps it inside [from]..[to] so a door on a shared wall stays in the
  /// shared part.
  static RoomOpening? _place(
    Room room,
    WallSide side,
    OpeningKind kind,
    double width, {
    double? from,
    double? to,
  }) =>
      _placeAt(room, side, kind, width, from ?? 0, to ?? room.wallLength(side));

  static RoomOpening? _placeAt(
    Room room,
    WallSide side,
    OpeningKind kind,
    double width,
    double from,
    double to,
  ) {
    final double wall = room.wallLength(side);
    final double start = from.clamp(0, wall);
    final double end = to.clamp(start, wall);
    final double span = end - start;
    final double usable = math.min(span, wall - _wallMarginM * 2);
    if (usable <= 0) return null;

    final double minWidth = kind == OpeningKind.door
        ? BuildingRules.minDoorWidthM
        : BuildingRules.minWindowWidthM;
    final double maxWidth = kind == OpeningKind.door
        ? BuildingRules.maxDoorWidthM
        : BuildingRules.maxWindowWidthM;

    double finalWidth = math.min(width, math.min(usable, maxWidth));
    if (finalWidth < minWidth) return null;
    finalWidth = _round(finalWidth);

    final double centred = start + (span - finalWidth) / 2;
    final double offset = _round(
      centred.clamp(
        _wallMarginM,
        math.max(_wallMarginM, wall - finalWidth - _wallMarginM),
      ),
    );

    return RoomOpening(
      id: 'ai_o_${room.id}_${kind.name}_${side.name}',
      kind: kind,
      side: side,
      offset: offset,
      width: finalWidth,
      sillHeight: kind == OpeningKind.window ? BuildingDefaults.windowSillM : 0,
    );
  }

  // --- outdoor areas -----------------------------------------------------

  /// A garden band in front of the building and a drive beside a garage, only
  /// where the clear land is genuinely big enough and stays inside the plot.
  static List<SiteZone> _zones(
    _Box footprint,
    _Box envelope,
    List<Room> rooms,
    List<PlotPoint> boundary,
  ) {
    final List<SiteZone> zones = <SiteZone>[];

    void add(String id, SiteZoneKind kind, _Box box) {
      if (box.w < kind.minimumSizeM || box.h < kind.minimumSizeM) return;
      if (!_boxInside(box, boundary)) return;
      final bool onBuilding =
          box.x < footprint.right &&
          footprint.x < box.right &&
          box.y < footprint.bottom &&
          footprint.y < box.bottom;
      if (onBuilding) return;
      zones.add(
        SiteZone(
          id: id,
          kind: kind,
          x: box.x,
          y: box.y,
          width: box.w,
          height: box.h,
        ),
      );
    }

    final double southStrip = envelope.bottom - footprint.bottom;
    add(
      'ai_z_garden',
      SiteZoneKind.garden,
      _Box(
        footprint.x,
        footprint.bottom,
        footprint.w,
        _floorToGrid(math.min(southStrip, 4)),
      ),
    );

    final bool hasGarage = rooms.any(
      (Room room) => room.kind == RoomKind.garage,
    );
    if (hasGarage) {
      final double westStrip = footprint.x - envelope.x;
      add(
        'ai_z_drive',
        SiteZoneKind.driveway,
        _Box(
          _floorToGrid(math.max(envelope.x, footprint.x - 3)),
          footprint.y,
          _floorToGrid(math.min(westStrip, 3)),
          _floorToGrid(math.min(footprint.h, 6)),
        ),
      );
    }

    return zones;
  }

  // --- placement ---------------------------------------------------------

  /// Index where the private rooms start (bedrooms, bathrooms), i.e. where the
  /// corridor belongs — or -1 when the plan does not need one.
  ///
  /// A spine only pays for itself when there is a public side and a private
  /// side to separate, and enough rooms for a run of doors to be worth it.
  static int _corridorIndexFor(List<_Request> requests) {
    if (requests.length < 4) return -1;
    int first = -1;
    int publicRooms = 0;
    int privateRooms = 0;
    for (int i = 0; i < requests.length; i++) {
      final bool isPrivate = _isPrivate(requests[i].kind);
      if (isPrivate) {
        first = first < 0 ? i : first;
        privateRooms++;
      } else {
        publicRooms++;
      }
    }
    if (first <= 0 || publicRooms == 0 || privateRooms == 0) return -1;
    return first;
  }

  static bool _isPrivate(RoomKind kind) =>
      kind == RoomKind.bedroom || kind == RoomKind.bathroom;

  /// Fills the footprint with rooms, widening the building (and finally cutting
  /// its height) until every room clears the minimum side. A tall band can
  /// squeeze a bathroom to 1.25 m wide even though its area is right, and the
  /// corridor makes that easier to hit, so the search matters.
  ///
  /// If a corridor plan never comes out legal, the corridor is dropped and the
  /// plan is filled as one block instead of failing.
  static _Placement _placeRooms(
    _Box footprint,
    _Box envelope,
    double targetArea,
    List<_Request> requests,
    List<double> areas,
    int corridorIndex,
  ) {
    if (corridorIndex >= 0) {
      final _Placement banded = _searchPlacement(
        footprint,
        envelope,
        targetArea,
        requests,
        areas,
        corridorIndex,
      );
      if (_roomsFit(banded.rooms)) return banded;
    }

    return _searchPlacement(
      footprint,
      envelope,
      targetArea,
      requests,
      areas,
      -1,
    );
  }

  /// Tries candidate building proportions, nearest the ideal aspect first, and
  /// keeps the first that produces only legal rooms. Widening alone is not
  /// enough once the plan is banded: a band can be too shallow, and the fix for
  /// that is a narrower (taller) building, not a wider one.
  static _Placement _searchPlacement(
    _Box footprint,
    _Box envelope,
    double targetArea,
    List<_Request> requests,
    List<double> areas,
    int corridorIndex,
  ) {
    final double idealWidth = math.sqrt(targetArea * 1.45);
    _Placement? legal;
    _Placement? comfortable;

    for (int step = 0; step <= 24; step++) {
      for (final int sign in const <int>[1, -1]) {
        if (step == 0 && sign < 0) continue;
        final double width = _floorToGrid(idealWidth + sign * step * gridStepM);
        if (width < 5 || width > envelope.w) continue;
        final double height = _floorToGrid(targetArea / width);
        if (height < _minFootprintM || height > envelope.h) continue;

        final _Box box = _Box(
          _floorToGrid(envelope.x + (envelope.w - width) / 2),
          footprint.y,
          width,
          height,
        );
        final _Placement placement = _layoutFor(
          box,
          requests,
          areas,
          corridorIndex,
        );
        // A banded request that came back unbanded means the footprint cannot
        // hold a corridor at this proportion, so try the next one.
        if (corridorIndex >= 0 && !placement.hasCorridor) continue;
        comfortable ??= _roomsComfortable(placement.rooms) ? placement : null;
        legal ??= _roomsFit(placement.rooms) ? placement : null;
        if (comfortable != null) return comfortable;
      }
    }

    // Nothing was comfortable: fall back to the first legal plan, and if there
    // is none, to the ideal proportion so the caller still has something to
    // show (the rules panel will flag whatever is wrong with it).
    return legal ?? _layoutFor(footprint, requests, areas, -1);
  }

  /// Public band at the street side (living, kitchen, garage, office), private
  /// block at the back split by a corridor that runs from the public band to
  /// the rear wall.
  ///
  /// The spine is vertical on purpose: every private room then sits beside it,
  /// so a bedroom never has to be crossed to reach another bedroom — which is
  /// what a single horizontal spine ends up forcing once there are more than
  /// four private rooms.
  static _Placement _layoutFor(
    _Box footprint,
    List<_Request> requests,
    List<double> areas,
    int corridorIndex,
  ) {
    if (corridorIndex < 0) {
      return _Placement(
        footprint: footprint,
        requests: requests,
        rooms: _partitionFor(footprint, areas),
        hasCorridor: false,
      );
    }

    final List<double> publicAreas = areas.sublist(0, corridorIndex);
    final List<double> privateAreas = areas.sublist(corridorIndex);
    final double publicArea = _sumAreas(publicAreas);
    final double privateArea = _sumAreas(privateAreas);
    final double totalArea = publicArea + privateArea;

    final double publicH = _floorToGrid(footprint.h * publicArea / totalArea);
    final double privateH = _round(footprint.h - publicH);
    if (publicH < _minBandHeightM ||
        privateH < _minBandHeightM + corridorWidthM) {
      return _Placement(
        footprint: footprint,
        requests: requests,
        rooms: _partitionFor(footprint, areas),
        hasCorridor: false,
      );
    }

    final _Box privateBlock = _Box(
      footprint.x,
      footprint.y,
      footprint.w,
      privateH,
    );
    final _Box publicBlock = _Box(
      footprint.x,
      footprint.y + privateH,
      footprint.w,
      publicH,
    );

    final double columnSpace = footprint.w - corridorWidthM;
    if (columnSpace < _minBandHeightM * 2) {
      return _Placement(
        footprint: footprint,
        requests: requests,
        rooms: _partitionFor(footprint, areas),
        hasCorridor: false,
      );
    }

    // Deal the private rooms to the two columns, keeping the room counts and
    // then the areas level: the brief lists bedrooms before bathrooms, so this
    // spreads the small rooms instead of stacking them all on one side.
    final List<int> west = <int>[];
    final List<int> east = <int>[];
    double westArea = 0;
    double eastArea = 0;
    for (int i = 0; i < privateAreas.length; i++) {
      final bool westLighter =
          west.length < east.length ||
          (west.length == east.length && westArea <= eastArea);
      if (westLighter) {
        west.add(i);
        westArea += privateAreas[i];
      } else {
        east.add(i);
        eastArea += privateAreas[i];
      }
    }

    double westW = _floorToGrid(columnSpace * westArea / (westArea + eastArea));
    westW = westW.clamp(_minBandHeightM, columnSpace - _minBandHeightM);
    final double eastW = _round(columnSpace - westW);

    final _Box westBox = _Box(privateBlock.x, privateBlock.y, westW, privateH);
    final _Box corridorBox = _Box(
      privateBlock.x + westW,
      privateBlock.y,
      corridorWidthM,
      privateH,
    );
    final _Box eastBox = _Box(
      corridorBox.right,
      privateBlock.y,
      eastW,
      privateH,
    );

    final List<_Box> westBoxes = _stackColumn(
      westBox,
      west.map((int i) => privateAreas[i]).toList(growable: false),
    );
    final List<_Box> eastBoxes = _stackColumn(
      eastBox,
      east.map((int i) => privateAreas[i]).toList(growable: false),
    );

    final List<_Box?> privateBoxes = List<_Box?>.filled(
      privateAreas.length,
      null,
    );
    for (int k = 0; k < west.length; k++) {
      privateBoxes[west[k]] = westBoxes[k];
    }
    for (int k = 0; k < east.length; k++) {
      privateBoxes[east[k]] = eastBoxes[k];
    }

    final List<_Box> publicBoxes = _partitionFor(publicBlock, publicAreas);
    _bringLivingToCorridor(
      publicBoxes,
      requests.sublist(0, corridorIndex),
      corridorBox,
    );

    final List<_Request> ordered = <_Request>[
      ...requests.sublist(0, corridorIndex),
      const _Request(kind: RoomKind.corridor, area: 0, essential: true),
      ...requests.sublist(corridorIndex),
    ];

    return _Placement(
      footprint: footprint,
      requests: ordered,
      rooms: <_Box>[...publicBoxes, corridorBox, ...privateBoxes.cast<_Box>()],
      hasCorridor: true,
    );
  }

  /// Swaps the living room with whichever public room the corridor actually
  /// reaches, so the front door leads into the living room and the passage
  /// starts there. Both are public rooms of similar standing, so trading boxes
  /// only changes their sizes.
  static void _bringLivingToCorridor(
    List<_Box> boxes,
    List<_Request> requests,
    _Box corridor,
  ) {
    int living = requests.indexWhere((_Request r) => r.kind == RoomKind.living);
    if (living < 0) return;

    int best = -1;
    double bestOverlap = 0;
    for (int i = 0; i < boxes.length; i++) {
      final double overlap =
          math.min(boxes[i].right, corridor.right) -
          math.max(boxes[i].x, corridor.x);
      if (overlap > bestOverlap) {
        bestOverlap = overlap;
        best = i;
      }
    }
    if (best < 0 || best == living || bestOverlap <= 0) return;

    final _Box swap = boxes[living];
    boxes[living] = boxes[best];
    boxes[best] = swap;
  }

  /// Stacks rooms down a column, full width, so each one keeps a wall on the
  /// corridor. Rooms are as deep as their area needs, but never thinner than a
  /// usable depth: a 1.1 m bathroom is not a bathroom.
  static List<_Box> _stackColumn(_Box column, List<double> areas) {
    if (areas.isEmpty) return const <_Box>[];
    if (areas.length == 1) {
      return <_Box>[_Box(column.x, column.y, column.w, column.h)];
    }

    const double minDepth = _minRoomDepth;
    final List<double> depths = areas
        .map((double area) => area / column.w)
        .toList();

    // Water-fill: lift the thin rooms to the minimum depth and take what they
    // need from the rooms that can spare it.
    for (int pass = 0; pass < 4; pass++) {
      double fixed = 0;
      double flexible = 0;
      int fixedCount = 0;
      for (final double depth in depths) {
        if (depth <= minDepth + 0.001) {
          fixed += minDepth;
          fixedCount++;
        } else {
          flexible += depth;
        }
      }
      if (fixedCount == 0 || flexible <= 0) break;
      final double room = column.h - fixed;
      if (room <= 0) break;
      for (int i = 0; i < depths.length; i++) {
        depths[i] = depths[i] <= minDepth + 0.001
            ? minDepth
            : depths[i] * room / flexible;
      }
    }

    final List<_Box> boxes = <_Box>[];
    double top = column.y;
    for (int i = 0; i < areas.length; i++) {
      final bool last = i == areas.length - 1;
      double bottom = column.bottom;
      if (!last) {
        final double lowest = math.min(
          top + BuildingRules.minRoomSideM,
          column.bottom,
        );
        bottom = _roundToGrid(top + depths[i]).clamp(lowest, column.bottom);
      }
      boxes.add(_Box(column.x, top, column.w, _round(bottom - top)));
      top = bottom;
    }
    return boxes;
  }

  static List<_Box> _partitionFor(_Box box, List<double> areas) {
    if (areas.isEmpty) return const <_Box>[];
    final double total = _sumAreas(areas);
    final double scale = box.w * box.h / total;
    return _partition(
      box,
      areas.map((double area) => area * scale).toList(growable: false),
    );
  }

  /// Legal is not the same as liveable: a 1.5 m deep bedroom passes the rules
  /// but is a corridor. The search prefers plans that clear this.
  static bool _roomsComfortable(List<_Box> rooms) {
    const double limit = BuildingRules.minRoomSideM * 1.2;
    return rooms.every((_Box room) => room.w >= limit && room.h >= limit);
  }

  static bool _roomsFit(List<_Box> rooms) {
    const double limit = BuildingRules.minRoomSideM - 0.001;
    return rooms.every(
      (_Box room) =>
          room.w >= limit &&
          room.h >= limit &&
          room.w * room.h >= BuildingRules.minRoomAreaSqm - 0.001,
    );
  }

  // --- treemap partition -------------------------------------------------

  /// Squarified treemap (Bruls, Huizing & van Wijk): fills the footprint with
  /// the requested room areas while keeping every room as close to square as
  /// the areas allow. Children tile the parent exactly, so rooms can never
  /// overlap and every wall is shared.
  static List<_Box> _partition(_Box box, List<double> weights) {
    final List<_Box?> out = List<_Box?>.filled(weights.length, null);
    _squarify(
      List<int>.generate(weights.length, (int i) => i),
      weights,
      box,
      out,
    );
    return out.cast<_Box>();
  }

  static void _squarify(
    List<int> items,
    List<double> weights,
    _Box rect,
    List<_Box?> out,
  ) {
    List<int> remaining = List<int>.of(items);
    _Box area = rect;
    const double minSide = BuildingRules.minRoomSideM;

    while (remaining.isNotEmpty) {
      if (remaining.length == 1) {
        out[remaining.first] = area;
        return;
      }

      final double total = remaining.fold(
        0,
        (double sum, int index) => sum + weights[index],
      );
      final double scale = area.w * area.h / total;
      final bool horizontal = area.w >= area.h;
      final double side = horizontal ? area.w : area.h;

      final List<int> row = <int>[remaining.first];
      double rowArea = weights[remaining.first] * scale;
      double rowMax = rowArea;
      double rowMin = rowArea;

      int cursor = 1;
      while (cursor < remaining.length) {
        final double nextArea = weights[remaining[cursor]] * scale;
        final double projected = rowArea + nextArea;
        final double candidateWorst = _worstRatio(
          projected,
          math.min(rowMin, nextArea),
          math.max(rowMax, nextArea),
          side,
        );
        // A row thinner than the rule minimum is never acceptable, so keep
        // absorbing rooms until it is thick enough. After that, stop as soon as
        // one more room would make the shapes worse or squeeze a room under the
        // minimum width.
        final bool thickEnough = rowArea / side >= minSide;
        final bool tooNarrow =
            projected > math.min(rowMin, nextArea) * side / minSide;
        if (thickEnough &&
            (candidateWorst > _worstRatio(rowArea, rowMin, rowMax, side) ||
                tooNarrow)) {
          break;
        }
        row.add(remaining[cursor]);
        rowArea = projected;
        rowMax = math.max(rowMax, nextArea);
        rowMin = math.min(rowMin, nextArea);
        cursor++;
      }

      final double free = horizontal ? area.h : area.w;
      double thickness = rowArea / side;
      if (remaining.length > row.length && free - thickness < minSide) {
        // The leftover band would be a sliver, so this row takes all of it and
        // every remaining room joins the row.
        for (final int index in remaining.sublist(row.length)) {
          row.add(index);
          rowArea += weights[index] * scale;
        }
        thickness = free;
      }
      thickness = _roundToGrid(math.min(thickness, free));

      final double rowTotal = row.fold(
        0,
        (double sum, int index) => sum + weights[index],
      );
      final double start = horizontal ? area.x : area.y;
      final double end = start + side;

      double pos = start;
      double cumulative = 0;
      for (int k = 0; k < row.length; k++) {
        cumulative += weights[row[k]];
        final bool last = k == row.length - 1;
        final double edge = last
            ? end
            : _cutPosition(start + side * cumulative / rowTotal, pos, end);

        out[row[k]] = horizontal
            ? _Box(pos, area.y, edge - pos, thickness)
            : _Box(area.x, pos, thickness, edge - pos);
        pos = edge;
      }

      remaining = remaining.sublist(row.length);
      area = horizontal
          ? _Box(area.x, area.y + thickness, area.w, area.h - thickness)
          : _Box(area.x + thickness, area.y, area.w - thickness, area.h);
    }
  }

  /// Worst aspect ratio a row would reach; the squarifier grows a row while
  /// adding rooms keeps this number falling.
  static double _worstRatio(
    double rowArea,
    double minArea,
    double maxArea,
    double side,
  ) {
    if (rowArea <= 0 || minArea <= 0) return double.infinity;
    final double sideSquared = side * side;
    return math.max(
      sideSquared * maxArea / (rowArea * rowArea),
      rowArea * rowArea / (sideSquared * minArea),
    );
  }

  /// Keeps every room at least the rule minimum wide, then snaps to the grid
  /// when that still leaves room on both sides.
  static double _cutPosition(double value, double low, double high) {
    final double span = high - low;
    final double minGap = math.min(BuildingRules.minRoomSideM, span / 2);
    double cut = value.clamp(low + minGap, high - minGap);

    final double snapped = _roundToGrid(cut);
    if (snapped - low >= minGap - _eps && high - snapped >= minGap - _eps) {
      cut = snapped;
    }
    return cut;
  }

  static double _sumAreas(List<double> areas) =>
      areas.fold(0, (double sum, double area) => sum + area);

  static double _round(double value) => double.parse(value.toStringAsFixed(2));

  static double _roundToGrid(double value) =>
      _round((value / gridStepM).round() * gridStepM);

  static double _ceilToGrid(double value) =>
      _round((value / gridStepM).ceil() * gridStepM);

  static double _floorToGrid(double value) =>
      _round((value / gridStepM).floor() * gridStepM);
}

@immutable
class _Request {
  const _Request({
    required this.kind,
    required this.area,
    required this.essential,
  });

  final RoomKind kind;
  final double area;
  final bool essential;
}

@immutable
class _Programme {
  const _Programme({
    required this.requests,
    required this.areas,
    required this.footprintArea,
  });

  final List<_Request> requests;
  final List<double> areas;
  final double footprintArea;
}

@immutable
class _Placement {
  const _Placement({
    required this.footprint,
    required this.requests,
    required this.rooms,
    required this.hasCorridor,
  });

  final _Box footprint;
  final List<_Request> requests;
  final List<_Box> rooms;
  final bool hasCorridor;
}

@immutable
class _Box {
  const _Box(this.x, this.y, this.w, this.h);

  final double x;
  final double y;
  final double w;
  final double h;

  double get right => x + w;
  double get bottom => y + h;
}

@immutable
class _SharedWall {
  const _SharedWall(this.side, this.start, this.end);

  final WallSide side;
  final double start;
  final double end;
}

@immutable
class _Point {
  const _Point(this.x, this.y);

  final double x;
  final double y;
}
