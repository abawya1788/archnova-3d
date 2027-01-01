import 'package:archnova_3d/core/geometry/plot_geometry.dart';
import 'package:archnova_3d/features/design/domain/building_rules.dart';
import 'package:archnova_3d/features/design/domain/entities/building_scene.dart';
import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:archnova_3d/features/design/domain/entities/site_zone.dart';
import 'package:archnova_3d/features/design/presentation/controllers/floor_plan_controller.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';

LandPlot land() => LandPlot.rectangle(widthMeters: 20, lengthMeters: 30);

Room house() => const Room(
      id: 'rm_1',
      name: 'Living 1',
      kind: RoomKind.living,
      x: 2,
      y: 2,
      width: 6,
      height: 5,
    );

SiteZone zone({
  String id = 'zn_1',
  SiteZoneKind kind = SiteZoneKind.garden,
  double x = 2,
  double y = 10,
  double width = 6,
  double height = 5,
}) =>
    SiteZone(
      id: id,
      kind: kind,
      x: x,
      y: y,
      width: width,
      height: height,
    );

void main() {
  group('plan serialisation', () {
    test('rooms and zones survive a round trip through one array', () {
      final FloorPlan plan = FloorPlan(
        rooms: <Room>[house()],
        zones: <SiteZone>[
          zone(),
          zone(id: 'zn_2', kind: SiteZoneKind.entrance, x: 2, y: 28),
        ],
      );

      final List<Map<String, dynamic>> json = plan.toJson();
      expect(json, hasLength(3));
      expect(json.where((Map<String, dynamic> e) => e['type'] == 'zone'),
          hasLength(2));

      final FloorPlan restored = FloorPlan.fromJson(json);
      expect(restored.rooms, hasLength(1));
      expect(restored.zones, hasLength(2));
      expect(restored.zones.first.kind, SiteZoneKind.garden);
      expect(restored, plan);
    });

    test('a Sprint 3 array without type tags is read as rooms', () {
      final FloorPlan restored = FloorPlan.fromJson(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'rm_9',
          'name': 'Old room',
          'kind': 'bedroom',
          'x': 0,
          'y': 0,
          'width': 4,
          'height': 4,
        },
      ]);
      expect(restored.rooms, hasLength(1));
      expect(restored.zones, isEmpty);
    });

    test('zones are found by point and by id', () {
      final FloorPlan plan =
          FloorPlan(rooms: <Room>[house()], zones: <SiteZone>[zone()]);
      expect(plan.zoneAt(3, 11)?.id, 'zn_1');
      expect(plan.zoneAt(19, 29), isNull);
      expect(plan.zoneById('zn_1')?.kind, SiteZoneKind.garden);
      expect(plan.zoneCount, 1);
      expect(plan.count, 1);
    });
  });

  group('site rules', () {
    test('a zone that is too small is an error', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(
          rooms: <Room>[house()],
          zones: <SiteZone>[zone(width: 1, height: 1)],
        ),
        land: land(),
      );
      expect(
        violations.any((RuleViolation v) =>
            v.code == 'zone_too_small' && v.isError),
        isTrue,
      );
    });

    test('a zone off the land is an error', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(
          rooms: <Room>[house()],
          zones: <SiteZone>[zone(x: 18, width: 6)],
        ),
        land: land(),
      );
      expect(
        violations.any((RuleViolation v) => v.code == 'zone_outside_plot'),
        isTrue,
      );
    });

    test('a zone on top of the house is only a warning', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(
          rooms: <Room>[house()],
          zones: <SiteZone>[zone(x: 3, y: 3)],
        ),
        land: land(),
      );
      final RuleViolation violation = violations.firstWhere(
        (RuleViolation v) => v.code == 'zone_over_building',
      );
      expect(violation.isError, isFalse);
      expect(BuildingRules.canSave(violations), isTrue);
    });

    test('a valid garden passes cleanly', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(rooms: <Room>[house()], zones: <SiteZone>[zone()]),
        land: land(),
      );
      expect(
        violations.where((RuleViolation v) =>
            v.code.startsWith('zone_') && v.isError),
        isEmpty,
      );
    });

    test('zones alone still get validated', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(zones: <SiteZone>[zone(width: 0.5, height: 0.5)]),
        land: land(),
      );
      expect(violations, isNotEmpty);
    });
  });

  group('zone editing', () {
    test('dragging creates a snapped zone of the active kind', () {
      final FloorPlanController controller =
          FloorPlanController(land: land())..setTool(PlanTool.zone);
      controller.setZoneKind(SiteZoneKind.driveway);

      final SiteZone? created = controller.addZoneFromDrag(
        const PlotPoint(x: 1.1, y: 12.4),
        const PlotPoint(x: 7.6, y: 18.9),
      );

      expect(created, isNotNull);
      expect(created!.kind, SiteZoneKind.driveway);
      expect(created.x, 1.0);
      expect(created.y, 12.5);
      expect(created.width, 6.5);
      expect(created.height, 6.5);
      expect(controller.selectedZoneId, created.id);
      expect(controller.isDirty, isTrue);
    });

    test('a drag below the kind minimum is rejected with a message', () {
      final FloorPlanController controller =
          FloorPlanController(land: land())..setTool(PlanTool.zone);
      controller.setZoneKind(SiteZoneKind.garden);

      final SiteZone? created = controller.addZoneFromDrag(
        const PlotPoint(x: 1, y: 1),
        const PlotPoint(x: 1.5, y: 1.5),
      );

      expect(created, isNull);
      expect(controller.lastMessage, contains('Garden'));
      expect(controller.plan.zones, isEmpty);
    });

    test('moving a zone snaps and stays on the land', () {
      final FloorPlanController controller = FloorPlanController(
        land: land(),
        savedPlan: FloorPlan(zones: <SiteZone>[zone()]),
      );

      expect(controller.moveZone('zn_1', 3.13, 20.87), isTrue);
      final SiteZone moved = controller.plan.zoneById('zn_1')!;
      expect(moved.x, 3.25);
      expect(moved.y, 20.75);

      controller.moveZone('zn_1', 999, 999);
      final SiteZone clamped = controller.plan.zoneById('zn_1')!;
      expect(clamped.right, lessThanOrEqualTo(20));
      expect(clamped.bottom, lessThanOrEqualTo(30));
    });

    test('selecting a room clears the zone selection and vice versa', () {
      final FloorPlanController controller = FloorPlanController(
        land: land(),
        savedPlan: FloorPlan(
          rooms: <Room>[house()],
          zones: <SiteZone>[zone()],
        ),
      );

      controller.selectZone('zn_1');
      expect(controller.selectedZoneId, 'zn_1');

      controller.selectRoom('rm_1');
      expect(controller.selectedZoneId, isNull);
      expect(controller.selectedRoomId, 'rm_1');

      controller.selectZone('zn_1');
      expect(controller.selectedRoomId, isNull);
    });

    test('deleteSelection removes whichever is selected', () {
      final FloorPlanController controller = FloorPlanController(
        land: land(),
        savedPlan: FloorPlan(
          rooms: <Room>[house()],
          zones: <SiteZone>[zone()],
        ),
      );

      controller.selectZone('zn_1');
      controller.deleteSelection();
      expect(controller.plan.zones, isEmpty);
      expect(controller.plan.rooms, hasLength(1));

      controller.selectRoom('rm_1');
      controller.deleteSelection();
      expect(controller.plan.rooms, isEmpty);
    });

    test('selectZoneAt hit tests the topmost zone', () {
      final FloorPlanController controller = FloorPlanController(
        land: land(),
        savedPlan: FloorPlan(zones: <SiteZone>[zone()]),
      );
      expect(controller.selectZoneAt(3, 11)?.id, 'zn_1');
      expect(controller.selectZoneAt(19, 1), isNull);
    });
  });

  group('3D scene with site zones', () {
    test('each zone becomes one flat patch', () {
      final BuildingScene scene = BuildingScene.fromPlan(
        FloorPlan(
          rooms: <Room>[house()],
          zones: <SiteZone>[
            zone(),
            zone(id: 'zn_2', kind: SiteZoneKind.path, x: 2, y: 20),
          ],
        ),
      );
      final List<SceneFace> patches = scene.faces
          .where((SceneFace face) => face.kind == FaceKind.site)
          .toList();
      expect(patches, hasLength(2));
      expect(patches.first.centroid.z, lessThan(0.1));
    });
  });
}
