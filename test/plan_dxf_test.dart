import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:archnova_3d/features/design/domain/entities/site_zone.dart';
import 'package:archnova_3d/features/export/data/plan_export_service.dart';
import 'package:archnova_3d/features/export/domain/plan_dxf_writer.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reads the DXF back the way a CAD program does: a flat list of group-code /
/// value pairs, so the tests assert on the file rather than on the writer.
class _Dxf {
  _Dxf._(this.pairs);

  factory _Dxf.parse(String text) {
    final List<String> lines = text.split('\r\n');
    final List<MapEntry<int, String>> pairs = <MapEntry<int, String>>[];
    for (int i = 0; i + 1 < lines.length; i += 2) {
      pairs.add(MapEntry<int, String>(int.parse(lines[i]), lines[i + 1]));
    }
    return _Dxf._(pairs);
  }

  final List<MapEntry<int, String>> pairs;

  Iterable<String> get codes => pairs.map((MapEntry<int, String> p) => p.value);

  bool contains(int code, String value) =>
      pairs.any((MapEntry<int, String> p) => p.key == code && p.value == value);

  /// Every entity: the 0 group that names its type, plus the 8 group that names
  /// its layer, up to the next 0 group.
  List<Map<String, String>> get entities {
    final List<Map<String, String>> out = <Map<String, String>>[];
    Map<String, String>? current;
    for (final MapEntry<int, String> pair in pairs) {
      if (pair.key == 0) {
        if (current != null) out.add(current);
        current = <String, String>{'type': pair.value};
      } else if (current != null) {
        current[pair.key.toString()] = pair.value;
      }
    }
    if (current != null) out.add(current);
    return out;
  }

  List<Map<String, String>> ofType(String type) =>
      entities.where((Map<String, String> e) => e['type'] == type).toList();

  List<Map<String, String>> onLayer(String layer) =>
      entities.where((Map<String, String> e) => e['8'] == layer).toList();

  /// Every POLYLINE on [layer] as a list of (x, y) corners, in drawing order.
  ///
  /// Only VERTEX records are corners: the POLYLINE header carries an elevation
  /// point of its own.
  List<List<List<double>>> polylines(String layer) {
    final List<List<List<double>>> out = <List<List<double>>>[];
    List<List<double>>? current;
    for (final Map<String, String> entity in entities) {
      switch (entity['type']) {
        case 'POLYLINE':
          current = entity['8'] == layer ? <List<double>>[] : null;
          if (current != null) out.add(current);
        case 'VERTEX':
          current?.add(<double>[
            double.parse(entity['10']!),
            double.parse(entity['20']!),
          ]);
        default:
          current = null;
      }
    }
    return out;
  }

  /// The first polyline on [layer] — the land boundary for SITE.
  List<List<double>> vertices(String layer) => polylines(layer).first;
}

