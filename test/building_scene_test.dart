import 'package:archnova_3d/features/design/domain/entities/building_scene.dart';
import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:flutter_test/flutter_test.dart';

Room room({
  String id = 'rm_1',
  double x = 0,
  double y = 0,
  double width = 5,
  double height = 4,
  List<RoomOpening> openings = const <RoomOpening>[],
}) {
  return Room(
    id: id,
    name: 'Room',
    kind: RoomKind.living,
    x: x,
    y: y,
    width: width,
    height: height,
    openings: openings,
  );
}

RoomOpening opening(
  OpeningKind kind,
  WallSide side, {
  double offset = 2,
  double width = 0.9,
  double sill = 1.0,
}) {
  return RoomOpening(
    id: 'op_${kind.name}_${side.name}',
    kind: kind,
    side: side,
    offset: offset,
    width: width,
    sillHeight: kind == OpeningKind.window ? sill : 0,
  );
}

int wallFaces(FloorPlan plan) =>
    BuildingScene.fromPlan(plan).faces
        .where((SceneFace face) => face.kind == FaceKind.wall)
        .length;

void main() {
  group('wall extrusion', () {
    test('a plain room becomes four wall boxes', () {
      // Five faces per box: top, and the four sides. No bottom face.
      expect(wallFaces(FloorPlan(rooms: <Room>[room()])), 20);
    });

    test('a door splits its wall in two and adds a lintel', () {
      final FloorPlan plan = FloorPlan(
        rooms: <Room>[
          room(
            openings: <RoomOpening>[opening(OpeningKind.door, WallSide.south)],
          ),
        ],
      );
      // Three boxes on the south wall, one box on each of the other three.
      expect(wallFaces(plan), 30);
    });

    test('a window adds a sill, a lintel and a glass pane', () {
      final FloorPlan plan = FloorPlan(
        rooms: <Room>[
          room(
            openings: <RoomOpening>[
              opening(OpeningKind.window, WallSide.north, width: 1.4),
            ],
          ),
        ],
      );
      final BuildingScene scene = BuildingScene.fromPlan(plan);
      // Left and right of the window, plus the sill below and the lintel above.
      expect(
        scene.faces
            .where((SceneFace face) => face.kind == FaceKind.wall)
            .length,
        35,
      );
      expect(
        scene.faces
            .where((SceneFace face) => face.kind == FaceKind.glass)
            .length,
        1,
      );
    });

    test('walls shared by two rooms are emitted once', () {
      final FloorPlan plan = FloorPlan(
        rooms: <Room>[
          room(),
          room(id: 'rm_2', x: 5),
        ],
      );
      // Two isolated rooms would be 40 faces; the shared wall is deduplicated.
      expect(wallFaces(plan), 35);
    });

    test('openings wider than the wall are clamped, not crashed', () {
      final FloorPlan plan = FloorPlan(
        rooms: <Room>[
          room(
            width: 3,
            openings: <RoomOpening>[
              opening(OpeningKind.door, WallSide.south, offset: 0, width: 9),
            ],
          ),
        ],
      );
      final BuildingScene scene = BuildingScene.fromPlan(plan);
      expect(scene.faces, isNotEmpty);
      expect(scene.height, BuildingSceneDefaults.wallHeightM);
    });

    test('the scene frames the footprint', () {
      final BuildingScene scene = BuildingScene.fromPlan(
        FloorPlan(rooms: <Room>[room()]),
      );
      expect(scene.radius, greaterThan(2));
    });

    test('an empty plan has no walls and a sane radius', () {
      final BuildingScene scene = BuildingScene.fromPlan(FloorPlan.empty);
      expect(scene.faces, isEmpty);
      expect(scene.radius, greaterThan(0));
    });
  });

  group('projection helpers', () {
    test('normals point out of the wall plane', () {
      final BuildingScene scene = BuildingScene.fromPlan(
        FloorPlan(rooms: <Room>[room()]),
      );
      final SceneFace top = scene.faces.firstWhere(
        (SceneFace face) => face.kind == FaceKind.wall && face.normal.z > 0.9,
      );
      expect(top.normal.z, closeTo(1, 0.001));
    });

    test('centroids sit inside the room footprint', () {
      final BuildingScene scene = BuildingScene.fromPlan(
        FloorPlan(rooms: <Room>[room()]),
      );
      for (final SceneFace face in scene.faces) {
        final Point3 c = face.centroid;
        expect(c.x, inInclusiveRange(-0.2, 5.2));
        expect(c.y, inInclusiveRange(-0.2, 4.2));
        expect(c.z, inInclusiveRange(0, BuildingSceneDefaults.wallHeightM));
      }
    });
  });
}
