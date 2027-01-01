import 'package:material_ui/material_ui.dart';

import '../../../../core/geometry/plot_geometry.dart';
import '../../../projects/domain/entities/land_plot.dart';
import '../../domain/building_rules.dart';
import '../../domain/entities/floor_plan.dart';
import '../../domain/entities/room.dart';

/// What a drag on the canvas does next.
enum PlanTool { room, door, window }

/// Editor state for one floor plan: the draft, the selection and the active
/// tool. A [ChangeNotifier] rather than a Riverpod notifier so the canvas and
/// widget tests can drive it without a provider container.
class FloorPlanController extends ChangeNotifier {
  FloorPlanController({
    required this.land,
    FloorPlan savedPlan = FloorPlan.empty,
  })  : _plan = savedPlan,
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

  void selectRoom(String? roomId) {
    if (_selectedRoomId == roomId) return;
    _selectedRoomId = roomId;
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
    final double left = snapToGrid(start.x < end.x ? start.x : end.x, step: snapStepM);
    final double top = snapToGrid(start.y < end.y ? start.y : end.y, step: snapStepM);
    final double right = snapToGrid(start.x > end.x ? start.x : end.x, step: snapStepM);
    final double bottom = snapToGrid(start.y > end.y ? start.y : end.y, step: snapStepM);

    final double width = right - left;
    final double height = bottom - top;
    if (width < minDragM || height < minDragM) {
      _lastMessage = 'Drag at least ${minDragM.toStringAsFixed(0)} m to draw a room.';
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

  /// Cuts a door or window into the selected room, centred on [side].
  bool addOpening(WallSide side) {
    final Room? room = selectedRoom;
    if (room == null) {
      _lastMessage = 'Select a room first.';
      notifyListeners();
      return false;
    }

    final OpeningKind openingKind =
        _tool == PlanTool.window ? OpeningKind.window : OpeningKind.door;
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
    _lastMessage = '${openingKind.label} added to ${room.name} '
        '(${side.label.toLowerCase()} wall).';
    notifyListeners();
    return true;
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
