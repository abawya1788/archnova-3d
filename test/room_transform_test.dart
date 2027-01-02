import 'package:archnova_3d/core/geometry/plot_geometry.dart';
import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:archnova_3d/features/design/presentation/controllers/floor_plan_controller.dart';
import 'package:archnova_3d/features/design/presentation/widgets/scene_3d_view.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

LandPlot land() => LandPlot.rectangle(widthMeters: 20, lengthMeters: 30);

Room room({
  String id = 'rm_1',
  double x = 2,
  double y = 2,
  double width = 5,
  double height = 4,
}) {
  return Room(
    id: id,
    name: 'Living 1',
    kind: RoomKind.living,
    x: x,
    y: y,
    width: width,
    height: height,
  );
}

FloorPlanController controllerWith(Room seeded) => FloorPlanController(
  land: land(),
  savedPlan: FloorPlan(rooms: <Room>[seeded]),
)..selectRoom(seeded.id);

void main() {
  group('moving a room', () {
    test('snaps the top-left corner to the 0.25 m grid', () {
      final FloorPlanController controller = controllerWith(room());
      controller.moveRoom('rm_1', 7.13, 9.87);
      final Room moved = controller.plan.roomById('rm_1')!;
      expect(moved.x, 7.25);
      expect(moved.y, 9.75);
      expect(moved.width, 5);
      expect(moved.height, 4);
    });

    test('keeps the room inside the land boundary', () {
      final FloorPlanController controller = controllerWith(room());
      controller.moveRoom('rm_1', 400, 400);
      final Room moved = controller.plan.roomById('rm_1')!;
      expect(moved.right, lessThanOrEqualTo(20));
      expect(moved.bottom, lessThanOrEqualTo(30));
      expect(moved.x, 15);
      expect(moved.y, 26);

      controller.moveRoom('rm_1', -50, -50);
      final Room back = controller.plan.roomById('rm_1')!;
      expect(back.x, 0);
      expect(back.y, 0);
    });

    test(
      'marks the draft dirty and reports no change when the target is the same',
      () {
        final FloorPlanController controller = controllerWith(room());
        expect(controller.isDirty, isFalse);
        expect(controller.moveRoom('rm_1', 6, 6), isTrue);
        expect(controller.isDirty, isTrue);
        expect(controller.moveRoom('rm_1', 6, 6), isFalse);
      },
    );

    test('ignores unknown rooms', () {
      final FloorPlanController controller = controllerWith(room());
      expect(controller.moveRoom('nope', 3, 3), isFalse);
    });
  });

  group('resizing a room', () {
    test('dragging the bottom-right corner grows the room', () {
      final FloorPlanController controller = controllerWith(room());
      controller.resizeRoom('rm_1', RoomHandle.bottomRight, 12, 10);
      final Room resized = controller.plan.roomById('rm_1')!;
      expect(resized.x, 2);
      expect(resized.y, 2);
      expect(resized.width, 10);
      expect(resized.height, 8);
    });

    test('dragging the top-left corner keeps the opposite corner fixed', () {
      final FloorPlanController controller = controllerWith(room());
      controller.resizeRoom('rm_1', RoomHandle.topLeft, 0, 0);
      final Room resized = controller.plan.roomById('rm_1')!;
      expect(resized.x, 0);
      expect(resized.y, 0);
      expect(resized.right, 7);
      expect(resized.bottom, 6);
    });

    test('never shrinks below one metre on either axis', () {
      final FloorPlanController controller = controllerWith(room());
      controller.resizeRoom('rm_1', RoomHandle.topLeft, 6.9, 5.9);
      final Room resized = controller.plan.roomById('rm_1')!;
      expect(resized.width, 1);
      expect(resized.height, 1);
      expect(resized.right, 7);
      expect(resized.bottom, 6);
    });

    test('cannot be dragged outside the land', () {
      final FloorPlanController controller = controllerWith(room());
      controller.resizeRoom('rm_1', RoomHandle.bottomRight, 99, 99);
      final Room resized = controller.plan.roomById('rm_1')!;
      expect(resized.right, 20);
      expect(resized.bottom, 30);
    });
  });

  group('corner handles', () {
    test('hit testing picks the nearest corner within tolerance', () {
      final FloorPlanController controller = controllerWith(room());
      expect(controller.handleAt(2.1, 2.1), RoomHandle.topLeft);
      expect(controller.handleAt(6.9, 2.0), RoomHandle.topRight);
      expect(controller.handleAt(2.0, 5.9), RoomHandle.bottomLeft);
      expect(controller.handleAt(7.0, 6.0), RoomHandle.bottomRight);
      expect(controller.handleAt(4.5, 4.0), isNull);
    });

    test('no handles without a selection', () {
      final FloorPlanController controller = FloorPlanController(
        land: land(),
        savedPlan: FloorPlan(rooms: <Room>[room()]),
      );
      expect(controller.handleAt(2, 2), isNull);
    });

    test('handle corners know which edges they move', () {
      expect(RoomHandle.topLeft.movesLeft, isTrue);
      expect(RoomHandle.topLeft.movesTop, isTrue);
      expect(RoomHandle.bottomRight.movesLeft, isFalse);
      expect(RoomHandle.bottomRight.movesTop, isFalse);
      expect(RoomHandle.topRight.opposite, RoomHandle.bottomLeft);
    });
  });

  group('3D view', () {
    testWidgets('renders a scene for a plan and orbits on drag', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final FloorPlanController controller = controllerWith(room());
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(body: Scene3DView(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Scene3DView), findsOneWidget);
      expect(find.textContaining('2.7 m walls'), findsOneWidget);

      await tester.dragFrom(const Offset(300, 300), const Offset(80, 30));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Zoom in'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Reset view'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows a hint while the plan is empty', (tester) async {
      final FloorPlanController controller = FloorPlanController(land: land());
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(body: Scene3DView(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Draw a room in 2D and it appears here in 3D.'),
        findsOneWidget,
      );
    });
  });

  test('PlotPoint helpers still behave for the editor', () {
    expect(snapToGrid(7.13, step: 0.25), 7.25);
  });
}
