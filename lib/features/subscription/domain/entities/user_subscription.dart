import 'package:material_ui/material_ui.dart' show immutable;

import 'subscription_plan.dart';

/// Where a subscription stands, mirroring `subscriptions.status`.
enum SubscriptionStatus {
  active,
  trialing,
  pastDue,
  canceled;

  static SubscriptionStatus fromDb(Object? value) => switch (value) {
        'trialing' => SubscriptionStatus.trialing,
        'past_due' => SubscriptionStatus.pastDue,
        'canceled' => SubscriptionStatus.canceled,
        _ => SubscriptionStatus.active,
      };

  String get label => switch (this) {
        SubscriptionStatus.active => 'Active',
        SubscriptionStatus.trialing => 'Trial',
        SubscriptionStatus.pastDue => 'Payment due',
        SubscriptionStatus.canceled => 'Canceled',
      };

  /// A past-due or canceled subscription no longer unlocks paid features.
  bool get isCurrent => this == SubscriptionStatus.active ||
      this == SubscriptionStatus.trialing;
}

/// The signed-in user's billing state.
///
/// A user without a `subscriptions` row is on the free tier, which is why
/// [UserSubscription.free] exists: the UI never has to reason about null.
@immutable
class UserSubscription {
  const UserSubscription({
    required this.planId,
    required this.status,
    required this.cycle,
    required this.priceCents,
    this.currentPeriodEnd,
    this.cancelAtPeriodEnd = false,
    this.managesInStripe = false,
  });

  /// Free tier: no row in the database, nothing to cancel.
  const UserSubscription.free()
      : planId = 'explorer',
        status = SubscriptionStatus.active,
        cycle = BillingCycle.monthly,
        priceCents = 0,
        currentPeriodEnd = null,
        cancelAtPeriodEnd = false,
        managesInStripe = false;

  /// Maps a `subscriptions` row (or the Edge Function payload) to the entity.
  factory UserSubscription.fromRow(Map<String, dynamic> row) {
    return UserSubscription(
      planId: (row['plan'] as String?) ?? 'explorer',
      status: SubscriptionStatus.fromDb(row['status']),
      cycle: row['billing_cycle'] == 'yearly'
          ? BillingCycle.yearly
          : BillingCycle.monthly,
      priceCents: (row['price_cents'] as num?)?.toInt() ?? 0,
      currentPeriodEnd: DateTime.tryParse(
        (row['current_period_end'] as String?) ?? '',
      )?.toLocal(),
      cancelAtPeriodEnd: row['cancel_at_period_end'] == true,
      managesInStripe: (row['stripe_subscription_id'] as String?)?.isNotEmpty ??
          false,
    );
  }

  /// Database plan key: `explorer`, `architect` or `studio`.
  final String planId;
  final SubscriptionStatus status;
  final BillingCycle cycle;
  final int priceCents;
  final DateTime? currentPeriodEnd;
  final bool cancelAtPeriodEnd;

  /// True once Stripe owns the subscription, i.e. there is a portal to open.
  final bool managesInStripe;

  bool get isFree => planId == 'explorer' || priceCents == 0;

  bool get isPaid => !isFree && status.isCurrent;

  /// Plan id used by the presentation layer (`free`, `pro`, `studio`).
  String get appPlanId => switch (planId) {
        'explorer' => 'free',
        'architect' => 'pro',
        _ => planId,
      };

  UserSubscription copyWith({
    String? planId,
    SubscriptionStatus? status,
    BillingCycle? cycle,
    int? priceCents,
    DateTime? currentPeriodEnd,
    bool? cancelAtPeriodEnd,
    bool? managesInStripe,
  }) =>
      UserSubscription(
        planId: planId ?? this.planId,
        status: status ?? this.status,
        cycle: cycle ?? this.cycle,
        priceCents: priceCents ?? this.priceCents,
        currentPeriodEnd: currentPeriodEnd ?? this.currentPeriodEnd,
        cancelAtPeriodEnd: cancelAtPeriodEnd ?? this.cancelAtPeriodEnd,
        managesInStripe: managesInStripe ?? this.managesInStripe,
      );
}
