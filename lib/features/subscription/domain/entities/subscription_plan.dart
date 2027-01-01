import 'package:material_ui/material_ui.dart';

/// Billing cadence offered on the pricing screen.
enum BillingCycle { monthly, yearly }

extension BillingCycleLabel on BillingCycle {
  String get label => switch (this) {
        BillingCycle.monthly => 'Monthly',
        BillingCycle.yearly => 'Yearly',
      };
}

/// A purchasable ArchNova 3D plan.
///
/// Prices are placeholders until the billing provider is integrated.
@immutable
class SubscriptionPlan {
  const SubscriptionPlan({
    required this.id,
    required this.name,
    required this.tagline,
    required this.monthlyPrice,
    required this.yearlyPrice,
    required this.features,
    required this.maxProjects,
    this.isPopular = false,
    this.isCurrent = false,
  });

  final String id;
  final String name;
  final String tagline;
  final double monthlyPrice;
  final double yearlyPrice;
  final List<String> features;
  final int maxProjects;
  final bool isPopular;

  /// Marks the plan the mock user is currently on.
  final bool isCurrent;

  bool get isFree => monthlyPrice == 0;

  /// Key used by `public.subscriptions.plan` and by the Stripe price lookup in
  /// the checkout Edge Function. The marketing names stay in [name].
  String get databaseId => switch (id) {
        'free' => 'explorer',
        'pro' => 'architect',
        _ => id,
      };

  double priceFor(BillingCycle cycle) =>
      cycle == BillingCycle.monthly ? monthlyPrice : yearlyPrice;

  /// Yearly plans are billed once; this is the effective monthly cost.
  double effectiveMonthlyPriceFor(BillingCycle cycle) =>
      cycle == BillingCycle.monthly ? monthlyPrice : yearlyPrice / 12;

  int get yearlySavingPercent {
    if (monthlyPrice == 0) return 0;
    final double fullYear = monthlyPrice * 12;
    return (((fullYear - yearlyPrice) / fullYear) * 100).round();
  }
}
