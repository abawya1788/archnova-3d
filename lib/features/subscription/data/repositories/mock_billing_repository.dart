import '../../../../core/config/app_config.dart';
import '../../domain/entities/subscription_plan.dart';
import '../../domain/entities/user_subscription.dart';
import '../../domain/repositories/billing_repository.dart';

/// In-memory billing used by builds without Supabase credentials.
///
/// "Checkout" upgrades the account immediately so the pricing screen and the
/// dashboard banner can be exercised end to end without a card.
class MockBillingRepository implements BillingRepository {
  MockBillingRepository();

  UserSubscription _current = const UserSubscription.free();

  @override
  Future<UserSubscription> fetchSubscription() async {
    await Future<void>.delayed(AppConfig.mockLatency);
    return _current;
  }

  @override
  Future<Uri?> startCheckout({
    required SubscriptionPlan plan,
    required BillingCycle cycle,
  }) async {
    await Future<void>.delayed(AppConfig.mockLatency);

    if (plan.isFree) {
      _current = const UserSubscription.free();
      return null;
    }

    _current = UserSubscription(
      planId: plan.databaseId,
      status: SubscriptionStatus.active,
      cycle: cycle,
      priceCents: (plan.priceFor(cycle) * 100).round(),
      currentPeriodEnd: DateTime.now().add(
        cycle == BillingCycle.monthly
            ? const Duration(days: 30)
            : const Duration(days: 365),
      ),
      managesInStripe: true,
    );
    return null;
  }

  @override
  Future<Uri?> openBillingPortal() async {
    await Future<void>.delayed(AppConfig.mockLatency);
    // Nothing to manage offline; the UI says so instead of opening a dead page.
    return null;
  }
}
