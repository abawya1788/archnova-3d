import 'package:archnova_3d/core/geometry/plot_geometry.dart';
import 'package:archnova_3d/features/design/domain/building_rules.dart';
import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:archnova_3d/features/design/presentation/controllers/floor_plan_controller.dart';
import 'package:archnova_3d/features/design/presentation/widgets/floor_plan_canvas.dart';
import 'package:archnova_3d/features/design/presentation/widgets/floor_plan_painter.dart';
import 'package:archnova_3d/features/design/presentation/widgets/plan_grid.dart';
import 'package:archnova_3d/features/design/presentation/widgets/plan_view.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Sprint 9 performance work: the grid must stay bounded on huge plots, rule
/// validation must not go quadratic, and the canvas must repaint only when
/// something the user can see changes.

/// A plot of [side] metres drawn into a [px] wide canvas.
PlotBounds boundsOf(double side) =>
    PlotBounds(minX: 0, minY: 0, maxX: side, maxY: side);

Room room({
  required String id,
  required double x,
  required double y,
  double width = 5,
  double height = 4,
}) => Room(
  id: id,
  name: id,
  kind: RoomKind.living,
  x: x,
  y: y,
  width: width,
  height: height,
);

void main() {
  group('adaptive grid', () {
    test('a normal plot gets a fine grid', () {
      final PlanGrid grid = PlanGrid.forView(
        bounds: boundsOf(30),
        pxPerMetre: 20,
      );
      expect(grid.stepM, 0.5);
      expect(grid.lineCount, greaterThan(50));
    });

    test('zooming out coarsens the step instead of adding lines', () {
      final PlanGrid near = PlanGrid.forView(
        bounds: boundsOf(30),
        pxPerMetre: 18,
      );
      final PlanGrid far = PlanGrid.forView(
        bounds: boundsOf(30),
        pxPerMetre: 2,
      );
      expect(far.stepM, greaterThan(near.stepM));
      expect(far.lineCount, lessThan(near.lineCount));
    });

    test('a huge plot stays inside the line budget at every zoom', () {
      for (final double pxPerMetre in <double>[0.001, 0.02, 0.1, 0.5, 3, 40]) {
        final PlanGrid grid = PlanGrid.forView(
          bounds: boundsOf(5000),
          pxPerMetre: pxPerMetre,
        );
        expect(
          grid.lineCount,
          lessThanOrEqualTo(PlanGrid.maxLinesPerAxis * 2),
          reason: 'zoom $pxPerMetre drew ${grid.lineCount} lines',
        );
        expect(grid.stepM, greaterThan(0));
        // Spacing stays readable, or the step ran out of ladder range.
        expect(grid.stepM * pxPerMetre, greaterThanOrEqualTo(9 - 1e-9));
      }
    });

    test('every fifth line is a major line', () {
      final PlanGrid grid = PlanGrid.forView(
        bounds: boundsOf(30),
        pxPerMetre: 20,
      );
      for (final double major in grid.majorX) {
        expect(PlanGrid.isMajorLine(major, grid.stepM), isTrue);
        expect(major / grid.stepM % PlanGrid.majorEvery, closeTo(0, 1e-9));
      }
      for (final double minor in grid.minorX) {
        expect(PlanGrid.isMajorLine(minor, grid.stepM), isFalse);
      }
      expect(grid.majorX, isNotEmpty);
      expect(grid.minorX, isNotEmpty);
    });

    test('a zero scale does not divide by zero', () {
      final PlanGrid grid = PlanGrid.forView(
        bounds: boundsOf(30),
        pxPerMetre: 0,
      );
      expect(grid.stepM, greaterThan(0));
      expect(grid.lineCount, greaterThan(0));
    });
  });

  group('rules at scale', () {
    test('a 200-room plan is validated without all-pairs cost', () {
      // 20×10 grid of touching 5×4 m rooms: no overlaps, plenty of pairs.
      final List<Room> rooms = <Room>[
        for (int row = 0; row < 10; row++)
          for (int column = 0; column < 20; column++)
            room(id: 'rm_${row}_$column', x: column * 5, y: row * 4),
      ];
      final LandPlot land = LandPlot.rectangle(
        widthMeters: 100,
        lengthMeters: 40,
      );

      final Stopwatch watch = Stopwatch()..start();
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(rooms: rooms),
        land: land,
      );
      watch.stop();

      expect(
        violations.where((RuleViolation v) => v.code == 'rooms_overlap'),
        isEmpty,
      );
      expect(watch.elapsedMilliseconds, lessThan(1500));
    });

    test('overlaps are still found, and reported in plan order', () {
      final FloorPlan plan = FloorPlan(
        rooms: <Room>[
          room(id: 'A', x: 0, y: 0),
          room(id: 'B', x: 2, y: 2),
          room(id: 'C', x: 30, y: 0),
        ],
      );
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: plan,
        land: LandPlot.rectangle(widthMeters: 60, lengthMeters: 40),
      );

      final List<String> messages = violations
          .where((RuleViolation v) => v.code == 'rooms_overlap')
          .map((RuleViolation v) => v.message)
          .toList();
      expect(messages, <String>['A overlaps B.']);
    });

    test('three stacked rooms produce every pair once', () {
      final FloorPlan plan = FloorPlan(
        rooms: <Room>[
          room(id: 'A', x: 0, y: 0),
          room(id: 'B', x: 1, y: 1),
          room(id: 'C', x: 2, y: 2),
        ],
      );
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: plan,
        land: LandPlot.rectangle(widthMeters: 60, lengthMeters: 40),
      );
      final List<String> messages = violations
          .where((RuleViolation v) => v.code == 'rooms_overlap')
          .map((RuleViolation v) => v.message)
          .toList();

      expect(messages, <String>[
        'A overlaps B.',
        'A overlaps C.',
        'B overlaps C.',
      ]);
    });
  });

  group('painter repaints', () {
    final List<PlotPoint> corners = <PlotPoint>[
      const PlotPoint(x: 0, y: 0),
      const PlotPoint(x: 30, y: 0),
      const PlotPoint(x: 30, y: 30),
      const PlotPoint(x: 0, y: 30),
    ];
    final PlanView view = PlanView(
      corners: corners,
      size: const Size(400, 400),
    );

    FloorPlanPainter painter({
      FloorPlan? plan,
      String? selectedRoomId,
      String? selectedZoneId,
      Set<String> errors = const <String>{},
    }) => FloorPlanPainter(
      corners: corners,
      plan: plan ?? FloorPlan.empty,
      view: view,
      selectedRoomId: selectedRoomId,
      selectedZoneId: selectedZoneId,
      errorRoomIds: errors,
      draftRect: null,
      surface: const Color(0xFF101827),
      outline: const Color(0xFF22314C),
      primary: const Color(0xFF2F6BFF),
      danger: const Color(0xFFEF5B5B),
      labelColor: Colors.white,
    );

    test('identical inputs do not repaint', () {
      expect(painter().shouldRepaint(painter()), isFalse);
    });

    test('changing which room is broken repaints even at equal count', () {
      final FloorPlanPainter before = painter(
        errors: <String>{'rm_a'},
        selectedZoneId: 'zn_1',
      );
      final FloorPlanPainter after = painter(
        errors: <String>{'rm_b'},
        selectedZoneId: 'zn_1',
      );
      expect(after.shouldRepaint(before), isTrue);
    });

    test('a zone selection change repaints', () {
      final FloorPlanPainter before = painter(selectedZoneId: 'zn_1');
      final FloorPlanPainter after = painter(selectedZoneId: 'zn_2');
      expect(after.shouldRepaint(before), isTrue);
    });
  });

  group('canvas at scale', () {
    testWidgets('a 200-room plan paints in a reasonable time', (
      WidgetTester tester,
    ) async {
      final List<Room> rooms = <Room>[
        for (int row = 0; row < 10; row++)
          for (int column = 0; column < 20; column++)
            room(id: 'rm_${row}_$column', x: column * 5, y: row * 4),
      ];
      final LandPlot land = LandPlot.rectangle(
        widthMeters: 100,
        lengthMeters: 40,
      );
      final FloorPlanController controller = FloorPlanController(
        land: land,
        savedPlan: FloorPlan(rooms: rooms),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(
            body: SizedBox(
              width: 900,
              height: 600,
              child: FloorPlanCanvas(controller: controller),
            ),
          ),
        ),
      );

      final Stopwatch watch = Stopwatch()..start();
      await tester.pump();
      watch.stop();

      expect(tester.takeException(), isNull);
      expect(watch.elapsedMilliseconds, lessThan(1000));
    });
  });
}
