import 'package:material_ui/material_ui.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../domain/entities/subscription_plan.dart';
import '../../domain/entities/user_subscription.dart';
import '../../domain/failures/billing_failure.dart';
import '../../domain/repositories/billing_repository.dart';

/// Production billing: reads the `subscriptions` row and starts Checkout through
/// the `stripe-checkout` / `stripe-portal` Edge Functions.
///
/// The Stripe secret key lives only in the function environment; this class can
/// do no more than ask the backend for a URL.
class SupabaseBillingRepository implements BillingRepository {
  SupabaseBillingRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<UserSubscription> fetchSubscription() async {
    final String? userId = _client.auth.currentUser?.id;
    if (userId == null) return const UserSubscription.free();

    try {
      final Map<String, dynamic>? row = await _client
          .from('subscriptions')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
      if (row == null) return const UserSubscription.free();
      return UserSubscription.fromRow(row);
    } on PostgrestException catch (error) {
      // A missing table means the migration has not run yet: free tier is the
      // honest answer, and the pricing screen still renders.
      debugPrint('[ArchNova] subscription lookup failed (${error.code}).');
      return const UserSubscription.free();
    }
  }

  @override
  Future<Uri?> startCheckout({
    required SubscriptionPlan plan,
    required BillingCycle cycle,
  }) async {
    if (_client.auth.currentUser == null) {
      throw const BillingFailure(
        'Sign in again to change your plan.',
        code: 'not_authenticated',
      );
    }

    final Map<String, dynamic> payload = <String, dynamic>{
      'plan': plan.databaseId,
      'cycle': cycle.name,
      'returnUrl': AppConfig.oauthRedirectUrl,
    };

    final Uri? url = await _invoke(
      AppConfig.stripeCheckoutFunction,
      payload,
      missingFunctionMessage:
          'Billing is not configured yet: deploy the stripe-checkout function.',
    );
    return url;
  }

  @override
  Future<Uri?> openBillingPortal() async {
    if (_client.auth.currentUser == null) {
      throw const BillingFailure(
        'Sign in again to manage your billing.',
        code: 'not_authenticated',
      );
    }
    return _invoke(
      AppConfig.stripePortalFunction,
      <String, dynamic>{'returnUrl': AppConfig.oauthRedirectUrl},
      missingFunctionMessage:
          'Billing is not configured yet: deploy the stripe-portal function.',
    );
  }

  /// Calls [function] and extracts the `url` it answers with.
  Future<Uri?> _invoke(
    String function,
    Map<String, dynamic> body, {
    required String missingFunctionMessage,
  }) async {
    try {
      final FunctionResponse response = await _client.functions.invoke(
        function,
        body: body,
      );

      final Object? data = response.data;
      if (data is Map && data['url'] is String) {
        return Uri.parse(data['url'] as String);
      }
      if (data is Map && data['error'] is String) {
        throw BillingFailure(
          data['error'] as String,
          code: data['code'] as String?,
        );
      }
      return null;
    } on FunctionException catch (error) {
      final Object? details = error.details;
      if (details is Map && details['error'] is String) {
        throw BillingFailure(
          details['error'] as String,
          code: details['code'] as String?,
        );
      }
      // 404 means the function was never deployed on this project.
      if (error.status == 404) {
        throw BillingFailure(missingFunctionMessage, code: 'not_configured');
      }
      throw BillingFailure(
        'Stripe could not start the checkout (${error.status}).',
        code: 'stripe_error',
      );
    }
  }
}
