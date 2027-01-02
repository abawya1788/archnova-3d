import 'package:archnova_3d/core/theme/app_theme.dart';
import 'package:archnova_3d/features/subscription/data/repositories/mock_billing_repository.dart';
import 'package:archnova_3d/features/subscription/presentation/pages/subscription_page.dart';
import 'package:archnova_3d/features/subscription/presentation/providers/billing_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pumpPricing(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          billingRepositoryProvider.overrideWithValue(MockBillingRepository()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const SubscriptionPage(),
        ),
      ),
    );
    // Mock subscription latency.
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();
  }

  testWidgets('a free user sees the free banner and every plan', (
    tester,
  ) async {
    await pumpPricing(tester);

    expect(find.text('Free plan'), findsOneWidget);
    expect(find.text('Explorer'), findsOneWidget);
    expect(find.text('Architect'), findsOneWidget);
    expect(find.text('Studio'), findsOneWidget);
    // The free user is on Explorer: that card is current, no portal yet.
    expect(find.text('Current plan'), findsOneWidget);
    expect(find.text('Manage billing'), findsNothing);
    expect(find.text('Choose Explorer'), findsNothing);
  });

  testWidgets('upgrading swaps the banner and marks the plan current', (
    tester,
  ) async {
    await pumpPricing(tester);

    await tester.tap(find.text('Upgrade to Architect'));
    await tester.pump();
    // Checkout latency, then the subscription refetch it triggers.
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(find.text('You are now on Architect.'), findsOneWidget);
    expect(find.text('Current plan'), findsOneWidget);
    expect(find.text('Manage billing'), findsOneWidget);
    expect(find.textContaining('Architect ·'), findsOneWidget);
    // Explorer now offers the way back down.
    expect(find.text('Choose Explorer'), findsOneWidget);
  });
}
