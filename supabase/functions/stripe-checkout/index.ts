// POST /functions/v1/stripe-checkout
//
// Body: { plan: 'architect' | 'studio', cycle: 'monthly' | 'yearly', returnUrl }
// Answer: { url } — a Stripe Checkout session the client opens.
//
// The function runs with the caller's JWT, so it can only ever bill the person
// who asked. The Stripe secret key stays in the function environment.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';
import { fail, handleOptions, json } from '../_shared/http.ts';
import { priceIdFor, stripeClient, type CycleKey, type PlanKey } from '../_shared/stripe.ts';

Deno.serve(async (req: Request) => {
  const preflight = handleOptions(req);
  if (preflight) return preflight;

  if (req.method !== 'POST') return fail('Use POST.', 'bad_method', 405);

  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ??
    Deno.env.get('SUPABASE_PUBLISHABLE_KEY')!;
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;

  const authHeader = req.headers.get('Authorization') ?? '';
  const caller = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
  });

  const { data: userData, error: userError } = await caller.auth.getUser();
  if (userError || !userData.user) {
    return fail('Sign in again to change your plan.', 'not_authenticated', 401);
  }
  const user = userData.user;

  let body: { plan?: string; cycle?: string; returnUrl?: string };
  try {
    body = await req.json();
  } catch {
    return fail('Expected a JSON body.', 'bad_body');
  }

  const plan = body.plan as PlanKey | undefined;
  const cycle = (body.cycle ?? 'monthly') as CycleKey;
  if (plan !== 'architect' && plan !== 'studio') {
    return fail('Unknown plan.', 'bad_plan');
  }
  if (cycle !== 'monthly' && cycle !== 'yearly') {
    return fail('Unknown billing cycle.', 'bad_cycle');
  }

  const priceId = priceIdFor(plan, cycle);
  if (!priceId) {
    return fail(
      `Missing Stripe price for ${plan}/${cycle}. Set STRIPE_PRICE_` +
        `${plan.toUpperCase()}_${cycle.toUpperCase()}.`,
      'not_configured',
      500,
    );
  }

  const admin = createClient(supabaseUrl, serviceKey);

  try {
    const stripe = stripeClient();

    // Reuse the Stripe customer so a user never ends up with two of them.
    const { data: existing } = await admin
      .from('subscriptions')
      .select('stripe_customer_id')
      .eq('user_id', user.id)
      .maybeSingle();

    let customerId: string | null = existing?.stripe_customer_id ?? null;

    if (!customerId) {
      const customer = await stripe.customers.create({
        email: user.email ?? undefined,
        metadata: { user_id: user.id },
      });
      customerId = customer.id;

      // Keep the free tier row so the webhook always has somewhere to write.
      await admin.from('subscriptions').upsert(
        {
          user_id: user.id,
          plan: 'explorer',
          status: 'active',
          billing_cycle: 'monthly',
          price_cents: 0,
          stripe_customer_id: customerId,
        },
        { onConflict: 'user_id' },
      );
    }

    const returnUrl = body.returnUrl?.startsWith('http')
      ? body.returnUrl
      : Deno.env.get('APP_URL') ?? 'https://app.archnova3d.com';

    const session = await stripe.checkout.sessions.create({
      mode: 'subscription',
      customer: customerId,
      line_items: [{ price: priceId, quantity: 1 }],
      allow_promotion_codes: true,
      client_reference_id: user.id,
      subscription_data: { metadata: { user_id: user.id, plan } },
      metadata: { user_id: user.id, plan },
      success_url: `${returnUrl}/subscription?checkout=success&plan=${plan}`,
      cancel_url: `${returnUrl}/subscription?checkout=cancelled`,
    });

    if (!session.url) {
      return fail('Stripe did not return a checkout URL.', 'stripe_error', 502);
    }
    return json({ url: session.url });
  } catch (error) {
    const message = error instanceof Error ? error.message : 'Stripe error';
    console.error('[stripe-checkout]', message);
    return fail(message, 'stripe_error', 502);
  }
});
