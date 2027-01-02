import 'package:archnova_3d/core/geometry/plot_geometry.dart';
import 'package:archnova_3d/features/projects/data/models/project_mapper.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:archnova_3d/features/projects/domain/entities/project.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'projectFromRow maps an embedded plots list (PostgREST to-many shape)',
    () {
      final Project project = projectFromRow(<String, dynamic>{
        'id': 'prj_1',
        'name': 'Cascade Courtyard House',
        'location': 'Boulder, CO',
        'status': 'in_progress',
        'rooms': 9,
        'palette_index': 2,
        'created_at': '2026-01-05T10:00:00Z',
        'updated_at': '2026-02-10T12:30:00Z',
        'plots': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'plot_1',
            'shape_type': 'polygon',
            'width_m': 12,
            'length_m': 14,
            'area_sqm': 84.5,
            'perimeter_m': 40,
            'polygon_points': <Map<String, dynamic>>[
              <String, dynamic>{'x': 0, 'y': 0},
              <String, dynamic>{'x': 12, 'y': 0},
              <String, dynamic>{'x': 8, 'y': 14},
            ],
          },
        ],
      });

      expect(project.name, 'Cascade Courtyard House');
      expect(project.status, ProjectStatus.inProgress);
      expect(project.paletteIndex, 2);
      expect(project.rooms, 9);
      expect(project.land.shapeType, PlotShapeType.polygon);
      expect(project.land.areaSqm, 84.5);
      expect(project.land.points, hasLength(3));
      expect(project.canDesignRooms, isTrue);
      expect(project.updatedAt.isUtc, isFalse);
    },
  );

  test('projectFromRow tolerates a single embedded object and nulls', () {
    final Project project = projectFromRow(<String, dynamic>{
      'id': 'prj_2',
      'name': '  ',
      'location': null,
      'status': null,
      'rooms': null,
      'plots': <String, dynamic>{
        'shape_type': 'rectangle',
        'width_m': 20,
        'length_m': 30,
        'area_sqm': 600,
        'perimeter_m': 100,
        'polygon_points': null,
      },
    });

    expect(project.name, 'Untitled project');
    expect(project.location, 'Unassigned');
    expect(project.status, ProjectStatus.planning);
    expect(project.rooms, 0);
    expect(project.land.areaSqm, 600);
    expect(project.hasLayout, isFalse);
  });

  test('a project without a plot cannot design rooms', () {
    final Project project = projectFromRow(<String, dynamic>{
      'id': 'prj_3',
      'name': 'Legacy',
      'updated_at': '2026-02-10T12:30:00Z',
    });

    expect(project.land.isValid, isFalse);
    expect(project.canDesignRooms, isFalse);
  });

  test(
    'RPC params carry dimensions for rectangles and corners for polygons',
    () {
      final Map<String, dynamic> rectangle = createProjectRpcParams(
        name: 'Plot A',
        location: '',
        land: LandPlot.rectangle(widthMeters: 20, lengthMeters: 30),
      );
      expect(rectangle['p_shape_type'], 'rectangle');
      expect(rectangle['p_width_m'], 20);
      expect(rectangle['p_length_m'], 30);
      expect(rectangle['p_location'], isNull);
      expect(rectangle['p_polygon_points'], isNull);

      final Map<String, dynamic> polygon = createProjectRpcParams(
        name: 'Plot B',
        location: 'Puglia',
        land: LandPlot.polygon(const <PlotPoint>[
          PlotPoint(x: 0, y: 0),
          PlotPoint(x: 10, y: 0),
          PlotPoint(x: 0, y: 10),
        ]),
      );
      expect(polygon['p_shape_type'], 'polygon');
      expect(polygon['p_width_m'], isNull);
      expect(polygon['p_location'], 'Puglia');
      expect(polygon['p_polygon_points'], hasLength(3));
    },
  );
}
