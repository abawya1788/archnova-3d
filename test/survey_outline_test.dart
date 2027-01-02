import 'package:archnova_3d/core/geometry/plot_geometry.dart';
import 'package:archnova_3d/features/projects/domain/custom_outline.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:archnova_3d/features/projects/domain/survey_outline.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sprint 12: survey-grade boundary input — bearings, coordinates, closure.
void main() {
  group('survey sides', () {
    test('the L-shaped example closes and measures 244 m²', () {
      final SurveyResult result = SurveyOutline.build(
        SurveyOutline.lShapeExample(),
      );

      expect(result.error, isNull);
      expect(result.isValid, isTrue);
      expect(result.points, hasLength(6));
      expect(result.gapMeters, closeTo(0, 0.0001));
      expect(result.areaSqm, closeTo(244, 0.01));
      expect(result.perimeterMeters, closeTo(70, 0.01));
      expect(LandPlot.polygon(result.points).areaSqm, closeTo(244, 0.01));
    });

    test('a 20 × 30 m deed rectangle is 600 m²', () {
      final SurveyResult result = SurveyOutline.build(const <SurveySide>[
        SurveySide(direction: CompassSide.north, lengthMeters: 20),
        SurveySide(direction: CompassSide.east, lengthMeters: 30),
        SurveySide(direction: CompassSide.south, lengthMeters: 20),
        SurveySide(direction: CompassSide.west, lengthMeters: 30),
      ]);

      expect(result.isValid, isTrue);
      expect(result.areaSqm, closeTo(600, 0.01));
      expect(result.perimeterMeters, closeTo(100, 0.01));
      expect(result.angles, hasLength(4));
      for (final double angle in result.angles) {
        expect(angle, closeTo(90, 0.01));
      }
      expect(result.anglesTotal, closeTo(result.expectedAnglesTotal, 0.01));
    });

    test('the corners are shifted into the first quadrant', () {
      final SurveyResult result = SurveyOutline.build(
        SurveyOutline.lShapeExample(),
      );

      expect(result.points.every((PlotPoint p) => p.x >= 0 && p.y >= 0), isTrue);
      final PlotBounds bounds = PlotBounds.of(result.points);
      expect(bounds.width, closeTo(15, 0.01));
      expect(bounds.height, closeTo(20, 0.01));
      // The survey frame keeps the first peg at the origin.
      expect(result.surveyedCorners.first, const PlotPoint(x: 0, y: 0));
    });

    test('north that overshoots south is named, not just measured', () {
      final SurveyResult result = SurveyOutline.build(const <SurveySide>[
        SurveySide(direction: CompassSide.north, lengthMeters: 20),
        SurveySide(direction: CompassSide.east, lengthMeters: 15),
        SurveySide(direction: CompassSide.south, lengthMeters: 12),
        SurveySide(direction: CompassSide.west, lengthMeters: 7),
        SurveySide(direction: CompassSide.south, lengthMeters: 4),
        SurveySide(direction: CompassSide.west, lengthMeters: 8),
      ]);

      expect(result.isValid, isFalse);
      expect(result.isClosed, isFalse);
      expect(result.gapMeters, closeTo(4, 0.01));
      expect(result.error, contains('The north sides add up to 20.00 m'));
      expect(result.error, contains('the south sides add up to 16.00 m'));
      expect(result.error, contains('4.00 m is missing'));
    });

    test('east that overshoots west is named as well', () {
      final SurveyResult result = SurveyOutline.build(const <SurveySide>[
        SurveySide(direction: CompassSide.north, lengthMeters: 10),
        SurveySide(direction: CompassSide.east, lengthMeters: 12),
        SurveySide(direction: CompassSide.south, lengthMeters: 10),
        SurveySide(direction: CompassSide.west, lengthMeters: 9),
      ]);

      expect(result.error, contains('The east sides add up to 12.00 m'));
      expect(result.error, contains('the west sides add up to 9.00 m'));
    });

    test('a deviation angle leans the side off the compass', () {
      const SurveySide side = SurveySide(
        direction: CompassSide.north,
        lengthMeters: 10,
        deviationDegrees: 30,
      );

      expect(side.deltaX, closeTo(5, 0.0001));
      expect(side.deltaY, closeTo(8.660254, 0.0001));
      expect(side.spanMeters, closeTo(10, 0.0001));
      expect(side.bearingLabel, 'N 30.0° E');
      expect(
        const SurveySide(
          direction: CompassSide.south,
          lengthMeters: 4,
        ).bearingLabel,
        'S',
      );
    });

    test('deviation is applied to every cardinal toward the next one', () {
      const double d = 20;
      expect(
        const SurveySide(
          direction: CompassSide.east,
          lengthMeters: 10,
          deviationDegrees: d,
        ).deltaY,
        closeTo(-3.4202014, 0.0001),
      );
      expect(
        const SurveySide(
          direction: CompassSide.south,
          lengthMeters: 10,
          deviationDegrees: d,
        ).deltaX,
        closeTo(-3.4202014, 0.0001),
      );
      expect(
        const SurveySide(
          direction: CompassSide.west,
          lengthMeters: 10,
          deviationDegrees: d,
        ).deltaY,
        closeTo(3.4202014, 0.0001),
      );
    });

    test('a leaning side that still closes is accepted', () {
      // Two 10 m sides leaning 30° from north and south, joined by a 5 m
      // eastward base: the closing leg is 3.660 m wide, so add it explicitly.
      final SurveyResult result = SurveyOutline.build(const <SurveySide>[
        SurveySide(
          direction: CompassSide.north,
          lengthMeters: 10,
          deviationDegrees: 30,
        ),
        SurveySide(
          direction: CompassSide.east,
          lengthMeters: 3.6602540378,
        ),
        SurveySide(
          direction: CompassSide.south,
          lengthMeters: 10,
          deviationDegrees: 30,
        ),
        SurveySide(direction: CompassSide.west, lengthMeters: 3.6602540378),
      ]);

      expect(result.error, isNull, reason: result.error);
      expect(result.gapMeters, lessThanOrEqualTo(SurveyOutline.toleranceMeters));
      // A 3.66 m base between two 10 m legs leaning 30°: 31.7 m².
      expect(result.areaSqm, closeTo(31.70, 0.05));
      expect(result.points, hasLength(4));
    });

    test('too few sides, zero lengths and wild deviations are refused', () {
      expect(
        SurveyOutline.build(const <SurveySide>[
          SurveySide(direction: CompassSide.north, lengthMeters: 10),
        ]).error,
        'Add at least three sides.',
      );
      expect(
        SurveyOutline.build(const <SurveySide>[
          SurveySide(direction: CompassSide.north, lengthMeters: 10),
          SurveySide(direction: CompassSide.east, lengthMeters: 0),
          SurveySide(direction: CompassSide.south, lengthMeters: 10),
        ]).error,
        'Every side needs a length greater than zero.',
      );
      expect(
        SurveyOutline.build(const <SurveySide>[
          SurveySide(direction: CompassSide.north, lengthMeters: 10),
          SurveySide(
            direction: CompassSide.east,
            lengthMeters: 10,
            deviationDegrees: 120,
          ),
          SurveySide(direction: CompassSide.south, lengthMeters: 10),
        ]).error,
        contains('between 0° and 89.99°'),
      );
    });
  });

  group('survey coordinates', () {
    test('the L entered as corners measures the same as the sides', () {
      final SurveyResult result = SurveyOutline.fromCoordinates(
        SurveyOutline.lShapeCorners(),
      );

      expect(result.isValid, isTrue);
      expect(result.areaSqm, closeTo(244, 0.01));
      expect(result.perimeterMeters, closeTo(70, 0.01));
      expect(result.gapMeters, closeTo(0, 0.0001));
    });

    test('a twice-repeated closing corner is still accepted', () {
      final SurveyResult result = SurveyOutline.fromCoordinates(<PlotPoint>[
        ...SurveyOutline.lShapeCorners(),
        const PlotPoint(x: 0, y: 0),
      ]);

      expect(result.isValid, isTrue);
      expect(result.points, hasLength(6));
      expect(result.areaSqm, closeTo(244, 0.01));
    });

    test('an open traverse reports the distance back to the first corner', () {
      final SurveyResult result = SurveyOutline.fromCoordinates(
        const <PlotPoint>[
          PlotPoint(x: 0, y: 0),
          PlotPoint(x: 10, y: 0),
          PlotPoint(x: 10, y: 10),
        ],
      );

      expect(result.isClosed, isFalse);
      expect(result.gapMeters, closeTo(14.142136, 0.0001));
      expect(result.error, contains('is not closed'));
    });

    test('coordinates one centimetre apart still close', () {
      final SurveyResult result = SurveyOutline.fromCoordinates(
        const <PlotPoint>[
          PlotPoint(x: 0, y: 0),
          PlotPoint(x: 10, y: 0),
          PlotPoint(x: 10, y: 10),
          PlotPoint(x: 0.009, y: 0),
        ],
      );

      expect(result.isClosed, isTrue);
      expect(result.error, isNull, reason: result.error);
    });

    test('coordinates two centimetres apart are refused with the distance', () {
      final SurveyResult result = SurveyOutline.fromCoordinates(
        const <PlotPoint>[
          PlotPoint(x: 0, y: 0),
          PlotPoint(x: 10, y: 0),
          PlotPoint(x: 10, y: 10),
          PlotPoint(x: 0, y: 0.02),
        ],
      );

      expect(result.isClosed, isFalse);
      expect(result.gapMeters, closeTo(0.02, 0.0001));
      expect(result.error, contains('is not closed'));
      expect(result.error, contains('0.02 m'));
    });

    test('a self-crossing star is refused although shoelace returns an area', () {
      // A pentagram walked corner to corner: every edge crosses two others.
      final SurveyResult result = SurveyOutline.fromCoordinates(
        const <PlotPoint>[
          PlotPoint(x: 10, y: 0),
          PlotPoint(x: -8.09, y: 5.88),
          PlotPoint(x: 3.09, y: -9.51),
          PlotPoint(x: 3.09, y: 9.51),
          PlotPoint(x: -8.09, y: -5.88),
          PlotPoint(x: 10, y: 0),
        ],
      );

      expect(result.error, contains('Two sides cross each other'));
      expect(result.isValid, isFalse);
      expect(result.areaSqm, greaterThan(1));
    });

    test('collinear corners enclose nothing', () {
      final SurveyResult result = SurveyOutline.fromCoordinates(
        const <PlotPoint>[
          PlotPoint(x: 0, y: 0),
          PlotPoint(x: 5, y: 0),
          PlotPoint(x: 10, y: 0),
          PlotPoint(x: 0, y: 0),
        ],
      );

      expect(result.error, 'The outline encloses no usable area.');
    });

    test('fewer than three corners is refused', () {
      expect(
        SurveyOutline.fromCoordinates(const <PlotPoint>[
          PlotPoint(x: 0, y: 0),
          PlotPoint(x: 1, y: 1),
        ]).error,
        'Add at least three corners.',
      );
    });
  });

  group('angles and area helpers', () {
    test('interior angles of a square are four right angles', () {
      final List<double> angles = interiorAngles(const <PlotPoint>[
        PlotPoint(x: 0, y: 0),
        PlotPoint(x: 10, y: 0),
        PlotPoint(x: 10, y: 10),
        PlotPoint(x: 0, y: 10),
      ]);

      expect(angles, hasLength(4));
      for (final double angle in angles) {
        expect(angle, closeTo(90, 0.001));
      }
      expect(angles.fold<double>(0, (double a, double b) => a + b),
          closeTo(360, 0.001));
    });

    test('the inner corner of an L reads 270°', () {
      final SurveyResult result = SurveyOutline.fromCoordinates(
        SurveyOutline.lShapeCorners(),
      );

      expect(result.angles.where((double a) => a > 180), hasLength(1));
      expect(result.angles.reduce((double a, double b) => a > b ? a : b),
          closeTo(270, 0.01));
      expect(result.anglesTotal, closeTo(720, 0.01));
      expect(result.expectedAnglesTotal, 720);
    });

    test('area is orientation independent and perimeter is closed', () {
      const List<PlotPoint> clockwise = <PlotPoint>[
        PlotPoint(x: 0, y: 0),
        PlotPoint(x: 0, y: 10),
        PlotPoint(x: 10, y: 10),
        PlotPoint(x: 10, y: 0),
      ];
      expect(polygonAreaSqm(clockwise), closeTo(100, 0.001));
      expect(polygonAreaSqm(clockwise.reversed.toList()), closeTo(100, 0.001));
      expect(polygonPerimeterMeters(clockwise), closeTo(40, 0.001));
    });
  });

  group('closure failures', () {
    const List<SurveySide> brokenSouth = <SurveySide>[
      SurveySide(direction: CompassSide.north, lengthMeters: 20),
      SurveySide(direction: CompassSide.east, lengthMeters: 15),
      SurveySide(direction: CompassSide.south, lengthMeters: 10),
      SurveySide(direction: CompassSide.west, lengthMeters: 7),
      SurveySide(direction: CompassSide.south, lengthMeters: 8),
      SurveySide(direction: CompassSide.west, lengthMeters: 8),
    ];

    test('the failure carries a dictionary key and its numbers', () {
      final SurveyResult result = SurveyOutline.build(brokenSouth);

      expect(result.isValid, isFalse);
      expect(
        result.errorKey,
        'The north sides add up to {0} m but the south sides add up to {1} m '
        '— {2} m is missing before the boundary closes.',
      );
      expect(result.errorValues, <String>['20.00', '18.00', '2.00']);
    });

    test('localisedError fills the placeholders in the given language', () {
      final SurveyResult result = SurveyOutline.build(brokenSouth);

      String fakeTranslate(String key) => key.replaceAll('north', 'NORTH');
      final String? localised = result.localisedError(fakeTranslate);

      expect(localised, contains('NORTH sides add up to 20.00 m'));
      expect(localised, isNot(contains('{0}')));
      expect(localised, isNot(contains('{2}')));
      // The plain English sentence stays available for logs and tests.
      expect(
        result.error,
        'The north sides add up to 20.00 m but the south sides add up to '
        '18.00 m — 2.00 m is missing before the boundary closes.',
      );
    });
  });
}
