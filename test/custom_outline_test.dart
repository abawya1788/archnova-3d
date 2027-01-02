import 'package:archnova_3d/features/projects/domain/custom_outline.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sprint 10: a boundary entered side by side, like a deed describes it.
void main() {
  group('custom sides', () {
    test('four sides that come back home form a rectangle', () {
      final OutlineResult result = CustomOutline.build(
        CustomOutline.rectangleSides(north: 40, east: 30, south: 40, west: 30),
      );

      expect(result.isValid, isTrue);
      expect(result.error, isNull);
      expect(result.points, hasLength(4));

      final LandPlot plot = LandPlot.polygon(result.points);
      expect(plot.areaSqm, closeTo(1200, 0.01));
      expect(plot.perimeterMeters, closeTo(140, 0.01));
    });

    test('a real L-shape is accepted and measured', () {
      final OutlineResult result = CustomOutline.build(const <OutlineSide>[
        OutlineSide(direction: CompassSide.north, lengthMeters: 30),
        OutlineSide(direction: CompassSide.east, lengthMeters: 20),
        OutlineSide(direction: CompassSide.south, lengthMeters: 10),
        OutlineSide(direction: CompassSide.west, lengthMeters: 10),
        OutlineSide(direction: CompassSide.south, lengthMeters: 20),
        OutlineSide(direction: CompassSide.west, lengthMeters: 10),
      ]);

      expect(result.isValid, isTrue);
      // 20x10 block (200) + 10x20 block (200) = 400 m².
      expect(LandPlot.polygon(result.points).areaSqm, closeTo(400, 0.01));
    });

    test('an outline that does not close reports the gap', () {
      final OutlineResult result = CustomOutline.build(const <OutlineSide>[
        OutlineSide(direction: CompassSide.north, lengthMeters: 40),
        OutlineSide(direction: CompassSide.east, lengthMeters: 30),
        OutlineSide(direction: CompassSide.south, lengthMeters: 40),
        OutlineSide(direction: CompassSide.west, lengthMeters: 20),
      ]);

      expect(result.isValid, isFalse);
      expect(result.points, isEmpty);
      expect(result.gapMeters, closeTo(10, 0.01));
      expect(result.error, contains('does not close'));
    });

    test(
      'fewer than three sides, zero lengths and flat shapes are rejected',
      () {
        expect(
          CustomOutline.build(const <OutlineSide>[
            OutlineSide(direction: CompassSide.north, lengthMeters: 10),
            OutlineSide(direction: CompassSide.south, lengthMeters: 10),
          ]).error,
          'Add at least three sides.',
        );

        expect(
          CustomOutline.build(const <OutlineSide>[
            OutlineSide(direction: CompassSide.north, lengthMeters: 10),
            OutlineSide(direction: CompassSide.east, lengthMeters: 0),
            OutlineSide(direction: CompassSide.south, lengthMeters: 10),
            OutlineSide(direction: CompassSide.west, lengthMeters: 10),
          ]).error,
          'Every side needs a length greater than zero.',
        );

        // A walk that folds back on itself closes but encloses nothing.
        expect(
          CustomOutline.build(const <OutlineSide>[
            OutlineSide(direction: CompassSide.north, lengthMeters: 10),
            OutlineSide(direction: CompassSide.south, lengthMeters: 10),
            OutlineSide(direction: CompassSide.east, lengthMeters: 10),
            OutlineSide(direction: CompassSide.west, lengthMeters: 10),
          ]).error,
          'The outline encloses no usable area.',
        );
      },
    );
  });
}
