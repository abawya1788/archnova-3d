import 'package:material_ui/material_ui.dart';

import '../../../../core/geometry/plot_geometry.dart';
import '../../../projects/domain/entities/land_plot.dart';
import '../../domain/building_rules.dart';
import '../../domain/entities/floor_plan.dart';
import '../../domain/entities/room.dart';
import '../../domain/entities/site_zone.dart';

/// What a drag on the canvas does next.
enum PlanTool { room, door, window, zone }

/// Editor state for one floor plan: the draft, the selection and the active
/// tool. A [ChangeNotifier] rather than a Riverpod notifier so the canvas and
/// widget tests can drive it without a provider container.
class FloorPlanController extends ChangeNotifier {
  FloorPlanController({
    required this.land,
    FloorPlan savedPlan = FloorPlan.empty,
  }) : _plan = savedPlan,
       _savedPlan = savedPlan;

  final LandPlot land;

  /// Snap applied to every coordinate the user draws, in metres.
  static const double snapStepM = 0.25;

  /// Smallest drag that creates a room; below this it is treated as a mis-tap.
  static const double minDragM = 1.0;

  FloorPlan _plan;
  FloorPlan _savedPlan;
  String? _selectedRoomId;
  PlanTool _tool = PlanTool.room;
  RoomKind _kind = RoomKind.living;
  SiteZoneKind _zoneKind = SiteZoneKind.garden;
  String? _selectedZoneId;
  String? _lastMessage;
  int _sequence = 0;

  FloorPlan get plan => _plan;

  FloorPlan get savedPlan => _savedPlan;

  String? get selectedRoomId => _selectedRoomId;

  Room? get selectedRoom => _plan.roomById(_selectedRoomId);

  PlanTool get tool => _tool;

  RoomKind get kind => _kind;

  /// One-shot feedback for the UI (e.g. "wall is too short for a door").
  String? get lastMessage => _lastMessage;

  bool get isDirty => _plan != _savedPlan;

  bool get canSave => BuildingRules.canSave(violations) && _plan.isNotEmpty;

  List<RuleViolation> get violations =>
      BuildingRules.validate(plan: _plan, land: land);

  List<RuleViolation> violationsFor(String roomId) => violations
      .where((RuleViolation v) => v.roomId == roomId)
      .toList(growable: false);

  bool roomHasError(String roomId) =>
      violationsFor(roomId).any((RuleViolation v) => v.isError);

  int get errorCount => BuildingRules.errorsOf(violations).length;

  int get warningCount =>
      violations.where((RuleViolation v) => !v.isError).length;

  void setTool(PlanTool tool) {
    if (_tool == tool) return;
    _tool = tool;
    _lastMessage = null;
    notifyListeners();
  }

  void setKind(RoomKind kind) {
    if (_kind == kind) return;
    _kind = kind;
    notifyListeners();
  }

  SiteZoneKind get zoneKind => _zoneKind;

  void setZoneKind(SiteZoneKind kind) {
    if (_zoneKind == kind) return;
    _zoneKind = kind;
    notifyListeners();
  }

  String? get selectedZoneId => _selectedZoneId;

  SiteZone? get selectedZone => _plan.zoneById(_selectedZoneId);

  void selectZone(String? zoneId) {
    if (_selectedZoneId == zoneId) return;
    _selectedZoneId = zoneId;
    if (zoneId != null) _selectedRoomId = null;
    _lastMessage = null;
    notifyListeners();
  }

  /// Selects the zone under a plot-space point, or clears the zone selection.
  SiteZone? selectZoneAt(double x, double y) {
    final SiteZone? zone = _plan.zoneAt(x, y);
    selectZone(zone?.id);
    return zone;
  }

  /// Creates an outdoor area from a drag, snapping to the grid.
  SiteZone? addZoneFromDrag(PlotPoint start, PlotPoint end) {
    final double left = snapToGrid(
      start.x < end.x ? start.x : end.x,
      step: snapStepM,
    );
    final double top = snapToGrid(
      start.y < end.y ? start.y : end.y,
      step: snapStepM,
    );
    final double right = snapToGrid(
      start.x > end.x ? start.x : end.x,
      step: snapStepM,
    );
    final double bottom = snapToGrid(
      start.y > end.y ? start.y : end.y,
      step: snapStepM,
    );

    final double width = right - left;
    final double height = bottom - top;
    final double minimum = _zoneKind.minimumSizeM;
    if (width < minimum || height < minimum) {
      _lastMessage =
          '${_zoneKind.label} needs at least '
          '${minimum.toStringAsFixed(1)} m on each side.';
      notifyListeners();
      return null;
    }

    final SiteZone zone = SiteZone(
      id: 'zn_${DateTime.now().microsecondsSinceEpoch}_${_sequence++}',
      kind: _zoneKind,
      x: left,
      y: top,
      width: width,
      height: height,
    );

    _plan = _plan.withZone(zone);
    _selectedZoneId = zone.id;
    _selectedRoomId = null;
    _lastMessage = null;
    notifyListeners();
    return zone;
  }

