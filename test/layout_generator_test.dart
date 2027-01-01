import 'package:archnova_3d/core/geometry/plot_geometry.dart';
import 'package:archnova_3d/features/assistant/domain/entities/design_brief.dart';
import 'package:archnova_3d/features/assistant/domain/layout_generator.dart';
import 'package:archnova_3d/features/design/domain/building_rules.dart';
import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const LandPlot villaPlot = LandPlot(
    shapeType: PlotShapeType.rectangle,
    areaSqm: 300,
    perimeterMeters: 70,
    widthMeters: 20,
    lengthMeters: 15,
  );

  List<RuleViolation> errorsOf(FloorPlan plan, LandPlot land) =>
      BuildingRules.errorsOf(
        BuildingRules.validate(plan: plan, land: land),
      );

  group('LayoutGenerator', () {
    test('places the whole programme inside the boundary', () {
      final DesignBrief brief = DesignBrief.parse(
        '3 bedrooms, 2 bathrooms, kitchen, living room',
        landAreaSqm: villaPlot.areaSqm,
      );
      final LayoutDraft draft =
          LayoutGenerator.generate(land: villaPlot, brief: brief);

      expect(draft.isEmpty, isFalse);
      expect(draft.plan.count, 7);
      expect(
        draft.plan.rooms.map((Room r) => r.kind).toSet(),
        <RoomKind>{
          RoomKind.living,
          RoomKind.kitchen,
          RoomKind.bedroom,
          RoomKind.bathroom,
        },
      );
      expect(errorsOf(draft.plan, villaPlot), isEmpty);
    });

    test('rooms tile the footprint without overlapping', () {
      final DesignBrief brief =
          DesignBrief.parse('4 bedrooms, 2 bathrooms, kitchen', landAreaSqm: 300);
      final FloorPlan plan =
          LayoutGenerator.generate(land: villaPlot, brief: brief).plan;

      for (int i = 0; i < plan.rooms.length; i++) {
        for (int j = i + 1; j < plan.rooms.length; j++) {
          expect(
            plan.rooms[i].overlaps(plan.rooms[j]),
            isFalse,
            reason: '${plan.rooms[i].name} overlaps ${plan.rooms[j].name}',
          );
        }
      }

      // A treemap partitions the footprint: every corner of the land stays
      // outside the building, and nothing sticks out of the plot.
      for (final Room room in plan.rooms) {
        for (final PlotPoint corner in <PlotPoint>[
          PlotPoint(x: room.x, y: room.y),
          PlotPoint(x: room.right, y: room.y),
          PlotPoint(x: room.right, y: room.bottom),
          PlotPoint(x: room.x, y: room.bottom),
        ]) {
          expect(polygonContainsPoint(villaPlot.corners, corner), isTrue);
          expect(corner.x, greaterThanOrEqualTo(0));
          expect(corner.y, greaterThanOrEqualTo(0));
          expect(corner.x, lessThanOrEqualTo(20));
          expect(corner.y, lessThanOrEqualTo(15));
        }
      }
    });

    test('keeps the footprint under the coverage limit', () {
      final DesignBrief brief = DesignBrief.parse(
        '5 bedrooms, 3 bathrooms, kitchen, living room, garage',
        landAreaSqm: 300,
      );
      final FloorPlan plan =
          LayoutGenerator.generate(land: villaPlot, brief: brief).plan;

      expect(
        plan.builtArea / villaPlot.areaSqm,
        lessThanOrEqualTo(BuildingRules.maxCoverageRatio + 0.001),
      );
      expect(errorsOf(plan, villaPlot), isEmpty);
    });

    test('gives every room a door and an outside wall a window', () {
      final DesignBrief brief =
          DesignBrief.parse('2 bedrooms, kitchen', landAreaSqm: 300);
      final FloorPlan plan =
          LayoutGenerator.generate(land: villaPlot, brief: brief).plan;

      for (final Room room in plan.rooms) {
        expect(room.hasDoor, isTrue, reason: '${room.name} has no door');
        expect(
          room.openings.any((RoomOpening o) => o.kind == OpeningKind.window),
          isTrue,
          reason: '${room.name} has no window',
        );
      }
    });

    test('snaps every coordinate to the editor grid', () {
      final DesignBrief brief =
          DesignBrief.parse('3 bedrooms, kitchen', landAreaSqm: 300);
      final FloorPlan plan =
          LayoutGenerator.generate(land: villaPlot, brief: brief).plan;

      for (final Room room in plan.rooms) {
        for (final double value in <double>[
          room.x,
          room.y,
          room.width,
          room.height,
        ]) {
          expect(
            (value / LayoutGenerator.gridStepM) % 1,
            closeTo(0, 0.001),
            reason: '${room.name} is not on the grid ($value)',
          );
        }
      }
    });

    test('is deterministic', () {
      final DesignBrief brief =
          DesignBrief.parse('3 bedrooms, kitchen', landAreaSqm: 300);

      final LayoutDraft first =
          LayoutGenerator.generate(land: villaPlot, brief: brief);
      final LayoutDraft second =
          LayoutGenerator.generate(land: villaPlot, brief: brief);

      expect(
        first.plan.rooms.map((Room r) => r.toJson()).toList(),
        second.plan.rooms.map((Room r) => r.toJson()).toList(),
      );
    });

    test('adds a garden band when the plot has room in front', () {
      final DesignBrief brief =
          DesignBrief.parse('2 bedrooms, kitchen', landAreaSqm: 300);
      final LayoutDraft draft =
          LayoutGenerator.generate(land: villaPlot, brief: brief);

      expect(draft.plan.zones, isNotEmpty);
      expect(errorsOf(draft.plan, villaPlot), isEmpty);
    });

    test('drops optional rooms instead of breaking the rules on a small plot',
        () {
      const LandPlot smallPlot = LandPlot(
        shapeType: PlotShapeType.rectangle,
        areaSqm: 90,
        perimeterMeters: 38,
        widthMeters: 10,
        lengthMeters: 9,
      );
      final DesignBrief brief = DesignBrief.parse(
        '4 bedrooms, 3 bathrooms, kitchen, living room, garage, office',
        landAreaSqm: smallPlot.areaSqm,
      );
      final LayoutDraft draft =
          LayoutGenerator.generate(land: smallPlot, brief: brief);

      expect(draft.isEmpty, isFalse);
      expect(draft.plan.count, lessThan(10));
      expect(
        draft.notes.any((String note) => note.contains('left out')),
        isTrue,
      );
      expect(errorsOf(draft.plan, smallPlot), isEmpty);
    });

    test('fits an L-shaped plot without crossing the boundary', () {
      final LandPlot lPlot = LandPlot.polygon(<PlotPoint>[
        const PlotPoint(x: 0, y: 0),
        const PlotPoint(x: 24, y: 0),
        const PlotPoint(x: 24, y: 10),
        const PlotPoint(x: 12, y: 10),
        const PlotPoint(x: 12, y: 22),
        const PlotPoint(x: 0, y: 22),
      ]);
      final DesignBrief brief =
          DesignBrief.parse('2 bedrooms, kitchen, living room', landAreaSqm: lPlot.areaSqm);
      final LayoutDraft draft =
          LayoutGenerator.generate(land: lPlot, brief: brief);

      expect(draft.isEmpty, isFalse);
      expect(errorsOf(draft.plan, lPlot), isEmpty);
    });

    test('refuses a plot that has no land boundary', () {
      const LandPlot emptyLand = LandPlot(
        shapeType: PlotShapeType.rectangle,
        areaSqm: 0,
        perimeterMeters: 0,
      );
      final DesignBrief brief = DesignBrief.parse('2 bedrooms', landAreaSqm: 0);
      final LayoutDraft draft =
          LayoutGenerator.generate(land: emptyLand, brief: brief);

      expect(draft.isEmpty, isTrue);
      expect(draft.notes, isNotEmpty);
    });
  });
}
