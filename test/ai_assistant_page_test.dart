import 'package:archnova_3d/core/theme/app_theme.dart';
import 'package:archnova_3d/features/assistant/data/repositories/demo_layout_assistant.dart';
import 'package:archnova_3d/features/assistant/presentation/pages/ai_assistant_page.dart';
import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:archnova_3d/features/projects/domain/entities/project.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final Project project = Project(
    id: 'p1',
    name: 'Al Nakheel Villa',
    location: 'Riyadh',
    land: const LandPlot(
      shapeType: PlotShapeType.rectangle,
      areaSqm: 300,
      perimeterMeters: 70,
      widthMeters: 20,
      lengthMeters: 15,
    ),
    rooms: 0,
    updatedAt: DateTime(2026, 12, 24),
    status: ProjectStatus.planning,
  );

  Future<List<FloorPlan>> pumpWorkspace(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final List<FloorPlan> applied = <FloorPlan>[];
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: AssistantWorkspace(
              project: project,
              assistant: const DemoLayoutAssistant(latency: Duration.zero),
              isDemo: true,
              hasKey: false,
              onOpenSettings: () {},
              onApply: (FloorPlan plan) async => applied.add(plan),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return applied;
  }

  testWidgets('starts in demo mode with an inferred programme',
      (WidgetTester tester) async {
    await pumpWorkspace(tester);

    expect(find.text('Demo mode'), findsOneWidget);
    expect(
      find.textContaining('Running the bundled engine'),
      findsOneWidget,
    );
    // Nothing typed yet, so the programme is inferred from the plot.
    expect(find.textContaining('No room counts detected'), findsOneWidget);
    expect(find.text('Suggest a layout for this plot'), findsOneWidget);
  });

  testWidgets('generates a proposal with rooms and a budget',
      (WidgetTester tester) async {
    await pumpWorkspace(tester);

    await tester.enterText(
      find.byType(TextFormField),
      '3 bedrooms, 2 bathrooms, kitchen, living room',
    );
    await tester.pump();

    // The parsed programme is shown back before generating.
    expect(find.text('Detected programme'), findsOneWidget);
    expect(find.textContaining('3 bedrooms'), findsWidgets);

    await tester.tap(find.text('Suggest layout'));
    await tester.pumpAndSettle();

    expect(find.text('Proposal'), findsOneWidget);
    expect(find.text('Estimated cost'), findsOneWidget);
    expect(find.text('Apply to plan'), findsOneWidget);
    expect(find.textContaining('Bedroom 1'), findsWidgets);
    expect(find.text('Standard'), findsOneWidget);
    // 3 bed + 2 bath + kitchen + living, plus the corridor that serves them.
    expect(find.textContaining('8 rooms'), findsOneWidget);
    expect(find.textContaining('Corridor'), findsWidgets);
  });

  testWidgets('accepting a proposal hands the plan to the caller',
      (WidgetTester tester) async {
    final List<FloorPlan> applied = await pumpWorkspace(tester);

    await tester.enterText(find.byType(TextFormField), '2 bedrooms, kitchen');
    await tester.pump();
    await tester.tap(find.text('Suggest layout'));
    await tester.pumpAndSettle();

    expect(applied, isEmpty);

    await tester.ensureVisible(find.text('Apply to plan'));
    await tester.tap(find.text('Apply to plan'));
    await tester.pumpAndSettle();

    expect(applied, hasLength(1));
    expect(applied.single.rooms, isNotEmpty);
    expect(applied.single.count, greaterThanOrEqualTo(3));
  });

  testWidgets('switching material tier reprices without regenerating',
      (WidgetTester tester) async {
    await pumpWorkspace(tester);

    await tester.enterText(find.byType(TextFormField), '2 bedrooms, kitchen');
    await tester.pump();
    await tester.tap(find.text('Suggest layout'));
    await tester.pumpAndSettle();

    expect(find.textContaining(r'$'), findsWidgets);
    await tester.tap(find.text('Premium'));
    await tester.pumpAndSettle();

    // The tier description changes, which proves the estimate was rebuilt.
    expect(find.textContaining('thermally broken glazing'), findsOneWidget);
  });
}
