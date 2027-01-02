import 'package:archnova_3d/core/geometry/plot_geometry.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('polygon geometry', () {
    const List<PlotPoint> square = <PlotPoint>[
      PlotPoint(x: 0, y: 0),
      PlotPoint(x: 10, y: 0),
      PlotPoint(x: 10, y: 10),
      PlotPoint(x: 0, y: 10),
    ];

    test('shoelace area is independent of winding order', () {
      expect(polygonAreaSqm(square), 100);
      expect(polygonAreaSqm(square.reversed.toList()), 100);
    });

    test('area of a triangle', () {
      const List<PlotPoint> triangle = <PlotPoint>[
        PlotPoint(x: 0, y: 0),
        PlotPoint(x: 10, y: 0),
        PlotPoint(x: 0, y: 10),
      ];
      expect(polygonAreaSqm(triangle), 50);
    });

    test('closed perimeter includes the closing edge', () {
      expect(polygonPerimeterMeters(square), 40);
    });

    test('degenerate polygons have no area', () {
      expect(polygonAreaSqm(const <PlotPoint>[]), 0);
      expect(
        polygonAreaSqm(const <PlotPoint>[
          PlotPoint(x: 0, y: 0),
          PlotPoint(x: 5, y: 0),
        ]),
        0,
      );
    });

    test('normalizePolygon drops repeated and closing points', () {
      final List<PlotPoint> messy = <PlotPoint>[
        const PlotPoint(x: 0, y: 0),
        const PlotPoint(x: 0, y: 0),
        const PlotPoint(x: 10, y: 0),
        const PlotPoint(x: 10, y: 10),
        const PlotPoint(x: 0, y: 10),
        const PlotPoint(x: 0, y: 0),
      ];

      final List<PlotPoint> normalized = normalizePolygon(messy);

      expect(normalized, hasLength(4));
      expect(normalized.first, const PlotPoint(x: 0, y: 0));
    });

    test('snapToGrid rounds to the half metre', () {
      expect(snapToGrid(3.24), 3.0);
      expect(snapToGrid(3.26), 3.5);
      expect(snapToGrid(-0.2), 0.0);
    });
  });

  group('LandPlot', () {
    test('rectangle computes area and perimeter', () {
      final LandPlot land = LandPlot.rectangle(
        widthMeters: 20,
        lengthMeters: 30,
      );

      expect(land.isValid, isTrue);
      expect(land.areaSqm, 600);
      expect(land.perimeterMeters, 100);
      expect(land.dimensionsLabel, '20 × 30 m');
      expect(land.shapeLabel, 'Rectangle');
      expect(land.polygonPointsJson, isNull);
    });

    test('polygon keeps its corners and derives the envelope', () {
      final LandPlot land = LandPlot.polygon(const <PlotPoint>[
        PlotPoint(x: 0, y: 0),
        PlotPoint(x: 12, y: 2),
        PlotPoint(x: 8, y: 14),
      ]);

      expect(land.isPolygon, isTrue);
      expect(land.points, hasLength(3));
      expect(land.widthMeters, 12);
      expect(land.lengthMeters, 14);
      expect(land.isValid, isTrue);
      expect(land.polygonPointsJson, hasLength(3));
      expect(land.shapeLabel, 'Free polygon · 3 corners');
    });

    test('polygon with fewer than three corners is invalid', () {
      final LandPlot land = LandPlot.polygon(const <PlotPoint>[
        PlotPoint(x: 0, y: 0),
        PlotPoint(x: 4, y: 4),
      ]);

      expect(land.isValid, isFalse);
    });

    test('stored plots keep server measurements untouched', () {
      final LandPlot land = LandPlot.fromStored(
        shapeType: PlotShapeType.polygon,
        areaSqm: 123.45,
        perimeterMeters: 55.5,
        widthMeters: 10,
        lengthMeters: 14,
        points: const <PlotPoint>[
          PlotPoint(x: 0, y: 0),
          PlotPoint(x: 10, y: 0),
          PlotPoint(x: 10, y: 14),
        ],
      );

      expect(land.areaSqm, 123.45);
      expect(land.perimeterMeters, 55.5);
      expect(PlotShapeType.fromDb('polygon'), PlotShapeType.polygon);
      expect(PlotShapeType.fromDb('nonsense'), PlotShapeType.rectangle);
    });
  });
}
