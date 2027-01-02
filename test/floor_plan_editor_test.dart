import 'package:archnova_3d/core/geometry/plot_geometry.dart';
import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:archnova_3d/features/design/presentation/controllers/floor_plan_controller.dart';
import 'package:archnova_3d/features/design/presentation/widgets/floor_plan_canvas.dart';
import 'package:archnova_3d/features/design/presentation/pages/floor_plan_page.dart';
import 'package:archnova_3d/features/design/presentation/widgets/rules_panel.dart';
import 'package:archnova_3d/features/export/data/plan_export_service.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:archnova_3d/features/projects/domain/entities/project.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Sprint 3 editor: controller behaviour plus the canvas and rules panel that
/// drive it. No backend, no router — the widget under test is the editor core.

/// Captures what the export buttons would hand to the platform.
class RecordingExporter implements PlanExportService {
  String? projectName;
  FloorPlan? plan;
  LandPlot? land;
  int calls = 0;
  int dxfCalls = 0;
  String? dxfProjectName;

  @override
  Future<void> exportPdf({
    required String projectName,
    required LandPlot land,
    required FloorPlan plan,
    String? ownerName,
  }) async {
    calls++;
    this.projectName = projectName;
    this.plan = plan;
    this.land = land;
  }

  @override
  Future<void> exportDxf({
    required String projectName,
    required LandPlot land,
    required FloorPlan plan,
  }) async {
    dxfCalls++;
    dxfProjectName = projectName;
    this.plan = plan;
    this.land = land;
  }
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final LandPlot land = LandPlot.rectangle(widthMeters: 20, lengthMeters: 30);

  Project projectFor(LandPlot plot) => Project(
    id: 'p1',
    name: 'Test plot',
    location: 'Test',
    land: plot,
    rooms: 0,
    updatedAt: DateTime(2026, 1, 1),
    status: ProjectStatus.planning,
  );

