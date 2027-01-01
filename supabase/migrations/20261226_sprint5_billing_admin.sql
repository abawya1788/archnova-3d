-- Sprint 5: Stripe billing hooks and the real admin overview.
--
-- Nothing here charges money by itself: the client only *starts* a checkout
-- through an Edge Function, and the Edge Functions are the only place that ever
-- sees the Stripe secret key. This migration adds the columns those functions
-- need, a webhook ledger for idempotency, and a single aggregate RPC that powers
-- the admin dashboard.

-- 1. Stripe identifiers on the existing subscription row -----------------------
--    `subscriptions` stays the one row per user that the app reads; Stripe ids
--    are nullable because a free user never goes through checkout.
alter table public.subscriptions
  add column if not exists stripe_customer_id text,
  add column if not exists stripe_subscription_id text,
  add column if not exists cancel_at_period_end boolean not null default false;

create unique index if not exists subscriptions_stripe_customer_key
  on public.subscriptions (stripe_customer_id)
  where stripe_customer_id is not null;

create unique index if not exists subscriptions_stripe_subscription_key
  on public.subscriptions (stripe_subscription_id)
  where stripe_subscription_id is not null;

comment on column public.subscriptions.stripe_customer_id is
  'Stripe customer (cus_...) created on first checkout for this user.';
comment on column public.subscriptions.stripe_subscription_id is
  'Stripe subscription (sub_...) that currently owns the plan.';

-- 2. Webhook ledger ------------------------------------------------------------
--    Stripe retries deliveries, so every event id is stored once. A duplicate
--    delivery hits the unique constraint and the function answers 200 without
--    touching the subscription again.
create table if not exists public.billing_events (
  id uuid primary key default gen_random_uuid(),
  stripe_event_id text not null unique,
  event_type text not null,
  user_id uuid references public.users (id) on delete set null,
  received_at timestamptz not null default now()
);

comment on table public.billing_events is
  'Processed Stripe webhook events; the unique event id makes handlers idempotent.';

alter table public.billing_events enable row level security;

-- Only the service role (Edge Function) touches this table. No policy means no
-- access for anon/authenticated, and the revoke keeps the REST surface closed.
revoke all on public.billing_events from anon, authenticated;

create index if not exists billing_events_received_at_idx
  on public.billing_events (received_at desc);

-- 3. Admin overview ------------------------------------------------------------
--    The app must not be able to read other users' rows, so the aggregate runs
--    as the function owner (security definer) after checking that the caller is
--    an admin. One round trip, no client-side counting over RLS-filtered tables.
create or replace function public.admin_overview()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  caller_is_admin boolean;
  payload jsonb;
begin
  select exists (
    select 1 from public.users u
    where u.id = auth.uid() and u.role = 'admin'
  ) into caller_is_admin;

  if not coalesce(caller_is_admin, false) then
    raise exception 'Admin access required' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'totalUsers', (select count(*) from public.users),
    'totalProjects', (select count(*) from public.projects),
    'paidSubscribers', (
      select count(*) from public.subscriptions s
      where s.plan <> 'explorer' and s.status in ('active', 'trialing')
    ),
    -- Yearly plans are converted to their monthly equivalent so the number is
    -- comparable with the monthly price of every other plan.
    'monthlyRevenueCents', coalesce((
      select sum(
        case when s.billing_cycle = 'yearly'
             then round(s.price_cents / 12.0)
             else s.price_cents
        end
      )
      from public.subscriptions s
      where s.plan <> 'explorer' and s.status in ('active', 'trialing')
    ), 0),
    'usersLast7Days', (
      select count(*) from public.users u
      where u.created_at >= now() - interval '7 days'
    ),
    'projectsLast7Days', (
      select count(*) from public.projects p
      where p.created_at >= now() - interval '7 days'
    ),
    'planBreakdown', coalesce((
      select jsonb_object_agg(plan_name, plan_count)
      from (
        select s.plan as plan_name, count(*) as plan_count
        from public.subscriptions s
        group by s.plan
      ) grouped
    ), '{}'::jsonb),
    'weeklyActivity', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'label', to_char(day, 'Dy'),
          'date', to_char(day, 'YYYY-MM-DD'),
          'projects', (
            select count(*) from public.projects p
            where p.created_at >= day and p.created_at < day + interval '1 day'
          ),
          'signUps', (
            select count(*) from public.users u
            where u.created_at >= day and u.created_at < day + interval '1 day'
          )
        )
        order by day
      )
      from (
        select generate_series(
          date_trunc('day', now()) - interval '6 days',
          date_trunc('day', now()),
          interval '1 day'
        ) as day
      ) days
    ), '[]'::jsonb),
    'recentUsers', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'name', coalesce(nullif(u.full_name, ''), split_part(u.email, '@', 1)),
          'email', u.email,
          'plan', coalesce(s.plan, 'explorer'),
          'joinedAt', u.created_at
        )
        order by u.created_at desc
      )
      from (
        select * from public.users order by created_at desc limit 5
      ) u
      left join public.subscriptions s on s.user_id = u.id
    ), '[]'::jsonb)
  ) into payload;

  return payload;
end;
$$;

comment on function public.admin_overview() is
  'Admin-only aggregate for the admin dashboard; raises 42501 for everybody else.';

revoke all on function public.admin_overview() from public, anon;
grant execute on function public.admin_overview() to authenticated;

-- 4. No plan row for free users ------------------------------------------------
--    A user without a subscriptions row is on the free tier; the client fills
--    that in rather than duplicating the default in a view, because a view over
--    `users` would run with the owner's rights and leak other people's plans.

notify pgrst, 'reload schema';
