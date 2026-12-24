import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/demo_subscription_plans.dart';
import '../../domain/entities/subscription_plan.dart';

/// Plans are static in Sprint 1; Sprint 2 reads them from Supabase/Stripe.
final subscriptionPlansProvider = Provider<List<SubscriptionPlan>>(
  (ref) => demoSubscriptionPlans,
);

/// The plan the mock user is currently subscribed to.
final currentPlanProvider = Provider<SubscriptionPlan>((ref) {
  return ref.watch(subscriptionPlansProvider).firstWhere(
        (plan) => plan.isCurrent,
        orElse: () => demoSubscriptionPlans.first,
      );
});

class BillingCycleController extends Notifier<BillingCycle> {
  @override
  BillingCycle build() => BillingCycle.monthly;

  void setCycle(BillingCycle cycle) => state = cycle;

  void toggle() {
    state = state == BillingCycle.monthly
        ? BillingCycle.yearly
        : BillingCycle.monthly;
  }
}

final billingCycleProvider =
    NotifierProvider<BillingCycleController, BillingCycle>(
  BillingCycleController.new,
);