  /// Moves a zone so its top-left corner lands on ([x], [y]).
  bool moveZone(String zoneId, double x, double y) {
    final SiteZone? zone = _plan.zoneById(zoneId);
    if (zone == null) return false;

    final (double minX, double minY, double maxX, double maxY) = landBounds;
    final double nextX = _clamp(
      snapToGrid(x, step: snapStepM),
      minX,
      maxX - zone.width,
    );
    final double nextY = _clamp(
      snapToGrid(y, step: snapStepM),
      minY,
      maxY - zone.height,
    );
    if (nextX == zone.x && nextY == zone.y) return false;

    _plan = _plan.replaceZone(zone.copyWith(x: nextX, y: nextY));
    _lastMessage = null;
    notifyListeners();
    return true;
  }

  /// Deletes whichever is selected: the room or the site zone.
  void deleteSelection() {
    final String? roomId = _selectedRoomId;
    if (roomId != null) {
      deleteSelectedRoom();
      return;
    }
    final String? zoneId = _selectedZoneId;
    if (zoneId == null) return;
    _plan = _plan.withoutZone(zoneId);
    _selectedZoneId = null;
    _lastMessage = 'Zone removed.';
    notifyListeners();
  }

  void selectRoom(String? roomId) {
    if (_selectedRoomId == roomId) return;
    _selectedRoomId = roomId;
    if (roomId != null) _selectedZoneId = null;
    _lastMessage = null;
    notifyListeners();
  }

  void clearMessage() {
    if (_lastMessage == null) return;
    _lastMessage = null;
    notifyListeners();
  }

  /// Selects the room under a plot-space point, or clears the selection.
  Room? selectRoomAt(double x, double y) {
    final Room? room = _plan.roomAt(x, y);
    selectRoom(room?.id);
    return room;
  }

  /// Creates a room from a drag between two corners, snapping to the grid.
  ///
  /// Returns the new room, or null when the drag was too small to be a room.
  Room? addRoomFromDrag(PlotPoint start, PlotPoint end) {
    final double left = snapToGrid(
      start.x < end.x ? start.x : end.x,
      step: snapStepM,
    );
    final double top = snapToGrid(
      start.y < end.y ? start.y : end.y,
      step: snapStepM,
    );
    final double right = snapToGrid(
      start.x > end.x ? start.x : end.x,
      step: snapStepM,
    );
    final double bottom = snapToGrid(
      start.y > end.y ? start.y : end.y,
      step: snapStepM,
    );

    final double width = right - left;
    final double height = bottom - top;
    if (width < minDragM || height < minDragM) {
      _lastMessage =
          'Drag at least ${minDragM.toStringAsFixed(0)} m to draw a room.';
      notifyListeners();
      return null;
    }

    final Room room = Room(
      id: 'rm_${DateTime.now().microsecondsSinceEpoch}_${_sequence++}',
      name: '${_kind.label} ${_plan.count + 1}',
      kind: _kind,
      x: left,
      y: top,
      width: width,
      height: height,
    );

    _plan = _plan.withRoom(room);
    _selectedRoomId = room.id;
    _lastMessage = null;
    notifyListeners();
    return room;
  }

  /// Land bounding box in plot metres, used to keep drags inside the plot.
  (double, double, double, double) get landBounds {
    final List<PlotPoint> corners = land.corners;
    if (corners.isEmpty) return (0, 0, 0, 0);
    final PlotBounds bounds = PlotBounds.of(corners);
    return (bounds.minX, bounds.minY, bounds.maxX, bounds.maxY);
  }

  /// Corner handle of the selected room under a plot point, if any.
  RoomHandle? handleAt(double x, double y, {double tolerance = 0.45}) {
    final Room? room = selectedRoom;
    if (room == null) return null;
    final Map<RoomHandle, (double, double)> corners =
        <RoomHandle, (double, double)>{
          RoomHandle.topLeft: (room.x, room.y),
          RoomHandle.topRight: (room.right, room.y),
          RoomHandle.bottomLeft: (room.x, room.bottom),
          RoomHandle.bottomRight: (room.right, room.bottom),
        };
    for (final MapEntry<RoomHandle, (double, double)> entry
        in corners.entries) {
      final double dx = (entry.value.$1 - x).abs();
      final double dy = (entry.value.$2 - y).abs();
      if (dx <= tolerance && dy <= tolerance) return entry.key;
    }
    return null;
  }

  /// Moves [roomId] so its top-left corner lands on ([x], [y]).
  ///
  /// The corner snaps to the grid and the room is clamped inside the land, so a
  /// drag can never push a room off the plot and produce a confusing error.
  bool moveRoom(String roomId, double x, double y) {
    final Room? room = _plan.roomById(roomId);
    if (room == null) return false;

    final (double minX, double minY, double maxX, double maxY) = landBounds;
    final double maxRoomX = maxX - room.width;
    final double maxRoomY = maxY - room.height;
    final double nextX = _clamp(snapToGrid(x, step: snapStepM), minX, maxRoomX);
    final double nextY = _clamp(snapToGrid(y, step: snapStepM), minY, maxRoomY);
    if (nextX == room.x && nextY == room.y) return false;

    _plan = _plan.replaceRoom(room.copyWith(x: nextX, y: nextY));
    _lastMessage = null;
    notifyListeners();
    return true;
  }

