import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show immutable;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/platform/url_opener.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/repositories/mock_billing_repository.dart';
import '../../data/repositories/supabase_billing_repository.dart';
import '../../domain/entities/subscription_plan.dart';
import '../../domain/entities/user_subscription.dart';
import '../../domain/failures/billing_failure.dart';
import '../../domain/repositories/billing_repository.dart';

/// Backend switch: Supabase + Stripe functions with credentials, mock otherwise.
final billingRepositoryProvider = Provider<BillingRepository>((ref) {
  if (AppConfig.useMockData) return MockBillingRepository();
  return SupabaseBillingRepository(Supabase.instance.client);
});

final urlOpenerProvider = Provider<UrlOpener>((ref) => const SystemUrlOpener());

/// The plan on file, read from `subscriptions` (free tier when there is no row).
///
/// Kept separate from [BillingController] so the dashboard banner, the pricing
/// cards and the checkout buttons all read one value, and a pending checkout
/// cannot overwrite it.
final currentSubscriptionProvider = FutureProvider<UserSubscription>((ref) {
  // Keyed by account: signing out or switching users must not show the previous
  // user's plan.
  ref.watch(currentUserProvider.select((user) => user?.id));
  return ref.watch(billingRepositoryProvider).fetchSubscription();
});

/// What the pricing screen is doing right now.
enum BillingPhase {
  /// Nothing in flight.
  idle,

  /// Asking the backend for a Checkout / portal URL.
  starting,

  /// The browser was sent to Stripe; the return trip refreshes the state.
  redirecting,

  /// Plan changed without leaving the app (mock builds).
  updated,

  /// Something was refused; [BillingState.message] explains it.
  failed,
}

@immutable
class BillingState {
  const BillingState({
    this.phase = BillingPhase.idle,
    this.message,
    this.pendingPlan,
  });

  final BillingPhase phase;

  /// User-facing error or confirmation text, shown once by the page.
  final String? message;

  /// Plan currently being purchased, used to spin the right button.
  final SubscriptionPlan? pendingPlan;

  bool get isBusy => phase == BillingPhase.starting;

  BillingState copyWith({
    BillingPhase? phase,
    String? message,
    SubscriptionPlan? pendingPlan,
    bool clearMessage = false,
    bool clearPendingPlan = false,
  }) =>
      BillingState(
        phase: phase ?? this.phase,
        message: clearMessage ? null : (message ?? this.message),
        pendingPlan:
            clearPendingPlan ? null : (pendingPlan ?? this.pendingPlan),
      );
}

/// Starts Stripe Checkout and the customer portal.
///
/// The controller never decides that a user is subscribed: it asks the backend
/// for a URL, and the new plan arrives through [currentSubscriptionProvider]
/// once Stripe's webhook has written it.
class BillingController extends Notifier<BillingState> {
  @override
  BillingState build() => const BillingState();

  BillingRepository get _repository => ref.read(billingRepositoryProvider);
  UrlOpener get _opener => ref.read(urlOpenerProvider);

  /// Re-reads the subscription, e.g. after returning from Stripe.
  void refresh() => ref.invalidate(currentSubscriptionProvider);

  /// Buys [plan] on [cycle]: asks the backend for a Checkout URL and opens it.
  Future<void> choose(SubscriptionPlan plan, BillingCycle cycle) async {
    if (state.isBusy) return;

    if (plan.isFree) {
      // Downgrades go through the Stripe portal so the paid subscription is
      // actually cancelled instead of being forgotten locally.
      await manage();
      return;
    }

    state = state.copyWith(
      phase: BillingPhase.starting,
      pendingPlan: plan,
      clearMessage: true,
    );

    try {
      final Uri? checkoutUrl =
          await _repository.startCheckout(plan: plan, cycle: cycle);

      if (checkoutUrl == null) {
        // The backend applied the change itself (mock builds).
        refresh();
        state = state.copyWith(
          phase: BillingPhase.updated,
          message: 'You are now on ${plan.name}.',
          clearPendingPlan: true,
        );
        return;
      }

      final bool opened = await _opener.open(checkoutUrl);
      state = state.copyWith(
        phase: opened ? BillingPhase.redirecting : BillingPhase.failed,
        message: opened
            ? 'Complete the payment in the Stripe tab, then come back.'
            : 'Could not open the Stripe checkout page.',
        clearPendingPlan: true,
      );
    } on BillingFailure catch (failure) {
      state = state.copyWith(
        phase: BillingPhase.failed,
        message: failure.message,
        clearPendingPlan: true,
      );
    } on Exception {
      state = state.copyWith(
        phase: BillingPhase.failed,
        message: 'Stripe checkout failed. Please try again.',
        clearPendingPlan: true,
      );
    }
  }

  /// Opens the Stripe customer portal to change the card, see invoices or
  /// cancel. Requires a Stripe-owned subscription.
  Future<void> manage() async {
    if (state.isBusy) return;

    final UserSubscription subscription =
        ref.read(currentSubscriptionProvider).value ??
            const UserSubscription.free();

    if (!subscription.managesInStripe) {
      state = state.copyWith(
        phase: BillingPhase.failed,
        message: 'This plan is not billed through Stripe yet.',
      );
      return;
    }

    state = state.copyWith(phase: BillingPhase.starting, clearMessage: true);
    try {
      final Uri? portalUrl = await _repository.openBillingPortal();
      if (portalUrl == null) {
        state = state.copyWith(
          phase: BillingPhase.failed,
          message: 'Billing is not configured yet.',
        );
        return;
      }
      final bool opened = await _opener.open(portalUrl);
      state = state.copyWith(
        phase: opened ? BillingPhase.redirecting : BillingPhase.failed,
        message: opened
            ? 'Manage your subscription in the Stripe tab.'
            : 'Could not open the Stripe billing page.',
      );
    } on BillingFailure catch (failure) {
      state = state.copyWith(
        phase: BillingPhase.failed,
        message: failure.message,
      );
    } on Exception {
      state = state.copyWith(
        phase: BillingPhase.failed,
        message: 'Could not open the billing portal.',
      );
    }
  }

  /// Called after a message was shown, so the snackbar does not repeat.
  void acknowledge() {
    if (state.phase != BillingPhase.idle || state.message != null) {
      state = const BillingState();
    }
  }
}

final billingControllerProvider =
    NotifierProvider<BillingController, BillingState>(BillingController.new);