void main() {
  final LandPlot land = LandPlot.rectangle(widthMeters: 20, lengthMeters: 30);

  final Room living = Room(
    id: 'r1',
    name: 'Living',
    kind: RoomKind.living,
    x: 2,
    y: 3,
    width: 6,
    height: 5,
    wallThicknessM: 0.2,
    openings: const <RoomOpening>[
      RoomOpening(
        id: 'o1',
        kind: OpeningKind.door,
        side: WallSide.south,
        offset: 2,
        width: 1,
      ),
      RoomOpening(
        id: 'o2',
        kind: OpeningKind.window,
        side: WallSide.north,
        offset: 1.5,
        width: 2,
      ),
    ],
  );

  final FloorPlan plan = FloorPlan(
    rooms: <Room>[living],
    zones: const <SiteZone>[
      SiteZone(
        id: 'z1',
        kind: SiteZoneKind.garden,
        x: 10,
        y: 2,
        width: 6,
        height: 8,
      ),
    ],
  );

  String build({FloorPlan? withPlan}) => PlanDxfWriter.build(
    projectName: 'Villa Rosa',
    land: land,
    plan: withPlan ?? plan,
    generatedAt: DateTime(2026, 12, 24),
  );

  group('DXF document structure', () {
    test('is an R12 ASCII file with header, tables, entities and EOF', () {
      final _Dxf dxf = _Dxf.parse(build());

      expect(dxf.contains(0, 'SECTION'), isTrue);
      expect(dxf.contains(2, 'HEADER'), isTrue);
      expect(dxf.contains(2, 'TABLES'), isTrue);
      expect(dxf.contains(2, 'ENTITIES'), isTrue);
      expect(dxf.contains(0, 'ENDSEC'), isTrue);
      expect(dxf.codes.last, 'EOF');
      expect(dxf.contains(9, r'$ACADVER'), isTrue);
      expect(dxf.contains(1, 'AC1009'), isTrue);
    });

    test('declares itself metric', () {
      final _Dxf dxf = _Dxf.parse(build());
      final int index = dxf.pairs.indexWhere(
        (MapEntry<int, String> p) => p.key == 9 && p.value == r'$MEASUREMENT',
      );
      expect(index, isNot(-1));
      expect(dxf.pairs[index + 1].value, '1');
    });

    test('uses CRLF line endings, like AutoCAD writes', () {
      expect(build().contains('\r\n'), isTrue);
      expect(
        RegExp('\n').allMatches(build()).length,
        RegExp('\r\n').allMatches(build()).length,
      );
    });

    test('carries the project name in a comment group', () {
      expect(build().contains('Villa Rosa'), isTrue);
    });
  });

  group('layers', () {
    test('defines the five drawing layers with colours', () {
      final _Dxf dxf = _Dxf.parse(build());
      for (final String layer in PlanDxfWriter.layerColours.keys) {
        expect(dxf.contains(2, layer), isTrue, reason: 'layer $layer missing');
      }
      expect(
        PlanDxfWriter.layerColours.keys,
        containsAll(<String>['WALLS', 'DOORS', 'WINDOWS', 'ROOMS', 'SITE']),
      );
    });

    test('every entity sits on one of those layers', () {
      final _Dxf dxf = _Dxf.parse(build());
      final Set<String> layers = PlanDxfWriter.layerColours.keys.toSet();
      for (final Map<String, String> entity in dxf.entities) {
        if (entity['type'] == 'SECTION' || entity['type'] == 'ENDSEC') continue;
        if (entity['type'] == 'TABLE' || entity['type'] == 'ENDTAB') continue;
        if (entity['type'] == 'LAYER') continue;
        if (entity['type'] == 'EOF') continue;
        expect(layers, contains(entity['8']));
      }
    });
  });

  group('SITE', () {
    test('traces the land boundary as a closed polyline in metres', () {
      final _Dxf dxf = _Dxf.parse(build());
      final List<List<double>> points = dxf.vertices('SITE');

      // 20 x 30 plot, y flipped so north is up in CAD.
      expect(points.length, 4);
      expect(points.first, <double>[0, 0]);
      expect(
        points
            .map((List<double> p) => p[0])
            .reduce((double a, double b) => a > b ? a : b),
        20,
      );
      expect(
        points
            .map((List<double> p) => p[1])
            .reduce((double a, double b) => a < b ? a : b),
        -30,
      );

      final Map<String, String> polyline = dxf
          .ofType('POLYLINE')
          .firstWhere((Map<String, String> e) => e['8'] == 'SITE');
      expect(polyline['70'], '1', reason: 'boundary must be closed');
    });

    test('writes the plot area on the same layer', () {
      final _Dxf dxf = _Dxf.parse(build());
      final Iterable<Map<String, String>> texts = dxf.ofType('TEXT');
      expect(
        texts.any(
          (Map<String, String> e) => e['8'] == 'SITE' && e['1'] == '600.0 m2',
        ),
        isTrue,
      );
    });
  });

  group('ROOMS', () {
    test('outlines each room and labels it with its area', () {
      final _Dxf dxf = _Dxf.parse(build());
      expect(dxf.vertices('ROOMS').length, 4);

      final Iterable<Map<String, String>> texts = dxf
          .ofType('TEXT')
          .where((Map<String, String> e) => e['8'] == 'ROOMS');
      expect(texts.single['1'], 'Living 30.0m2');
    });

    test('measures the room in metres, not pixels', () {
      final _Dxf dxf = _Dxf.parse(build());
      final List<List<double>> points = dxf.vertices('ROOMS');
      final List<double> xs = points.map((List<double> p) => p[0]).toList();
      final List<double> ys = points.map((List<double> p) => p[1]).toList();
      expect(xs.reduce((double a, double b) => a < b ? a : b), 2);
      expect(xs.reduce((double a, double b) => a > b ? a : b), 8);
      // Room spans plot y 3..8, so DXF y spans -8..-3.
      expect(ys.reduce((double a, double b) => a < b ? a : b), -8);
      expect(ys.reduce((double a, double b) => a > b ? a : b), -3);
    });
  });

  group('WALLS', () {
    test('draws both faces of every wall', () {
      final _Dxf dxf = _Dxf.parse(build());
      final List<Map<String, String>> walls = dxf.onLayer('WALLS');
      expect(walls, isNotEmpty);
      // 4 sides x 2 faces x 2 segments (each side is cut by one opening) plus
      // 8 end caps.
      expect(
        walls.where((Map<String, String> e) => e['type'] == 'LINE').length,
        greaterThanOrEqualTo(16),
      );
    });

    test('leaves a gap where the door sits', () {
      final _Dxf dxf = _Dxf.parse(build());
      final List<Map<String, String>> walls = dxf.onLayer('WALLS');

      // The south wall runs at DXF y = -10 (plot y = 10) and its inner face at
      // -9.8. The door covers plot x 4..5, so no wall line may cross it.
      for (final Map<String, String> line in walls) {
        final double x1 = double.parse(line['10']!);
        final double y1 = double.parse(line['20']!);
        final double x2 = double.parse(line['11']!);
        final double y2 = double.parse(line['21']!);
        if ((y1 - y2).abs() > 0.001) continue; // not horizontal
        if ((y1 + 10).abs() > 0.05) continue; // not the south wall
        final double left = x1 < x2 ? x1 : x2;
        final double right = x1 < x2 ? x2 : x1;
        final bool crossesDoor = left < 4.0 && right > 5.0;
        expect(crossesDoor, isFalse, reason: 'wall crosses the door gap');
      }
    });

    test('leaves a gap where the window sits', () {
      final _Dxf dxf = _Dxf.parse(build());
      for (final Map<String, String> line in dxf.onLayer('WALLS')) {
        final double x1 = double.parse(line['10']!);
        final double y1 = double.parse(line['20']!);
        final double x2 = double.parse(line['11']!);
        final double y2 = double.parse(line['21']!);
        if ((y1 - y2).abs() > 0.001) continue;
        if ((y1 + 3).abs() > 0.05) continue; // north wall at plot y = 3
        final double left = x1 < x2 ? x1 : x2;
        final double right = x1 < x2 ? x2 : x1;
        // Window covers plot x 3.5..5.5.
        expect(left < 3.5 && right > 5.5, isFalse);
      }
    });
  });

  group('DOORS and WINDOWS', () {
    test('a door is a leaf plus a quarter-circle swing of its own width', () {
      final _Dxf dxf = _Dxf.parse(build());
      final List<Map<String, String>> doors = dxf.onLayer('DOORS');

      final Map<String, String> arc = doors.singleWhere(
        (Map<String, String> e) => e['type'] == 'ARC',
      );
      expect(double.parse(arc['40']!), closeTo(1.0, 1e-6));

      final double start = double.parse(arc['50']!);
      final double end = double.parse(arc['51']!);
      final double sweep = (end - start) % 360;
      expect(sweep, closeTo(90, 0.001), reason: 'swing must be a quarter turn');

      final Map<String, String> leaf = doors.singleWhere(
        (Map<String, String> e) => e['type'] == 'LINE',
      );
      final double leafLength =
          ((double.parse(leaf['10']!) - double.parse(leaf['11']!)).abs() +
          (double.parse(leaf['20']!) - double.parse(leaf['21']!)).abs());
      expect(leafLength, closeTo(1.0, 1e-6));
    });

    test('a window is two glass lines across the opening', () {
      final _Dxf dxf = _Dxf.parse(build());
      final List<Map<String, String>> windows = dxf.onLayer('WINDOWS');
      expect(windows.length, 2);
      for (final Map<String, String> line in windows) {
        expect(line['type'], 'LINE');
        final double x1 = double.parse(line['10']!);
        final double x2 = double.parse(line['11']!);
        expect((x1 - x2).abs(), closeTo(2.0, 1e-6)); // window width
      }
    });
  });

  group('empty plan', () {
    test('still writes a valid, empty document', () {
      final _Dxf dxf = _Dxf.parse(build(withPlan: FloorPlan.empty));
      expect(dxf.codes.last, 'EOF');
      expect(dxf.onLayer('WALLS'), isEmpty);
      expect(dxf.onLayer('DOORS'), isEmpty);
      // The land boundary is still there to draw on.
      expect(dxf.vertices('SITE').length, 4);
    });
  });

  group('download name', () {
    test('keeps Latin letters and digits', () {
      expect(
        planFileName('Villa Rosa 2', extension: 'dxf'),
        'archnova-villa-rosa-2.dxf',
      );
    });

    test('keeps an Arabic project name', () {
      expect(
        planFileName('فيلا روزا', extension: 'pdf'),
        'archnova-فيلا-روزا.pdf',
      );
    });

    test('falls back when nothing usable is left', () {
      expect(planFileName('   ///   ', extension: 'dxf'), 'archnova-plan.dxf');
    });
  });
}
