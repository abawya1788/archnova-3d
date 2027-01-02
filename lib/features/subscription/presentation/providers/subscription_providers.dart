import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/demo_subscription_plans.dart';
import '../../domain/entities/subscription_plan.dart';
import 'billing_controller.dart';

/// Plans are static in Sprint 1; Sprint 2 reads them from Supabase/Stripe.
final subscriptionPlansProvider = Provider<List<SubscriptionPlan>>(
  (ref) => demoSubscriptionPlans,
);

/// The plan the signed-in user is on.
///
/// Read from the billing layer (which falls back to the free tier when there is
/// no subscription row), so every screen agrees with Stripe.
final currentPlanProvider = Provider<SubscriptionPlan>((ref) {
  final List<SubscriptionPlan> plans = ref.watch(subscriptionPlansProvider);
  final String planId =
      ref.watch(currentSubscriptionProvider).value?.appPlanId ?? 'free';
  return plans.firstWhere(
    (SubscriptionPlan plan) => plan.id == planId,
    orElse: () => plans.first,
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
