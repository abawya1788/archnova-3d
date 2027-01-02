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
}
