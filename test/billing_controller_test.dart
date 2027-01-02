import 'package:archnova_3d/core/platform/url_opener.dart';
import 'package:archnova_3d/features/subscription/data/repositories/mock_billing_repository.dart';
import 'package:archnova_3d/features/subscription/domain/entities/subscription_plan.dart';
import 'package:archnova_3d/features/subscription/domain/entities/user_subscription.dart';
import 'package:archnova_3d/features/subscription/domain/failures/billing_failure.dart';
import 'package:archnova_3d/features/subscription/domain/repositories/billing_repository.dart';
import 'package:archnova_3d/features/subscription/presentation/providers/billing_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const SubscriptionPlan architect = SubscriptionPlan(
  id: 'pro',
  name: 'Architect',
  tagline: 'Pro tier',
  monthlyPrice: 19,
  yearlyPrice: 180,
  features: <String>['25 land projects'],
  maxProjects: 25,
);

const SubscriptionPlan free = SubscriptionPlan(
  id: 'free',
  name: 'Explorer',
  tagline: 'Free tier',
  monthlyPrice: 0,
  yearlyPrice: 0,
  features: <String>['2 land projects'],
  maxProjects: 2,
);

/// Records the URLs the controller asks to open.
class RecordingOpener implements UrlOpener {
  RecordingOpener({this.succeeds = true});

  final bool succeeds;
  final List<Uri> opened = <Uri>[];

  @override
  Future<bool> open(Uri url) async {
    opened.add(url);
    return succeeds;
  }
}

/// Repository that answers with a Checkout URL, like the real Edge Function.
class CheckoutRepository implements BillingRepository {
  CheckoutRepository({this.failure, this.portalUrl});

  final BillingFailure? failure;
  final Uri? portalUrl;
  int checkoutCalls = 0;

  @override
  Future<UserSubscription> fetchSubscription() async =>
      const UserSubscription.free();

  @override
  Future<Uri?> startCheckout({
    required SubscriptionPlan plan,
    required BillingCycle cycle,
  }) async {
    checkoutCalls++;
    if (failure != null) throw failure!;
    return Uri.parse('https://checkout.stripe.com/c/pay/cs_test_123');
  }

  @override
  Future<Uri?> openBillingPortal() async => portalUrl;
}

ProviderContainer containerWith(
  BillingRepository repository,
  UrlOpener opener,
) {
  final ProviderContainer container = ProviderContainer(
    overrides: [
      billingRepositoryProvider.overrideWithValue(repository),
      urlOpenerProvider.overrideWithValue(opener),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('mock checkout upgrades the plan without leaving the app', () async {
    final ProviderContainer container = containerWith(
      MockBillingRepository(),
      RecordingOpener(),
    );

    expect(
      (await container.read(currentSubscriptionProvider.future)).isFree,
      isTrue,
    );

    await container
        .read(billingControllerProvider.notifier)
        .choose(architect, BillingCycle.yearly);

    final BillingState state = container.read(billingControllerProvider);
    final UserSubscription subscription = await container.read(
      currentSubscriptionProvider.future,
    );

    expect(state.phase, BillingPhase.updated);
    expect(subscription.planId, 'architect');
    expect(subscription.cycle, BillingCycle.yearly);
    expect(subscription.priceCents, 18000);
    expect(subscription.isPaid, isTrue);
    expect(subscription.appPlanId, 'pro');
    expect(state.message, contains('Architect'));
  });

  test('a real checkout URL is handed to the opener', () async {
    final RecordingOpener opener = RecordingOpener();
    final ProviderContainer container = containerWith(
      CheckoutRepository(),
      opener,
    );

    container.read(billingControllerProvider);
    await container
        .read(billingControllerProvider.notifier)
        .choose(architect, BillingCycle.monthly);

    final BillingState state = container.read(billingControllerProvider);
    expect(
      opener.opened.single.toString(),
      'https://checkout.stripe.com/c/pay/cs_test_123',
    );
    expect(state.phase, BillingPhase.redirecting);
    expect(state.message, contains('Stripe'));
  });

  test('a missing Edge Function surfaces as an actionable message', () async {
    final ProviderContainer container = containerWith(
      CheckoutRepository(
        failure: const BillingFailure(
          'Billing is not configured yet: deploy the stripe-checkout function.',
          code: 'not_configured',
        ),
      ),
      RecordingOpener(),
    );

    container.read(billingControllerProvider);
    await container
        .read(billingControllerProvider.notifier)
        .choose(architect, BillingCycle.monthly);

    final BillingState state = container.read(billingControllerProvider);
    expect(state.phase, BillingPhase.failed);
    expect(state.message, contains('stripe-checkout'));
    expect(state.isBusy, isFalse);
  });

  test('manage() refuses when Stripe does not own the subscription', () async {
    final ProviderContainer container = containerWith(
      MockBillingRepository(),
      RecordingOpener(),
    );

    container.read(billingControllerProvider);
    await container.read(billingControllerProvider.notifier).manage();

    expect(
      container.read(billingControllerProvider).message,
      contains('not billed through Stripe'),
    );
  });

  test('choosing the free plan never opens a checkout', () async {
    final RecordingOpener opener = RecordingOpener();
    final ProviderContainer container = containerWith(
      CheckoutRepository(
        portalUrl: Uri.parse('https://billing.stripe.com/p/session/test'),
      ),
      opener,
    );

    await container.read(currentSubscriptionProvider.future);

    await container
        .read(billingControllerProvider.notifier)
        .choose(free, BillingCycle.monthly);

    // Downgrades go through the portal, and this user has no Stripe customer.
    expect(
      container.read(billingControllerProvider).phase,
      BillingPhase.failed,
    );
    expect(
      container.read(billingControllerProvider).message,
      contains('not billed through Stripe'),
    );
    expect(opener.opened, isEmpty);
  });

  test('a failing opener is reported instead of pretending success', () async {
    final ProviderContainer container = containerWith(
      CheckoutRepository(),
      RecordingOpener(succeeds: false),
    );

    container.read(billingControllerProvider);
    await container
        .read(billingControllerProvider.notifier)
        .choose(architect, BillingCycle.monthly);

    final BillingState state = container.read(billingControllerProvider);
    expect(state.phase, BillingPhase.failed);
    expect(state.message, contains('Could not open'));
  });

  test('acknowledge clears the message so snackbars do not repeat', () async {
    final ProviderContainer container = containerWith(
      MockBillingRepository(),
      RecordingOpener(),
    );

    container.read(billingControllerProvider);
    await container
        .read(billingControllerProvider.notifier)
        .choose(architect, BillingCycle.monthly);
    expect(container.read(billingControllerProvider).message, isNotNull);

    container.read(billingControllerProvider.notifier).acknowledge();
    expect(container.read(billingControllerProvider).message, isNull);
    expect(container.read(billingControllerProvider).phase, BillingPhase.idle);
  });
}
