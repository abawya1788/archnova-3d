import 'dart:io';

import 'package:archnova_3d/core/geometry/plot_geometry.dart';
import 'package:archnova_3d/features/design/domain/building_rules.dart';
import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:archnova_3d/features/design/domain/entities/site_zone.dart';
import 'package:archnova_3d/features/export/data/dxf_import_service.dart';
import 'package:archnova_3d/features/export/domain/plan_dxf_reader.dart';
import 'package:archnova_3d/features/export/domain/plan_dxf_writer.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';

/// A plan with one door and one window per room, a garden and a driveway.
FloorPlan samplePlan() {
  return FloorPlan(
    rooms: <Room>[
      Room(
        id: 'rm_living',
        name: 'Living',
        kind: RoomKind.living,
        x: 2,
        y: 2,
        width: 8,
        height: 6,
        openings: <RoomOpening>[
          RoomOpening(
            id: 'op_door',
            kind: OpeningKind.door,
            side: WallSide.south,
            offset: 2,
            width: 1.2,
          ),
          RoomOpening(
            id: 'op_window',
            kind: OpeningKind.window,
            side: WallSide.north,
            offset: 3,
            width: 2.4,
          ),
        ],
      ),
      Room(
        id: 'rm_kitchen',
        name: 'Kitchen',
        kind: RoomKind.kitchen,
        x: 11.5,
        y: 2,
        width: 5,
        height: 4,
        openings: <RoomOpening>[
          RoomOpening(
            id: 'op_door2',
            kind: OpeningKind.door,
            side: WallSide.west,
            offset: 1,
            width: 0.9,
          ),
        ],
      ),
    ],
    zones: <SiteZone>[
      SiteZone(
        id: 'zn_garden',
        kind: SiteZoneKind.garden,
        x: 16,
        y: 10,
        width: 6,
        height: 8,
      ),
    ],
  );
}

