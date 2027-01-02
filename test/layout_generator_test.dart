import 'dart:math' as math;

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
      BuildingRules.errorsOf(BuildingRules.validate(plan: plan, land: land));

  group('LayoutGenerator', () {
    test('places the whole programme inside the boundary', () {
      final DesignBrief brief = DesignBrief.parse(
        '3 bedrooms, 2 bathrooms, kitchen, living room',
        landAreaSqm: villaPlot.areaSqm,
      );
      final LayoutDraft draft = LayoutGenerator.generate(
        land: villaPlot,
        brief: brief,
      );

      expect(draft.isEmpty, isFalse);
      // Seven requested rooms plus the corridor the programme needs.
      expect(draft.plan.count, 8);
      expect(draft.plan.rooms.map((Room r) => r.kind).toSet(), <RoomKind>{
        RoomKind.living,
        RoomKind.kitchen,
        RoomKind.bedroom,
        RoomKind.bathroom,
        RoomKind.corridor,
      });
      expect(errorsOf(draft.plan, villaPlot), isEmpty);
    });

    test('rooms tile the footprint without overlapping', () {
      final DesignBrief brief = DesignBrief.parse(
        '4 bedrooms, 2 bathrooms, kitchen',
        landAreaSqm: 300,
      );
      final FloorPlan plan = LayoutGenerator.generate(
        land: villaPlot,
        brief: brief,
      ).plan;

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
      final FloorPlan plan = LayoutGenerator.generate(
        land: villaPlot,
        brief: brief,
      ).plan;

      expect(
        plan.builtArea / villaPlot.areaSqm,
        lessThanOrEqualTo(BuildingRules.maxCoverageRatio + 0.001),
      );
      expect(errorsOf(plan, villaPlot), isEmpty);
    });

    test('gives every room a door and an outside wall a window', () {
      final DesignBrief brief = DesignBrief.parse(
        '2 bedrooms, kitchen',
        landAreaSqm: 300,
      );
      final FloorPlan plan = LayoutGenerator.generate(
        land: villaPlot,
        brief: brief,
      ).plan;

      for (final Room room in plan.rooms) {
        expect(room.hasDoor, isTrue, reason: '${room.name} has no door');
        if (room.kind == RoomKind.corridor) {
          continue; // internal, no outside wall
        }
        expect(
          room.openings.any((RoomOpening o) => o.kind == OpeningKind.window),
          isTrue,
          reason: '${room.name} has no window',
        );
      }
    });

    test('snaps every coordinate to the editor grid', () {
      final DesignBrief brief = DesignBrief.parse(
        '3 bedrooms, kitchen',
        landAreaSqm: 300,
      );
      final FloorPlan plan = LayoutGenerator.generate(
        land: villaPlot,
        brief: brief,
      ).plan;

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
      final DesignBrief brief = DesignBrief.parse(
        '3 bedrooms, kitchen',
        landAreaSqm: 300,
      );

      final LayoutDraft first = LayoutGenerator.generate(
        land: villaPlot,
        brief: brief,
      );
      final LayoutDraft second = LayoutGenerator.generate(
        land: villaPlot,
        brief: brief,
      );

      expect(
        first.plan.rooms.map((Room r) => r.toJson()).toList(),
        second.plan.rooms.map((Room r) => r.toJson()).toList(),
      );
    });

    test('adds a garden band when the plot has room in front', () {
      final DesignBrief brief = DesignBrief.parse(
        '2 bedrooms, kitchen',
        landAreaSqm: 300,
      );
      final LayoutDraft draft = LayoutGenerator.generate(
        land: villaPlot,
        brief: brief,
      );

      expect(draft.plan.zones, isNotEmpty);
      expect(errorsOf(draft.plan, villaPlot), isEmpty);
    });

    test(
      'drops optional rooms instead of breaking the rules on a small plot',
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
        final LayoutDraft draft = LayoutGenerator.generate(
          land: smallPlot,
          brief: brief,
        );

        expect(draft.isEmpty, isFalse);
        expect(draft.plan.count, lessThan(10));
        expect(
          draft.notes.any((String note) => note.contains('left out')),
          isTrue,
        );
        expect(errorsOf(draft.plan, smallPlot), isEmpty);
      },
    );

    test('fits an L-shaped plot without crossing the boundary', () {
      final LandPlot lPlot = LandPlot.polygon(<PlotPoint>[
        const PlotPoint(x: 0, y: 0),
        const PlotPoint(x: 24, y: 0),
        const PlotPoint(x: 24, y: 10),
        const PlotPoint(x: 12, y: 10),
        const PlotPoint(x: 12, y: 22),
        const PlotPoint(x: 0, y: 22),
      ]);
      final DesignBrief brief = DesignBrief.parse(
        '2 bedrooms, kitchen, living room',
        landAreaSqm: lPlot.areaSqm,
      );
      final LayoutDraft draft = LayoutGenerator.generate(
        land: lPlot,
        brief: brief,
      );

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
      final LayoutDraft draft = LayoutGenerator.generate(
        land: emptyLand,
        brief: brief,
      );

      expect(draft.isEmpty, isTrue);
      expect(draft.notes, isNotEmpty);
    });
  });

  group('LayoutGenerator corridor', () {
    Room only(List<Room> rooms, RoomKind kind) =>
        rooms.firstWhere((Room r) => r.kind == kind);

    FloorPlan planFor(String text) => LayoutGenerator.generate(
      land: villaPlot,
      brief: DesignBrief.parse(text, landAreaSqm: villaPlot.areaSqm),
    ).plan;

    test('runs from the rear wall down to the public band', () {
      final FloorPlan plan = planFor(
        '3 bedrooms, 2 bathrooms, kitchen, living room',
      );
      final Room corridor = only(plan.rooms, RoomKind.corridor);

      final double buildingTop = plan.rooms
          .map((Room r) => r.y)
          .reduce(math.min);
      final double buildingBottom = plan.rooms
          .map((Room r) => r.bottom)
          .reduce(math.max);

      // Full clear width, reaching the public band at the front.
      expect(corridor.width, LayoutGenerator.corridorWidthM);
      expect(corridor.y, closeTo(buildingTop, 0.001));
      expect(corridor.bottom, lessThan(buildingBottom));
      expect(corridor.x, greaterThan(plan.rooms.first.x));

      // Private rooms flank it, public rooms sit in front of it.
      for (final Room room in plan.rooms) {
        if (room.kind == RoomKind.bedroom || room.kind == RoomKind.bathroom) {
          expect(
            room.y,
            greaterThanOrEqualTo(corridor.y - 0.001),
            reason: '${room.name} should sit in the private block',
          );
          expect(
            room.bottom,
            lessThanOrEqualTo(corridor.bottom + 0.001),
            reason: '${room.name} should not spill past the corridor',
          );
        }
        if (room.kind == RoomKind.living ||
            room.kind == RoomKind.kitchen ||
            room.kind == RoomKind.garage ||
            room.kind == RoomKind.office) {
          expect(
            room.y,
            greaterThanOrEqualTo(corridor.bottom - 0.001),
            reason: '${room.name} should sit in the public band',
          );
        }
      }
    });

    test('every private room opens onto the corridor', () {
      final FloorPlan plan = planFor(
        '4 bedrooms, 3 bathrooms, kitchen, living room',
      );
      final Room corridor = only(plan.rooms, RoomKind.corridor);

      for (final Room room in plan.rooms) {
        if (room.kind != RoomKind.bedroom && room.kind != RoomKind.bathroom) {
          continue;
        }
        final RoomOpening door = room.openings.firstWhere(
          (RoomOpening o) => o.kind == OpeningKind.door,
        );

        // The door sits on the wall that touches the corridor, and the opening
        // stays inside the shared stretch of that wall.
        final bool onWestSide = room.right <= corridor.x + 0.001;
        expect(
          door.side,
          onWestSide ? WallSide.east : WallSide.west,
          reason: '${room.name} should open onto the corridor',
        );
        if (onWestSide) {
          expect(room.right, closeTo(corridor.x, 0.001));
        } else {
          expect(room.x, closeTo(corridor.right, 0.001));
        }

        final double openingTop = room.y + door.offset;
        final double openingBottom = openingTop + door.width;
        expect(openingTop, greaterThanOrEqualTo(corridor.y - 0.001));
        expect(openingBottom, lessThanOrEqualTo(corridor.bottom + 0.001));
      }
    });

    test('the living room reaches the corridor and the street', () {
      final FloorPlan plan = planFor(
        '3 bedrooms, 2 bathrooms, kitchen, living room',
      );
      final Room living = only(plan.rooms, RoomKind.living);
      final Room corridor = only(plan.rooms, RoomKind.corridor);
      final List<RoomOpening> doors = living.openings
          .where((RoomOpening o) => o.kind == OpeningKind.door)
          .toList();

      // One door to the corridor (north wall of the living room) and one
      // entrance on the street side (south wall).
      expect(
        doors.any((RoomOpening d) => d.side == WallSide.north),
        isTrue,
        reason: 'the living room needs a door to the corridor',
      );
      expect(
        doors.any((RoomOpening d) => d.side == WallSide.south),
        isTrue,
        reason: 'the living room needs an entrance on the street side',
      );
      expect(living.y, closeTo(corridor.bottom, 0.001));
    });

    test('the corridor itself has a door onto the living room', () {
      final FloorPlan plan = planFor(
        '3 bedrooms, 2 bathrooms, kitchen, living room',
      );
      final Room corridor = only(plan.rooms, RoomKind.corridor);
      final RoomOpening door = corridor.openings.firstWhere(
        (RoomOpening o) => o.kind == OpeningKind.door,
      );

      // A corridor runs into the public band, so its door is on the south wall.
      expect(door.side, WallSide.south);
      expect(corridor.hasDoor, isTrue);
    });

    test('small programmes skip the corridor', () {
      final FloorPlan plan = planFor('1 bedroom, kitchen');
      expect(plan.rooms.any((Room r) => r.kind == RoomKind.corridor), isFalse);
      expect(errorsOf(plan, villaPlot), isEmpty);
    });

    test('corridor plans still pass every building rule', () {
      for (final String text in <String>[
        '2 bedrooms, kitchen',
        '3 bedrooms, 2 bathrooms, kitchen, living room',
        '4 bedrooms, 3 bathrooms, kitchen, living room, garage',
        '1 bedroom, 1 bathroom, kitchen, living room',
      ]) {
        final FloorPlan plan = planFor(text);
        expect(errorsOf(plan, villaPlot), isEmpty, reason: text);
        expect(
          plan.count,
          lessThanOrEqualTo(BuildingRules.maxRooms),
          reason: text,
        );
      }
    });
  });
}
