import Stripe from 'https://esm.sh/stripe@16.12.0?target=deno';

/// Plan keys match `public.subscriptions.plan`.
export type PlanKey = 'architect' | 'studio';
export type CycleKey = 'monthly' | 'yearly';

export function stripeClient(): Stripe {
  const key = Deno.env.get('STRIPE_SECRET_KEY');
  if (!key) {
    throw new Error('STRIPE_SECRET_KEY is not set on this project');
  }
  return new Stripe(key, {
    apiVersion: '2024-06-20',
    httpClient: Stripe.createFetchHttpClient(),
  });
}

/// Price ids are configured per environment, e.g.
/// `STRIPE_PRICE_ARCHITECT_MONTHLY=price_1P...`.
export function priceIdFor(plan: PlanKey, cycle: CycleKey): string | null {
  const envKey = `STRIPE_PRICE_${plan.toUpperCase()}_${cycle.toUpperCase()}`;
  return Deno.env.get(envKey) ?? null;
}

/// Reverse lookup used by the webhook, which only knows the price id.
export function planForPriceId(priceId: string): PlanKey | null {
  for (const plan of ['architect', 'studio'] as PlanKey[]) {
    for (const cycle of ['monthly', 'yearly'] as CycleKey[]) {
      if (priceIdFor(plan, cycle) === priceId) return plan;
    }
  }
  return null;
}

export function cycleForPriceId(priceId: string): CycleKey {
  for (const plan of ['architect', 'studio'] as PlanKey[]) {
    if (priceIdFor(plan, 'yearly') === priceId) return 'yearly';
  }
  return 'monthly';
}

/// Stripe has more states than the table allows; fold them onto the four the
/// app understands so a webhook can never violate the check constraint.
export function normalizeStatus(status: string): string {
  switch (status) {
    case 'active':
    case 'trialing':
    case 'past_due':
    case 'canceled':
      return status;
    case 'unpaid':
    case 'incomplete':
      return 'past_due';
    default:
      return 'canceled';
  }
}
