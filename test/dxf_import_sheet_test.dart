import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/design/presentation/widgets/dxf_import_sheet.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The import sheet: pick / paste / sample, preview, then hand the plan to the
/// editor. The DXF parsing itself is covered by `plan_dxf_import_test.dart`.

Widget harness({
  required LandPlot land,
  required ValueChanged<FloorPlan> onApply,
}) {
  return MaterialApp(
    theme: ThemeData(useMaterial3: true),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 760,
          height: 900,
          child: DxfImportSheet(land: land, onApply: onApply),
        ),
      ),
    ),
  );
}

/// The sheet is taller than the default 800×600 test surface, so give the
/// preview and its buttons room to be on screen and tappable.
void useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1000, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  final LandPlot land = LandPlot.rectangle(widthMeters: 32, lengthMeters: 45);

  testWidgets('the bundled sample analyses into rooms and imports', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    FloorPlan? applied;
    await tester.pumpWidget(
      harness(
        land: land,
        onApply: (FloorPlan p) {
          applied = p;
        },
      ),
    );

    await tester.tap(find.byKey(const ValueKey<String>('dxf-load-sample')));
    await tester.pumpAndSettle();

    expect(find.text('ROOMS'), findsOneWidget);
    expect(find.text('villa-rosa.dxf'), findsOneWidget);
    expect(find.textContaining('Import'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey<String>('dxf-apply')));
    await tester.pumpAndSettle();

    expect(applied, isNotNull);
    expect(applied!.isNotEmpty, isTrue);
  });

  testWidgets('garbage text reports an error and keeps import disabled', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await tester.pumpWidget(harness(land: land, onApply: (_) {}));

    await tester.enterText(
      find.byKey(const ValueKey<String>('dxf-paste')),
      'this is not a drawing',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Analyse'));
    await tester.pumpAndSettle();

    expect(find.text('Nothing imported yet'), findsOneWidget);
    final FilledButton button = tester.widget<FilledButton>(
      find.byKey(const ValueKey<String>('dxf-apply')),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('pasted DXF text is analysed and can be imported', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    FloorPlan? applied;
    await tester.pumpWidget(
      harness(
        land: land,
        onApply: (FloorPlan p) {
          applied = p;
        },
      ),
    );

    const String dxf =
        '0\r\nSECTION\r\n2\r\nENTITIES\r\n'
        '0\r\nLWPOLYLINE\r\n8\r\nROOMS\r\n70\r\n1\r\n'
        '10\r\n2\r\n20\r\n2\r\n10\r\n10\r\n20\r\n2\r\n'
        '10\r\n10\r\n20\r\n8\r\n10\r\n2\r\n20\r\n8\r\n'
        '0\r\nENDSEC\r\n0\r\nEOF\r\n';

    await tester.enterText(
      find.byKey(const ValueKey<String>('dxf-paste')),
      dxf,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Analyse'));
    await tester.pumpAndSettle();

    expect(find.text('the pasted drawing'), findsOneWidget);
    expect(find.text('ROOMS'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('dxf-apply')));
    await tester.pumpAndSettle();

    expect(applied, isNotNull);
    expect(applied!.rooms.single.width, closeTo(8, 0.01));
  });
}
