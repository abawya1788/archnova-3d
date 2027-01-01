// POST /functions/v1/stripe-webhook  (called by Stripe, not by the app)
//
// Verifies the Stripe signature, records the event for idempotency, then writes
// the subscription row. This is the only writer of paid plans: the client never
// claims to be subscribed, it just re-reads this table.
//
// Deploy with `--no-verify-jwt`: Stripe cannot send a Supabase JWT.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';
import { json } from '../_shared/http.ts';
import {
  cycleForPriceId,
  normalizeStatus,
  planForPriceId,
  stripeClient,
} from '../_shared/stripe.ts';

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') return json({ error: 'Use POST.' }, 405);

  const signature = req.headers.get('stripe-signature');
  const secret = Deno.env.get('STRIPE_WEBHOOK_SECRET');
  if (!signature || !secret) {
    return json({ error: 'Missing signature or webhook secret.' }, 400);
  }

  const rawBody = await req.text();
  const stripe = stripeClient();

  let event;
  try {
    event = await stripe.webhooks.constructEventAsync(rawBody, signature, secret);
  } catch (error) {
    const message = error instanceof Error ? error.message : 'bad signature';
    console.error('[stripe-webhook] signature', message);
    return json({ error: `Invalid signature: ${message}` }, 400);
  }

  const admin = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
  );

  // Idempotency: the unique event id makes a retried delivery a no-op.
  const { error: ledgerError } = await admin
    .from('billing_events')
    .insert({ stripe_event_id: event.id, event_type: event.type });

  if (ledgerError && ledgerError.code === '23505') {
    return json({ received: true, duplicate: true });
  }
  if (ledgerError) {
    console.error('[stripe-webhook] ledger', ledgerError.message);
    return json({ error: ledgerError.message }, 500);
  }

  try {
    switch (event.type) {
      case 'checkout.session.completed': {
        const session = event.data.object as {
          subscription?: string;
          customer?: string;
          client_reference_id?: string;
        };
        if (session.subscription) {
          const subscription = await stripe.subscriptions.retrieve(
            session.subscription,
          );
          await writeSubscription(admin, subscription, session.client_reference_id);
        }
        break;
      }
      case 'customer.subscription.created':
      case 'customer.subscription.updated':
      case 'customer.subscription.deleted': {
        await writeSubscription(admin, event.data.object as never, undefined);
        break;
      }
      default:
        // Other events are recorded but do not change the plan.
        break;
    }
  } catch (error) {
    const message = error instanceof Error ? error.message : 'handler error';
    console.error('[stripe-webhook]', event.type, message);
    return json({ error: message }, 500);
  }

  return json({ received: true });
});

/// Upserts the subscription row for the Stripe subscription.
///
/// `userIdHint` comes from `client_reference_id` on the first checkout, because
/// the row may not exist yet; afterwards the customer id identifies the user.
async function writeSubscription(
  admin: ReturnType<typeof createClient>,
  subscription: {
    id: string;
    customer: string;
    status: string;
    cancel_at_period_end?: boolean;
    current_period_end?: number;
    items?: { data: Array<{ price: { id: string } }> };
    metadata?: Record<string, string>;
  },
  userIdHint: string | undefined,
): Promise<void> {
  const priceId = subscription.items?.data?.[0]?.price?.id ?? '';
  const plan = planForPriceId(priceId) ?? 'explorer';
  const cycle = cycleForPriceId(priceId);
  const status = normalizeStatus(subscription.status);

  const customerId = String(subscription.customer);
  let userId = subscription.metadata?.user_id ?? userIdHint ?? null;

  if (!userId) {
    const { data } = await admin
      .from('subscriptions')
      .select('user_id')
      .eq('stripe_customer_id', customerId)
      .maybeSingle();
    userId = data?.user_id ?? null;
  }

  if (!userId) {
    throw new Error(`No ArchNova user for Stripe customer ${customerId}`);
  }

  const periodEnd = subscription.current_period_end
    ? new Date(subscription.current_period_end * 1000).toISOString()
    : null;

  const { error } = await admin.from('subscriptions').upsert(
    {
      user_id: userId,
      plan,
      status,
      billing_cycle: cycle,
      price_cents: await priceCents(priceId),
      stripe_customer_id: customerId,
      stripe_subscription_id: subscription.id,
      cancel_at_period_end: subscription.cancel_at_period_end ?? false,
      current_period_end: periodEnd,
      current_period_start: new Date().toISOString(),
    },
    { onConflict: 'user_id' },
  );

  if (error) throw new Error(error.message);
}

/// Reads the unit amount from Stripe instead of trusting a hardcoded price list.
async function priceCents(priceId: string): Promise<number> {
  if (!priceId) return 0;
  try {
    const price = await stripeClient().prices.retrieve(priceId);
    return price.unit_amount ?? 0;
  } catch {
    return 0;
  }
}
