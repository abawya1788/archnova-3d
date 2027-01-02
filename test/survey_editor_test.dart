import 'package:archnova_3d/features/projects/domain/survey_outline.dart';
import 'package:archnova_3d/features/projects/presentation/pages/new_project_page.dart';
import 'package:archnova_3d/features/projects/presentation/widgets/survey_editor.dart';
import 'package:archnova_3d/shared/widgets/gradient_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Sprint 12: the survey editor — bearings, deviations, coordinates, closure.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  void useLargeSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<SurveyResult?> pumpSurvey(WidgetTester tester) async {
    SurveyResult? latest;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 760,
              child: SurveyEditor(
                onChanged: (SurveyResult result) => latest = result,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return latest;
  }

  /// Length fields come in pairs (length then deviation), so side n starts at
  /// index `(n - 1) * 2`.
  Finder lengthField(int side) => find.byType(TextField).at((side - 1) * 2);

  testWidgets('the default rectangle is measured and reported as closed', (
    WidgetTester tester,
  ) async {
    useLargeSurface(tester);
    final SurveyResult? result = await pumpSurvey(tester);

    expect(result, isNotNull);
    expect(result!.isValid, isTrue);
    expect(result.areaSqm, closeTo(600, 0.01));
    expect(result.perimeterMeters, closeTo(100, 0.01));
    expect(find.text('600 m²'), findsOneWidget);
    expect(find.text('0.00 m'), findsOneWidget);
    expect(find.text('Closed'), findsOneWidget);
  });

  testWidgets('a south side that does not match north is refused and named', (
    WidgetTester tester,
  ) async {
    useLargeSurface(tester);
    await pumpSurvey(tester);

    await tester.enterText(lengthField(3), '10');
    await tester.pumpAndSettle();

    expect(find.textContaining('The north sides add up to 20.00 m'),
        findsOneWidget);
    expect(find.textContaining('the south sides add up to 10.00 m'),
        findsOneWidget);
    expect(find.textContaining('10.00 m is missing'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('the L-shaped example loads six sides and 244 m²', (
    WidgetTester tester,
  ) async {
    useLargeSurface(tester);
    await pumpSurvey(tester);

    await tester.tap(find.byKey(surveyExampleKey));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNWidgets(12));
    expect(find.text('244 m²'), findsOneWidget);
    expect(find.text('70.00 m'), findsOneWidget);
    // The inner corner of the L reads 270°, the other five read 90°.
    expect(find.textContaining('270.0°'), findsOneWidget);
    expect(find.textContaining('Angles add up to 720.0°'), findsOneWidget);
  });

  testWidgets('a deviation angle is accepted and keeps the traverse honest', (
    WidgetTester tester,
  ) async {
    useLargeSurface(tester);
    await pumpSurvey(tester);

    // Lean the north side 30° toward the east: the rectangle stops closing.
    await tester.enterText(find.byType(TextField).at(1), '30');
    await tester.pumpAndSettle();

    expect(find.text('Open'), findsOneWidget);
    expect(find.textContaining('The boundary is not closed'), findsOneWidget);
  });

  testWidgets('the coordinate tab needs the closing row', (
    WidgetTester tester,
  ) async {
    useLargeSurface(tester);
    await pumpSurvey(tester);

    await tester.tap(find.text('Coordinates'));
    await tester.pumpAndSettle();

    // The seeded traverse already repeats the first corner: 5 rows, closed.
    expect(find.text('Closed'), findsOneWidget);

    // Move the closing row 5 m north of the first peg.
    await tester.enterText(find.byType(TextField).last, '5');
    await tester.pumpAndSettle();
    expect(find.text('Open'), findsOneWidget);
    expect(find.textContaining('is not closed'), findsOneWidget);

    await tester.tap(find.byKey(surveyCloseLoopKey));
    await tester.pumpAndSettle();

    expect(find.text('Closed'), findsOneWidget);
    expect(find.text('600 m²'), findsOneWidget);
  });

  testWidgets('the new project form saves only once the survey closes', (
    WidgetTester tester,
  ) async {
    useLargeSurface(tester);
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: NewProjectPage())),
    );
    await tester.pumpAndSettle();

    GradientButton createButton() => tester.widget<GradientButton>(
      find.widgetWithText(GradientButton, 'Save land & create project'),
    );

    await tester.tap(find.text('Precise survey'));
    await tester.pumpAndSettle();

    expect(find.byType(SurveyEditor), findsOneWidget);
    // The seeded 20 × 30 m traverse is valid straight away.
    expect(createButton().onPressed, isNotNull);
    expect(find.textContaining('Closed with a 0.00 m gap'), findsOneWidget);

    // Break north against south and creation locks with the reason shown.
    // Name and location come first, then the table's pairs, so side 3's
    // length is field 6 (0 and 1 are project details).
    await tester.enterText(find.byType(TextField).at(6), '12');
    await tester.pumpAndSettle();

    expect(createButton().onPressed, isNull);
    // The readout and the form hint both repeat the reason.
    expect(
      find.textContaining('The north sides add up to 20.00 m'),
      findsNWidgets(2),
    );
  });
}