  /// Resizes [roomId] by dragging [handle] to ([x], [y]).
  ///
  /// The opposite corner stays fixed, sides snap to the grid, the room keeps at
  /// least [minDragM] on both axes and never leaves the land.
  bool resizeRoom(String roomId, RoomHandle handle, double x, double y) {
    final Room? room = _plan.roomById(roomId);
    if (room == null) return false;

    final (double minX, double minY, double maxX, double maxY) = landBounds;
    final double px = _clamp(snapToGrid(x, step: snapStepM), minX, maxX);
    final double py = _clamp(snapToGrid(y, step: snapStepM), minY, maxY);

    double left = room.x;
    double top = room.y;
    double right = room.right;
    double bottom = room.bottom;

    if (handle.movesLeft) {
      left = _clamp(px, minX, right - minDragM);
    } else {
      right = _clamp(px, left + minDragM, maxX);
    }
    if (handle.movesTop) {
      top = _clamp(py, minY, bottom - minDragM);
    } else {
      bottom = _clamp(py, top + minDragM, maxY);
    }

    final Room resized = room.copyWith(
      x: left,
      y: top,
      width: right - left,
      height: bottom - top,
    );
    if (resized == room) return false;

    _plan = _plan.replaceRoom(resized);
    _lastMessage = null;
    notifyListeners();
    return true;
  }

  /// Cuts a door or window into the selected room, centred on [side].
  bool addOpening(WallSide side) {
    final Room? room = selectedRoom;
    if (room == null) {
      _lastMessage = 'Select a room first.';
      notifyListeners();
      return false;
    }

    final OpeningKind openingKind = _tool == PlanTool.window
        ? OpeningKind.window
        : OpeningKind.door;
    final double wall = room.wallLength(side);
    final double desired = openingKind == OpeningKind.door
        ? BuildingDefaults.doorWidthM
        : BuildingDefaults.windowWidthM;
    final double maxWidth = wall - 2 * BuildingRules.openingEndMarginM;

    if (maxWidth < BuildingRules.minWindowWidthM) {
      _lastMessage =
          'The ${side.label.toLowerCase()} wall is too short for an opening.';
      notifyListeners();
      return false;
    }

    final double width = desired > maxWidth ? maxWidth : desired;
    final double offset = snapToGrid((wall - width) / 2, step: 0.05);

    final RoomOpening opening = RoomOpening(
      id: 'op_${DateTime.now().microsecondsSinceEpoch}_${_sequence++}',
      kind: openingKind,
      side: side,
      offset: offset,
      width: width,
      sillHeight: openingKind == OpeningKind.window
          ? BuildingDefaults.windowSillM
          : 0,
    );

    _plan = _plan.replaceRoom(room.withOpening(opening));
    _lastMessage =
        '${openingKind.label} added to ${room.name} '
        '(${side.label.toLowerCase()} wall).';
    notifyListeners();
    return true;
  }

  static double _clamp(double value, double low, double high) {
    if (high < low) return low;
    if (value < low) return low;
    if (value > high) return high;
    return value;
  }

  void removeOpening(String openingId) {
    final Room? room = selectedRoom;
    if (room == null) return;
    _plan = _plan.replaceRoom(room.withoutOpening(openingId));
    notifyListeners();
  }

  void deleteSelectedRoom() {
    final String? id = _selectedRoomId;
    if (id == null) return;
    _plan = _plan.withoutRoom(id);
    _selectedRoomId = null;
    _lastMessage = 'Room deleted.';
    notifyListeners();
  }

  void clearPlan() {
    if (_plan.isEmpty) return;
    _plan = FloorPlan.empty;
    _selectedRoomId = null;
    _lastMessage = 'Plan cleared.';
    notifyListeners();
  }

  /// Replaces the draft with an imported plan, keeping the stored one intact so
  /// the import can still be discarded with Reset.
  void loadImported(FloorPlan imported) {
    _plan = imported;
    _selectedRoomId = null;
    _selectedZoneId = null;
    _lastMessage = imported.isEmpty
        ? null
        : 'Imported ${imported.count} rooms and ${imported.zoneCount} outdoor '
              'areas. Save the plan to keep them.';
    notifyListeners();
  }

  /// Marks the current draft as the stored plan, after a successful save.
  void markSaved(FloorPlan saved) {
    _plan = saved;
    _savedPlan = saved;
    _selectedRoomId = null;
    _lastMessage = null;
    notifyListeners();
  }

  void reset() {
    _plan = _savedPlan;
    _selectedRoomId = null;
    _lastMessage = null;
    notifyListeners();
  }
}