  Widget canvasHarness(FloorPlanController controller) {
    return MaterialApp(
      theme: ThemeData(useMaterial3: true),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 600,
            height: 500,
            child: FloorPlanCanvas(controller: controller),
          ),
        ),
      ),
    );
  }

  group('controller', () {
    test('drag creates a snapped room and selects it', () {
      final FloorPlanController controller = FloorPlanController(land: land);

      final Room? room = controller.addRoomFromDrag(
        const PlotPoint(x: 3.1, y: 4.9),
        const PlotPoint(x: 11.2, y: 10.8),
      );

      expect(room, isNotNull);
      expect(controller.plan.count, 1);
      // 3.1 → 3.0, 11.2 → 11.25, 4.9 → 5.0, 10.8 → 10.75 on the 0.25 m grid.
      expect(room!.x, 3.0);
      expect(room.y, 5.0);
      expect(room.width, 8.25);
      expect(room.height, 5.75);
      expect(controller.selectedRoomId, room.id);
      expect(controller.isDirty, isTrue);
    });

    test('a tiny drag is ignored', () {
      final FloorPlanController controller = FloorPlanController(land: land);

      final Room? room = controller.addRoomFromDrag(
        const PlotPoint(x: 2, y: 2),
        const PlotPoint(x: 2.4, y: 2.5),
      );

      expect(room, isNull);
      expect(controller.plan.isEmpty, isTrue);
      expect(controller.lastMessage, contains('Drag at least'));
    });

    test('doors and windows are cut into the selected wall', () {
      final FloorPlanController controller = FloorPlanController(land: land);
      controller.addRoomFromDrag(
        const PlotPoint(x: 3, y: 4),
        const PlotPoint(x: 11, y: 10),
      );

      controller.setTool(PlanTool.door);
      expect(controller.addOpening(WallSide.south), isTrue);

      controller.setTool(PlanTool.window);
      expect(controller.addOpening(WallSide.east), isTrue);

      final Room room = controller.plan.rooms.single;
      expect(room.openings.length, 2);
      expect(room.openings.first.kind, OpeningKind.door);
      expect(room.openings.last.kind, OpeningKind.window);
      expect(room.openings.last.sillHeight, BuildingDefaults.windowSillM);
      expect(controller.warningCount, 0, reason: 'the room now has a door');
    });

    test('doors are centred on the wall', () {
      final FloorPlanController controller = FloorPlanController(land: land);
      controller.addRoomFromDrag(
        const PlotPoint(x: 0, y: 0),
        const PlotPoint(x: 8, y: 6),
      );
      controller.setTool(PlanTool.door);
      controller.addOpening(WallSide.north);

      final RoomOpening door = controller.plan.rooms.single.openings.single;
      expect(door.offset, closeTo((8 - 0.9) / 2, 0.06));
      expect(door.width, BuildingDefaults.doorWidthM);
    });

    test('delete and clear reset the draft', () {
      final FloorPlanController controller = FloorPlanController(land: land);
      controller.addRoomFromDrag(
        const PlotPoint(x: 3, y: 4),
        const PlotPoint(x: 11, y: 10),
      );

      controller.deleteSelectedRoom();
      expect(controller.plan.isEmpty, isTrue);

      controller.addRoomFromDrag(
        const PlotPoint(x: 3, y: 4),
        const PlotPoint(x: 11, y: 10),
      );
      controller.clearPlan();
      expect(controller.plan.isEmpty, isTrue);
    });

    test('saving marks the draft clean', () {
      final FloorPlanController controller = FloorPlanController(land: land);
      controller.addRoomFromDrag(
        const PlotPoint(x: 3, y: 4),
        const PlotPoint(x: 11, y: 10),
      );
      expect(controller.isDirty, isTrue);

      controller.markSaved(controller.plan);

      expect(controller.isDirty, isFalse);
      expect(controller.selectedRoomId, isNull);
    });
  });

  group('canvas', () {
    testWidgets('dragging draws a room inside the boundary', (tester) async {
      final FloorPlanController controller = FloorPlanController(land: land);
      await tester.pumpWidget(canvasHarness(controller));

      final Offset topLeft = tester.getTopLeft(find.byType(FloorPlanCanvas));
      await tester.dragFrom(
        topLeft + const Offset(200, 100),
        const Offset(120, 90),
      );
      await tester.pumpAndSettle();

      expect(controller.plan.count, 1);
      final Room room = controller.plan.rooms.single;
      expect(room.width, greaterThanOrEqualTo(1));
      expect(room.height, greaterThanOrEqualTo(1));
      expect(controller.selectedRoomId, room.id);
    });

    testWidgets('tapping selects and then clears the selection', (
      tester,
    ) async {
      final FloorPlanController controller = FloorPlanController(land: land);
      controller.addRoomFromDrag(
        const PlotPoint(x: 3, y: 4),
        const PlotPoint(x: 11, y: 10),
      );
      await tester.pumpWidget(canvasHarness(controller));

      // Land is 20 × 30 m inside a 600 × 500 canvas: scale ≈ 14.8 px/m.
      final Offset canvasTopLeft = tester.getTopLeft(
        find.byType(FloorPlanCanvas),
      );
      await tester.tapAt(canvasTopLeft + const Offset(250, 130));
      await tester.pumpAndSettle();
      expect(controller.selectedRoomId, isNotNull);

      await tester.tapAt(canvasTopLeft + const Offset(20, 480));
      await tester.pumpAndSettle();
      expect(controller.selectedRoomId, isNull);
    });
  });

  group('rules panel', () {
    testWidgets('shows blocking errors and disables saving', (tester) async {
      final FloorPlanController controller = FloorPlanController(land: land);
      controller.addRoomFromDrag(
        const PlotPoint(x: 18, y: 26),
        const PlotPoint(x: 26, y: 34),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(
            body: SizedBox(
              width: 420,
              height: 800,
              child: RulesPanel(
                controller: controller,
                project: projectFor(land),
                saving: false,
                onSave: () {},
                onReset: controller.reset,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.errorCount, greaterThan(0));
      expect(find.textContaining('crosses the land boundary'), findsWidgets);
      expect(find.text('Fix blocking issues to save'), findsOneWidget);
    });

    testWidgets('a valid room enables saving', (tester) async {
      final FloorPlanController controller = FloorPlanController(land: land);
      controller.addRoomFromDrag(
        const PlotPoint(x: 3, y: 4),
        const PlotPoint(x: 11, y: 10),
      );
      controller.setTool(PlanTool.door);
      controller.addOpening(WallSide.south);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(
            body: SizedBox(
              width: 420,
              height: 800,
              child: RulesPanel(
                controller: controller,
                project: projectFor(land),
                saving: false,
                onSave: () {},
                onReset: controller.reset,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.violations, isEmpty);
      expect(find.text('Save floor plan'), findsOneWidget);
      expect(find.textContaining('No rule violations'), findsOneWidget);
    });
  });

  group('workspace', () {
    testWidgets('drawing rebuilds the rules panel and saving persists', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      FloorPlan? savedPlan;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(
            body: FloorPlanWorkspace(
              project: projectFor(land),
              onSave: (FloorPlan plan) async {
                savedPlan = plan;
                return projectFor(land)
                    .copyWith(floorPlan: plan, rooms: plan.count);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Drag on the land to draw the first room'),
        findsOneWidget,
      );

      // Start inside the drawn land (the plot is centred and fitted), not at
      // the canvas corner, so the room lands within the boundary.
      final Rect canvasRect = tester.getRect(
        find.byKey(const ValueKey<String>('plan-canvas')),
      );
      await tester.dragFrom(
        canvasRect.topLeft +
            Offset(canvasRect.width * 0.30, canvasRect.height * 0.25),
        Offset(canvasRect.width * 0.15, canvasRect.height * 0.15),
      );
      await tester.pumpAndSettle();

      // The panel must follow the canvas: the new room has no door yet.
      expect(find.textContaining('has no door yet'), findsOneWidget);
      expect(
        find.textContaining('Drag on the land to draw the first room'),
        findsNothing,
      );

      await tester.tap(find.text('Save floor plan'));
      await tester.pumpAndSettle();

      expect(savedPlan, isNotNull);
      expect(savedPlan!.count, 1);
      expect(find.text('Unsaved'), findsNothing);
    });

    testWidgets('Export PDF is disabled until there is a plan', (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final RecordingExporter exporter = RecordingExporter();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(
            body: FloorPlanWorkspace(
              project: projectFor(land),
              onSave: (FloorPlan plan) async => projectFor(land),
              exporter: exporter,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder button = find.byKey(const ValueKey<String>('export-pdf'));
      expect(button, findsOneWidget);
      expect(tester.widget<IconButton>(button).onPressed, isNull);
      expect(exporter.calls, 0);
    });

    testWidgets('Export PDF hands the drawn plan to exporter', (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final RecordingExporter exporter = RecordingExporter();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(
            body: FloorPlanWorkspace(
              project: projectFor(land),
              onSave: (FloorPlan plan) async => projectFor(land),
              exporter: exporter,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Rect canvasRect = tester.getRect(
        find.byKey(const ValueKey<String>('plan-canvas')),
      );
      await tester.dragFrom(
        canvasRect.topLeft +
            Offset(canvasRect.width * 0.30, canvasRect.height * 0.25),
        Offset(canvasRect.width * 0.15, canvasRect.height * 0.15),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('export-pdf')));
      await tester.pumpAndSettle();

      expect(exporter.calls, 1);
      expect(exporter.projectName, 'Test plot');
      expect(exporter.plan!.count, 1);
      expect(exporter.land!.areaSqm, land.areaSqm);
      expect(find.textContaining('PDF ready'), findsOneWidget);
    });
  });
}
