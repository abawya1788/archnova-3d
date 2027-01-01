// POST /functions/v1/stripe-portal
//
// Opens the Stripe customer portal: change card, download invoices, cancel.
// Answer: { url }.
//
// Downgrades happen here rather than in the app so Stripe owns the lifecycle and
// the webhook stays the single writer of `subscriptions`.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';
import { fail, handleOptions, json } from '../_shared/http.ts';
import { stripeClient } from '../_shared/stripe.ts';

Deno.serve(async (req: Request) => {
  const preflight = handleOptions(req);
  if (preflight) return preflight;

  if (req.method !== 'POST') return fail('Use POST.', 'bad_method', 405);

  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ??
    Deno.env.get('SUPABASE_PUBLISHABLE_KEY')!;
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;

  const caller = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: req.headers.get('Authorization') ?? '' } },
  });

  const { data: userData, error: userError } = await caller.auth.getUser();
  if (userError || !userData.user) {
    return fail('Sign in again to manage your billing.', 'not_authenticated', 401);
  }

  let body: { returnUrl?: string } = {};
  try {
    body = await req.json();
  } catch {
    // A portal can be opened without a body; the default return URL is used.
  }

  const admin = createClient(supabaseUrl, serviceKey);

  try {
    const { data: row } = await admin
      .from('subscriptions')
      .select('stripe_customer_id')
      .eq('user_id', userData.user.id)
      .maybeSingle();

    const customerId = row?.stripe_customer_id ?? null;
    if (!customerId) {
      return fail(
        'You do not have a Stripe subscription yet.',
        'no_customer',
        409,
      );
    }

    const stripe = stripeClient();
    const returnUrl = body.returnUrl?.startsWith('http')
      ? body.returnUrl
      : Deno.env.get('APP_URL') ?? 'https://app.archnova3d.com';

    const session = await stripe.billingPortal.sessions.create({
      customer: customerId,
      return_url: `${returnUrl}/subscription`,
    });

    return json({ url: session.url });
  } catch (error) {
    const message = error instanceof Error ? error.message : 'Stripe error';
    console.error('[stripe-portal]', message);
    return fail(message, 'stripe_error', 502);
  }
});
