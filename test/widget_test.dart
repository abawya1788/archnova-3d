import 'package:archnova_3d/app.dart';
import 'package:archnova_3d/shared/widgets/app_logo.dart';
import 'package:archnova_3d/shared/widgets/gradient_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  /// Desktop-sized surface so the wide auth layout is exercised.
  void useDesktopSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// Phone-sized surface to guard against narrow overflow regressions.
  void usePhoneSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> launchAndReachLogin(WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: ArchNovaApp()));
    await tester.pump();

    // Splash minimum duration, then the mock session restore latency.
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
  }

  testWidgets('splash shows the brand and leads to the login screen', (
    tester,
  ) async {
    useDesktopSurface(tester);
    await tester.pumpWidget(const ProviderScope(child: ArchNovaApp()));
    await tester.pump();

    expect(find.byType(AppLogo), findsWidgets);

    await launchAndReachLogin(tester);

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('signing in opens the dashboard with mock projects', (
    tester,
  ) async {
    useDesktopSurface(tester);
    await launchAndReachLogin(tester);

    await tester.tap(find.byType(GradientButton));
    await tester.pump();
    // Sign-in latency, then the dashboard's project fetch latency.
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(find.text('My Projects'), findsWidgets);
    expect(find.text('Cascade Courtyard House'), findsOneWidget);
  });

  testWidgets('login screen renders without overflow on a phone', (
    tester,
  ) async {
    usePhoneSurface(tester);
    await launchAndReachLogin(tester);

    expect(find.text('Welcome back'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
