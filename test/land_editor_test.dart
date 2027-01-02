import 'dart:math' as math;

import 'package:archnova_3d/core/geometry/plot_geometry.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:archnova_3d/features/projects/presentation/pages/new_project_page.dart';
import 'package:archnova_3d/features/projects/presentation/widgets/plot_polygon_editor.dart';
import 'package:archnova_3d/shared/widgets/gradient_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  void useTabletSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpEditor(
    WidgetTester tester,
    ValueSetter<LandPlot> onChanged,
  ) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: PlotPolygonEditor(onChanged: onChanged),
          ),
        ),
      ),
    );
  }

  Rect editorCanvas(WidgetTester tester) =>
      tester.getRect(find.byKey(editorCanvasKey));

  testWidgets('dragging on the grid traces a valid polygon', (
    WidgetTester tester,
  ) async {
    LandPlot? latest;
    await pumpEditor(tester, (LandPlot land) => latest = land);

    final Rect canvas = editorCanvas(tester);
    final TestGesture gesture = await tester.startGesture(
      canvas.topLeft + const Offset(40, 40),
    );
    await gesture.moveTo(canvas.topLeft + const Offset(240, 40));
    await gesture.moveTo(canvas.topLeft + const Offset(240, 260));
    await gesture.moveTo(canvas.topLeft + const Offset(60, 260));
    await gesture.up();
    await tester.pump();

    expect(latest, isNotNull);
    expect(latest!.isPolygon, isTrue);
    expect(latest!.points.length, greaterThanOrEqualTo(3));
    expect(latest!.isValid, isTrue);
    expect(latest!.areaSqm, greaterThan(0));
    expect(latest!.perimeterMeters, greaterThan(0));
  });

  testWidgets('tapping adds single corners and undo/clear remove them', (
    WidgetTester tester,
  ) async {
    LandPlot? latest;
    await pumpEditor(tester, (LandPlot land) => latest = land);

    final Rect canvas = editorCanvas(tester);
    for (final Offset offset in <Offset>[
      const Offset(40, 40),
      const Offset(220, 60),
      const Offset(180, 240),
    ]) {
      await tester.tapAt(canvas.topLeft + offset);
      await tester.pump();
    }

    expect(latest!.points, hasLength(3));
    expect(latest!.isValid, isTrue);

    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(latest!.points, hasLength(2));
    expect(latest!.isValid, isFalse);

    await tester.tap(find.text('Clear'));
    await tester.pump();
    expect(latest!.points, isEmpty);
  });

  testWidgets('the project form locks creation until a boundary is valid', (
    WidgetTester tester,
  ) async {
    useTabletSurface(tester);
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: NewProjectPage())),
    );
    await tester.pumpAndSettle();

    GradientButton createButton() => tester.widget<GradientButton>(
      find.widgetWithText(GradientButton, 'Save land & create project'),
    );

    expect(createButton().onPressed, isNotNull);

    // The width field is the third text field: name, location, width, length.
    await tester.enterText(find.byType(TextField).at(2), '0');
    await tester.pump();
    expect(createButton().onPressed, isNull);
    expect(find.textContaining('greater than zero'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(2), '25');
    await tester.pump();
    expect(createButton().onPressed, isNotNull);

    // Switching to the polygon editor requires drawing at least 3 corners.
    await tester.tap(find.text('Draw polygon'));
    await tester.pumpAndSettle();

    expect(find.byType(PlotPolygonEditor), findsOneWidget);
    expect(createButton().onPressed, isNull);
    expect(find.textContaining('Add at least 3 corners'), findsOneWidget);
  });

  /// Canvas position of a plot point, mirroring the editor's own transform.
  Offset canvasPoint(Rect canvas, PlotPoint point) {
    final double side = math.min(canvas.width, 380);
    final double scale = (side - 28) / 40;
    return canvas.topLeft +
        Offset(14 + point.x * scale, 14 + (40 - point.y) * scale);
  }

  Future<void> drawRectangle(WidgetTester tester) async {
    final Rect canvas = editorCanvas(tester);
    for (final Offset offset in <Offset>[
      const Offset(40, 40),
      const Offset(240, 40),
      const Offset(240, 260),
      const Offset(40, 260),
    ]) {
      await tester.tapAt(canvas.topLeft + offset);
      await tester.pump();
    }
  }

  testWidgets('tapping a side types its exact length and the area follows', (
    WidgetTester tester,
  ) async {
    LandPlot? latest;
    await pumpEditor(tester, (LandPlot land) => latest = land);
    await drawRectangle(tester);

    final double areaBefore = latest!.areaSqm;
    final double perimeterBefore = latest!.perimeterMeters;
    final Rect canvas = editorCanvas(tester);
    final Offset midpoint =
        (canvasPoint(canvas, latest!.points[0]) +
            canvasPoint(canvas, latest!.points[1])) /
        2;

    await tester.tapAt(midpoint);
    await tester.pumpAndSettle();

    expect(find.text('Side 1 · exact length'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '12');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));

    final double sideLength = latest!.points[0].distanceTo(latest!.points[1]);
    expect(sideLength, closeTo(12, 0.02));
    expect(latest!.areaSqm, isNot(closeTo(areaBefore, 0.01)));
    expect(latest!.perimeterMeters, isNot(closeTo(perimeterBefore, 0.01)));
    // The outline is still a closed polygon and carries a zero gap.
    expect(latest!.isValid, isTrue);
    expect(find.text('0.00 m'), findsOneWidget);
    expect(find.textContaining('is now 12.00 m'), findsOneWidget);
  });

  testWidgets('a length that breaks the outline is refused', (
    WidgetTester tester,
  ) async {
    LandPlot? latest;
    await pumpEditor(tester, (LandPlot land) => latest = land);
    await drawRectangle(tester);

    final List<PlotPoint> before = List<PlotPoint>.of(latest!.points);
    final Rect canvas = editorCanvas(tester);
    final Offset midpoint =
        (canvasPoint(canvas, before[0]) + canvasPoint(canvas, before[1])) / 2;

    await tester.tapAt(midpoint);
    await tester.pumpAndSettle();
    // Far beyond the 40 m drawing extent: the corner would leave the canvas.
    await tester.enterText(find.byType(TextField), '90');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));

    expect(latest!.points, before);
    expect(find.textContaining('outside the drawing area'), findsOneWidget);
  });
}
