import '../entities/subscription_plan.dart';
import '../entities/user_subscription.dart';

/// Billing contract the pricing screen depends on.
///
/// `SupabaseBillingRepository` talks to the Stripe Edge Functions;
/// `MockBillingRepository` keeps offline builds and widget tests working.
///
/// The client never sees a Stripe secret: it only asks the backend for a
/// Checkout URL and then opens it.
abstract interface class BillingRepository {
  /// Current plan for the signed-in user, or [UserSubscription.free].
  Future<UserSubscription> fetchSubscription();

  /// Starts a Checkout session for [plan].
  ///
  /// Returns the URL to open, or `null` when the backend upgraded the account
  /// without a redirect (mock builds).
  Future<Uri?> startCheckout({
    required SubscriptionPlan plan,
    required BillingCycle cycle,
  });

  /// Opens the Stripe customer portal (invoices, card, cancel).
  ///
  /// Returns `null` when there is no Stripe subscription to manage.
  Future<Uri?> openBillingPortal();
}
