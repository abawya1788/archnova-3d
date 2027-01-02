import 'package:archnova_3d/features/subscription/domain/entities/subscription_plan.dart';
import 'package:archnova_3d/features/subscription/domain/entities/user_subscription.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a subscriptions row maps to the entity', () {
    final UserSubscription subscription = UserSubscription.fromRow(
      <String, dynamic>{
        'plan': 'architect',
        'status': 'trialing',
        'billing_cycle': 'yearly',
        'price_cents': 18000,
        'current_period_end': '2027-12-25T10:00:00+00:00',
        'cancel_at_period_end': true,
        'stripe_subscription_id': 'sub_123',
      },
    );

    expect(subscription.planId, 'architect');
    expect(subscription.appPlanId, 'pro');
    expect(subscription.status, SubscriptionStatus.trialing);
    expect(subscription.status.isCurrent, isTrue);
    expect(subscription.cycle, BillingCycle.yearly);
    expect(subscription.isPaid, isTrue);
    expect(subscription.cancelAtPeriodEnd, isTrue);
    expect(subscription.managesInStripe, isTrue);
    expect(subscription.currentPeriodEnd, isNotNull);
    expect(subscription.currentPeriodEnd!.isUtc, isFalse);
  });

  test('a canceled subscription is no longer paid', () {
    final UserSubscription subscription = UserSubscription.fromRow(
      <String, dynamic>{
        'plan': 'studio',
        'status': 'canceled',
        'billing_cycle': 'monthly',
        'price_cents': 4900,
      },
    );

    expect(subscription.status, SubscriptionStatus.canceled);
    expect(subscription.isPaid, isFalse);
    expect(subscription.managesInStripe, isFalse);
  });

  test('the free tier is the default and has nothing to manage', () {
    const UserSubscription subscription = UserSubscription.free();

    expect(subscription.isFree, isTrue);
    expect(subscription.isPaid, isFalse);
    expect(subscription.appPlanId, 'free');
    expect(subscription.priceCents, 0);
    expect(subscription.managesInStripe, isFalse);
  });

  test('unknown values fall back instead of throwing', () {
    final UserSubscription subscription = UserSubscription.fromRow(
      <String, dynamic>{'plan': 'enterprise'},
    );

    expect(subscription.planId, 'enterprise');
    expect(subscription.appPlanId, 'enterprise');
    expect(subscription.status, SubscriptionStatus.active);
    expect(subscription.cycle, BillingCycle.monthly);
    expect(subscription.priceCents, 0);
  });
}