void main() {
  final LandPlot land = LandPlot.rectangle(widthMeters: 32, lengthMeters: 45);

  group('round trip', () {
    test('writer output reads back into the same plan', () {
      final FloorPlan plan = samplePlan();
      final String dxf = PlanDxfWriter.build(
        projectName: 'Round trip',
        land: land,
        plan: plan,
      );

      final DxfPlanReadResult read = PlanDxfReader.read(dxf);

      expect(read.notes, isEmpty, reason: read.notes.join('\n'));
      expect(read.rooms, hasLength(2));
      expect(read.rooms.first.name, 'Living');
      expect(read.rooms.first.kind, RoomKind.living);
      expect(read.rooms.first.x, closeTo(2, 0.001));
      expect(read.rooms.first.y, closeTo(2, 0.001));
      expect(read.rooms.first.width, closeTo(8, 0.001));
      expect(read.rooms.first.height, closeTo(6, 0.001));
      expect(read.rooms.last.name, 'Kitchen');
      expect(read.rooms.last.kind, RoomKind.kitchen);

      final Room living = read.rooms.first;
      final RoomOpening door = living
          .openingsOn(WallSide.south)
          .singleWhere((RoomOpening o) => o.kind == OpeningKind.door);
      expect(door.offset, closeTo(2, 0.001));
      expect(door.width, closeTo(1.2, 0.001));

      final RoomOpening window = living
          .openingsOn(WallSide.north)
          .singleWhere((RoomOpening o) => o.kind == OpeningKind.window);
      expect(window.offset, closeTo(3, 0.001));
      expect(window.width, closeTo(2.4, 0.001));

      expect(read.rooms.last.openings.single.side, WallSide.west);
      expect(read.zones.single.kind, SiteZoneKind.garden);
      expect(read.boundary, hasLength(4));
      expect(read.boundary.first.x, closeTo(0, 0.001));
      expect(read.boundary.first.y, closeTo(0, 0.001));
    });

    test('the imported plan keeps the same areas and passes the rules', () {
      final FloorPlan plan = samplePlan();
      final String dxf = PlanDxfWriter.build(
        projectName: 'Round trip',
        land: land,
        plan: plan,
      );

      final DxfImportOutcome outcome = const DxfImportService().importInto(
        dxf: dxf,
        land: land,
      );

      expect(outcome.roomCount, 2);
      expect(outcome.zoneCount, 1);
      expect(outcome.doorCount, 2);
      expect(outcome.windowCount, 1);
      expect(outcome.errors, isEmpty, reason: outcome.errors.join('\n'));
      expect(outcome.plan.builtArea, closeTo(plan.builtArea, 0.01));
    });
  });

  group('placement', () {
    test('a drawing far from the origin slides onto the land corner', () {
      const double ox = 500;
      const double oy = 400;
      final FloorPlan plan = samplePlan();
      final String shifted = PlanDxfWriter.build(
        projectName: 'Far away',
        land: LandPlot.polygon(const <PlotPoint>[
          PlotPoint(x: ox, y: oy),
          PlotPoint(x: ox + 32, y: oy),
          PlotPoint(x: ox + 32, y: oy + 45),
          PlotPoint(x: ox, y: oy + 45),
        ]),
        plan: FloorPlan(
          rooms: <Room>[
            for (final Room room in plan.rooms)
              room.copyWith(x: room.x + ox, y: room.y + oy),
          ],
          zones: <SiteZone>[
            for (final SiteZone zone in plan.zones)
              zone.copyWith(x: zone.x + ox, y: zone.y + oy),
          ],
        ),
      );

      final DxfImportOutcome outcome = const DxfImportService().importInto(
        dxf: shifted,
        land: land,
      );

      expect(outcome.plan.rooms.first.x, closeTo(2, 0.001));
      expect(outcome.plan.rooms.first.y, closeTo(2, 0.001));
      expect(outcome.errors, isEmpty);
    });

    test('a drawing bigger than the land is reported, not squeezed', () {
      final LandPlot smallLand = LandPlot.rectangle(
        widthMeters: 12,
        lengthMeters: 12,
      );
      final String dxf = PlanDxfWriter.build(
        projectName: 'Too big',
        land: land,
        plan: samplePlan(),
      );

      final DxfImportOutcome outcome = const DxfImportService().importInto(
        dxf: dxf,
        land: smallLand,
      );

      expect(outcome.plan.rooms.first.width, closeTo(8, 0.001));
      expect(outcome.errors, isNotEmpty);
      expect(
        outcome.errors.map((RuleViolation v) => v.code),
        contains(anyOf('room_outside_plot', 'room_in_setback')),
      );
      expect(
        outcome.notes.any(
          (String note) => note.contains('larger than the land'),
        ),
        isTrue,
      );
    });
  });

  group('units and robustness', () {
    test('a millimetre drawing is converted to metres', () {
      const String millimetres =
          '0\r\nSECTION\r\n2\r\nHEADER\r\n'
          '9\r\n\$INSUNITS\r\n70\r\n4\r\n0\r\nENDSEC\r\n'
          '0\r\nSECTION\r\n2\r\nENTITIES\r\n'
          '0\r\nLWPOLYLINE\r\n8\r\nROOMS\r\n70\r\n1\r\n'
          '10\r\n0\r\n20\r\n0\r\n10\r\n5000\r\n20\r\n0\r\n'
          '10\r\n5000\r\n20\r\n4000\r\n10\r\n0\r\n20\r\n4000\r\n'
          '0\r\nENDSEC\r\n0\r\nEOF\r\n';

      final DxfPlanReadResult read = PlanDxfReader.read(millimetres);

      expect(read.rooms.single.width, closeTo(5, 0.001));
      expect(read.rooms.single.height, closeTo(4, 0.001));
      expect(read.notes.any((String note) => note.contains('units')), isTrue);
    });

    test('LWPOLYLINE rooms are accepted', () {
      const String lwpolyline =
          '0\r\nSECTION\r\n2\r\nENTITIES\r\n'
          '0\r\nLWPOLYLINE\r\n8\r\nROOMS\r\n70\r\n1\r\n'
          '10\r\n0\r\n20\r\n0\r\n10\r\n5\r\n20\r\n0\r\n'
          '10\r\n5\r\n20\r\n4\r\n10\r\n0\r\n20\r\n4\r\n'
          '0\r\nENDSEC\r\n0\r\nEOF\r\n';

      final DxfPlanReadResult read = PlanDxfReader.read(lwpolyline);

      expect(read.rooms, hasLength(1));
      expect(read.rooms.single.width, closeTo(5, 0.001));
      expect(read.rooms.single.height, closeTo(4, 0.001));
    });

    test('text that is not a DXF is rejected with a clear message', () {
      expect(
        () => PlanDxfReader.read('hello world, definitely not a drawing'),
        throwsA(isA<DxfFormatException>()),
      );
    });

    test('a DXF without an ENTITIES section is rejected', () {
      expect(
        () => PlanDxfReader.read(
          '0\r\nSECTION\r\n2\r\nHEADER\r\n0\r\nENDSEC\r\n'
          '0\r\nEOF\r\n',
        ),
        throwsA(isA<DxfFormatException>()),
      );
    });

    test('the checked-in sample imports cleanly', () {
      final String source = File('docs/samples/villa-rosa.dxf')
          .readAsStringSync();
      final DxfImportOutcome outcome = const DxfImportService().importInto(
        dxf: source,
        land: land,
      );

      expect(outcome.roomCount, greaterThan(0));
      expect(outcome.plan.rooms.every((Room room) => room.hasDoor), isTrue);
    });
  });
}
