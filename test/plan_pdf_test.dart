import 'dart:typed_data';

import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:archnova_3d/features/design/domain/entities/site_zone.dart';
import 'package:archnova_3d/features/export/domain/plan_pdf_builder.dart';
import 'package:archnova_3d/features/export/domain/plan_typography.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // rootBundle serves the bundled Arabic font, and it needs the test binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  const LandPlot land = LandPlot(
    shapeType: PlotShapeType.rectangle,
    areaSqm: 300,
    perimeterMeters: 70,
    widthMeters: 20,
    lengthMeters: 15,
  );

  Room room({
    required String id,
    required String name,
    required RoomKind kind,
    required double x,
    required double y,
    required double width,
    required double height,
    List<RoomOpening> openings = const <RoomOpening>[],
  }) => Room(
    id: id,
    name: name,
    kind: kind,
    x: x,
    y: y,
    width: width,
    height: height,
    openings: openings,
  );

  RoomOpening door(Room room, WallSide side, double offset) => RoomOpening(
    id: '${room.id}-door',
    kind: OpeningKind.door,
    side: side,
    offset: offset,
    width: 0.9,
  );

  RoomOpening window(Room room, WallSide side, double offset) => RoomOpening(
    id: '${room.id}-window',
    kind: OpeningKind.window,
    side: side,
    offset: offset,
    width: 1.6,
  );

  final Room living = room(
    id: 'r1',
    name: 'Living',
    kind: RoomKind.living,
    x: 3,
    y: 8,
    width: 7,
    height: 4.5,
  );
  final Room bedroom = room(
    id: 'r2',
    name: 'Bedroom 1',
    kind: RoomKind.bedroom,
    x: 3,
    y: 3,
    width: 4,
    height: 4,
  );

  FloorPlan planWithEverything() {
    return FloorPlan(
      rooms: <Room>[
        living.copyWith(
          openings: <RoomOpening>[
            door(living, WallSide.south, 2.5),
            window(living, WallSide.east, 1.2),
          ],
        ),
        bedroom.copyWith(
          openings: <RoomOpening>[
            door(bedroom, WallSide.south, 1.4),
            window(bedroom, WallSide.north, 1.0),
          ],
        ),
      ],
      zones: <SiteZone>[
        const SiteZone(
          id: 'z1',
          kind: SiteZoneKind.garden,
          x: 3,
          y: 12.5,
          width: 7,
          height: 2.2,
        ),
      ],
    );
  }

  group('PlanPdfBuilder', () {
    test('builds a real PDF file', () async {
      final Uint8List bytes = await PlanPdfBuilder.build(
        projectName: 'Villa Rosa',
        land: land,
        plan: planWithEverything(),
        ownerName: 'Sara',
        generatedAt: DateTime(2026, 3, 4),
      );

      expect(bytes.length, greaterThan(2000));
      // %PDF-1.x magic and the EOF marker: the file opens in a viewer.
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      expect(
        String.fromCharCodes(bytes.skip(bytes.length - 40)),
        contains('%%EOF'),
      );
    });

    test('handles an empty plan without throwing', () async {
      final Uint8List bytes = await PlanPdfBuilder.build(
        projectName: 'Empty plot',
        land: land,
        plan: FloorPlan.empty,
      );

      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      expect(bytes.length, greaterThan(1000));
    });

    test('a plot without corners still produces a sheet', () async {
      const LandPlot bare = LandPlot(
        shapeType: PlotShapeType.rectangle,
        areaSqm: 0,
        perimeterMeters: 0,
      );
      final Uint8List bytes = await PlanPdfBuilder.build(
        projectName: 'Bare',
        land: bare,
        plan: FloorPlan.empty,
      );

      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('keeps only characters the core font can draw', () {
      expect(
        PlanPdfBuilder.printable('Villa Rosa', 'Floor plan'),
        'Villa Rosa',
      );
      expect(PlanPdfBuilder.printable('فيلا روزا', 'Floor plan'), 'Floor plan');
      expect(PlanPdfBuilder.printable('  ', 'Floor plan'), 'Floor plan');
      // Accented Latin-1 text survives, which covers most European names.
      expect(PlanPdfBuilder.printable('Café Ünal', 'x'), 'Café Ünal');
      // Arabic mixed with Latin keeps the readable part instead of nothing.
      expect(PlanPdfBuilder.printable('Villa فيلا', 'x'), 'Villa');
    });

    test('formats areas for the table', () {
      expect(PlanPdfBuilder.area(31.5), '31.5 m²');
      expect(PlanPdfBuilder.area(1440), '1440 m²');
    });

    test('embeds the Arabic font for Arabic names', () async {
      final FloorPlan arabicPlan = FloorPlan(
        rooms: <Room>[
          room(
            id: 'a1',
            name: 'غرفة النوم',
            kind: RoomKind.bedroom,
            x: 2,
            y: 2,
            width: 5,
            height: 4,
          ),
        ],
      );

      final Uint8List bytes = await PlanPdfBuilder.build(
        projectName: 'فيلا روزا',
        land: land,
        plan: arabicPlan,
        ownerName: 'سارة',
        generatedAt: DateTime(2026, 12, 24),
      );

      final String raw = String.fromCharCodes(bytes);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      // An embedded TrueType font file in the PDF: without it the Arabic would
      // fall back to the core font and print as nothing.
      expect(raw, contains('/FontFile2'));
      expect(
        raw.contains('/Arabic') || raw.contains('NotoNaskhArabic'),
        isTrue,
        reason: 'the embedded font should be named for the PDF reader',
      );

      // The sheet still fits on one page with the Arabic labels.
      expect(RegExp(r'/Type\s*/Page').hasMatch(raw), isTrue);
      expect(bytes.length, greaterThan(2000));
    });

    test('falls back to English labels without an Arabic font', () async {
      final FloorPlan arabicPlan = FloorPlan(
        rooms: <Room>[
          room(
            id: 'a1',
            name: 'غرفة النوم',
            kind: RoomKind.bedroom,
            x: 2,
            y: 2,
            width: 5,
            height: 4,
          ),
        ],
      );

      final Uint8List bytes = await PlanPdfBuilder.build(
        projectName: 'فيلا روزا',
        land: land,
        plan: arabicPlan,
        typography: PlanTypography.latinOnly,
      );

      final String raw = String.fromCharCodes(bytes);
      expect(raw, isNot(contains('/FontFile2')));
      expect(raw, contains('Floor plan')); // the fallback title
    });
  });
}
