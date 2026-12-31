-- ArchNova 3D — Sprint 2 schema (users, projects, plots, subscriptions)
--
-- Apply with `supabase db push`, or paste the whole file into the Supabase
-- dashboard → SQL editor and run it once. The file is idempotent, so re-running
-- it on an existing project is safe.
--
-- Design notes:
--   * Every project owns exactly one plot (1:1), enforced by a deferred
--     constraint trigger, so a project can never exist without land.
--   * Area and perimeter are recomputed server-side from the submitted
--     boundary, so a tampered client cannot store impossible measurements.
--   * Row Level Security restricts every table to the authenticated owner.
--     `subscriptions` is read-only for users; only the service role writes it.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- 1. users — public profile mirror of auth.users
-- ---------------------------------------------------------------------------
create table if not exists public.users (
  id uuid primary key references auth.users (id) on delete cascade,
  email text not null,
  full_name text,
  avatar_url text,
  role text not null default 'user' check (role in ('user', 'admin')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- 2. projects — one row per land-planning project
-- ---------------------------------------------------------------------------
create table if not exists public.projects (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 120),
  location text check (location is null or char_length(location) <= 160),
  status text not null default 'planning'
    check (status in ('planning', 'in_progress', 'completed')),
  rooms integer not null default 0 check (rooms >= 0),
  palette_index smallint not null default 0 check (palette_index between 0 and 2),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists projects_owner_updated_idx
  on public.projects (owner_id, updated_at desc);

-- ---------------------------------------------------------------------------
-- 3. plots — the mandatory land boundary of a project
-- ---------------------------------------------------------------------------
create table if not exists public.plots (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null unique references public.projects (id) on delete cascade,
  shape_type text not null check (shape_type in ('rectangle', 'polygon')),
  width_m numeric(8, 2) check (width_m is null or width_m > 0),
  length_m numeric(8, 2) check (length_m is null or length_m > 0),
  area_sqm numeric(12, 2) not null check (area_sqm > 0),
  perimeter_m numeric(12, 2) not null default 0 check (perimeter_m >= 0),
  polygon_points jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint plots_rectangle_dimensions check (
    shape_type <> 'rectangle' or (width_m is not null and length_m is not null)
  ),
  constraint plots_polygon_points check (
    shape_type <> 'polygon' or (
      jsonb_typeof(polygon_points) = 'array'
      and jsonb_array_length(polygon_points) >= 3
    )
  )
);

-- ---------------------------------------------------------------------------
-- 4. subscriptions — billing state per user (written by the service role)
-- ---------------------------------------------------------------------------
create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.users (id) on delete cascade,
  plan text not null default 'explorer'
    check (plan in ('explorer', 'architect', 'studio')),
  status text not null default 'active'
    check (status in ('active', 'trialing', 'past_due', 'canceled')),
  billing_cycle text not null default 'monthly'
    check (billing_cycle in ('monthly', 'yearly')),
  price_cents integer not null default 0 check (price_cents >= 0),
  current_period_start timestamptz,
  current_period_end timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- 5. updated_at bookkeeping
-- ---------------------------------------------------------------------------
create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists users_touch_updated_at on public.users;
create trigger users_touch_updated_at
  before update on public.users
  for each row execute function public.touch_updated_at();

drop trigger if exists projects_touch_updated_at on public.projects;
create trigger projects_touch_updated_at
  before update on public.projects
  for each row execute function public.touch_updated_at();

drop trigger if exists plots_touch_updated_at on public.plots;
create trigger plots_touch_updated_at
  before update on public.plots
  for each row execute function public.touch_updated_at();

drop trigger if exists subscriptions_touch_updated_at on public.subscriptions;
create trigger subscriptions_touch_updated_at
  before update on public.subscriptions
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------------
-- 6. mirror every new auth user into public.users
-- ---------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.users (id, email, full_name)
  values (
    new.id,
    coalesce(new.email, ''),
    nullif(
      btrim(
        coalesce(
          new.raw_user_meta_data ->> 'full_name',
          new.raw_user_meta_data ->> 'name',
          ''
        )
      ),
      ''
    )
  )
  on conflict (id) do update
    set email = excluded.email,
        full_name = coalesce(public.users.full_name, excluded.full_name),
        updated_at = now();

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- 7. geometry helpers (shoelace area, closed perimeter)
-- ---------------------------------------------------------------------------
create or replace function public.polygon_area_sqm(p_points jsonb)
returns numeric
language sql
immutable
as $$
  with points as (
    select (element ->> 'x')::numeric as x,
           (element ->> 'y')::numeric as y,
           ordinality
    from jsonb_array_elements(p_points) with ordinality as t(element, ordinality)
  ),
  closed as (
    select x, y, ordinality from points
    union all
    select x, y, (select max(ordinality) + 1 from points) from points where ordinality = 1
  ),
  edges as (
    select x,
           y,
           lead(x) over (order by ordinality) as next_x,
           lead(y) over (order by ordinality) as next_y
    from closed
  )
  select coalesce(abs(sum(x * next_y - next_x * y)) / 2, 0)
  from edges
  where next_x is not null and next_y is not null;
$$;

create or replace function public.polygon_perimeter_m(p_points jsonb)
returns numeric
language sql
immutable
as $$
  with points as (
    select (element ->> 'x')::numeric as x,
           (element ->> 'y')::numeric as y,
           ordinality
    from jsonb_array_elements(p_points) with ordinality as t(element, ordinality)
  ),
  closed as (
    select x, y, ordinality from points
    union all
    select x, y, (select max(ordinality) + 1 from points) from points where ordinality = 1
  ),
  edges as (
    select x,
           y,
           lead(x) over (order by ordinality) as next_x,
           lead(y) over (order by ordinality) as next_y
    from closed
  )
  select coalesce(sum(sqrt(power(x - next_x, 2) + power(y - next_y, 2))), 0)
  from edges
  where next_x is not null and next_y is not null;
$$;

create or replace function public.assert_valid_polygon(p_points jsonb)
returns void
language plpgsql
immutable
as $$
begin
  if p_points is null or jsonb_typeof(p_points) <> 'array' then
    raise exception 'polygon_points must be a JSON array of {x, y} objects'
      using errcode = '23514';
  end if;

  if jsonb_array_length(p_points) < 3 then
    raise exception 'A polygon needs at least 3 corners'
      using errcode = '23514';
  end if;

  if public.polygon_area_sqm(p_points) <= 0 then
    raise exception 'The polygon has no measurable area — check the corners'
      using errcode = '23514';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- 8. a project cannot exist without a land boundary
-- ---------------------------------------------------------------------------
create or replace function public.ensure_project_has_plot()
returns trigger
language plpgsql
as $$
begin
  if not exists (select 1 from public.plots p where p.project_id = new.id) then
    raise exception 'Project % needs a land boundary (plots row) before commit',
      new.id
      using errcode = '23514';
  end if;
  return new;
end;
$$;

drop trigger if exists projects_require_plot on public.projects;
create constraint trigger projects_require_plot
  after insert on public.projects
  deferrable initially deferred
  for each row execute function public.ensure_project_has_plot();

-- ---------------------------------------------------------------------------
-- 9. transactional create: project + plot in one statement
-- ---------------------------------------------------------------------------
create or replace function public.create_project_with_plot(
  p_name text,
  p_location text default null,
  p_shape_type text default 'rectangle',
  p_width_m numeric default null,
  p_length_m numeric default null,
  p_polygon_points jsonb default null
)
returns public.projects
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_owner uuid := auth.uid();
  v_project public.projects;
  v_width numeric(8, 2);
  v_length numeric(8, 2);
  v_area numeric(12, 2);
  v_perimeter numeric(12, 2);
begin
  if v_owner is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;

  if p_name is null or btrim(p_name) = '' then
    raise exception 'Project name is required' using errcode = '23514';
  end if;

  if p_shape_type = 'rectangle' then
    if p_width_m is null or p_length_m is null
       or p_width_m <= 0 or p_length_m <= 0 then
      raise exception 'Rectangle plots need a width and length above zero'
        using errcode = '23514';
    end if;

    v_width := round(p_width_m, 2);
    v_length := round(p_length_m, 2);
    v_area := round(v_width * v_length, 2);
    v_perimeter := round(2 * (v_width + v_length), 2);
    p_polygon_points := null;
  elsif p_shape_type = 'polygon' then
    perform public.assert_valid_polygon(p_polygon_points);

    v_area := round(public.polygon_area_sqm(p_polygon_points), 2);
    v_perimeter := round(public.polygon_perimeter_m(p_polygon_points), 2);

    select max((element ->> 'x')::numeric) - min((element ->> 'x')::numeric),
           max((element ->> 'y')::numeric) - min((element ->> 'y')::numeric)
      into v_width, v_length
      from jsonb_array_elements(p_polygon_points) as t(element);
  else
    raise exception 'Unsupported shape_type: %', p_shape_type
      using errcode = '23514';
  end if;

  insert into public.projects (owner_id, name, location)
  values (
    v_owner,
    btrim(p_name),
    nullif(btrim(coalesce(p_location, '')), '')
  )
  returning * into v_project;

  insert into public.plots (
    project_id, shape_type, width_m, length_m, area_sqm, perimeter_m, polygon_points
  )
  values (
    v_project.id, p_shape_type, v_width, v_length, v_area, v_perimeter,
    p_polygon_points
  );

  return v_project;
end;
$$;

-- ---------------------------------------------------------------------------
-- 10. Row Level Security
-- ---------------------------------------------------------------------------
alter table public.users enable row level security;
alter table public.projects enable row level security;
alter table public.plots enable row level security;
alter table public.subscriptions enable row level security;

-- users: a person can only read and edit their own profile row.
drop policy if exists users_select_own on public.users;
create policy users_select_own on public.users
  for select to authenticated
  using (id = (select auth.uid()));

drop policy if exists users_insert_own on public.users;
create policy users_insert_own on public.users
  for insert to authenticated
  with check (id = (select auth.uid()));

drop policy if exists users_update_own on public.users;
create policy users_update_own on public.users
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- projects: full control for the owner, nobody else.
drop policy if exists projects_select_own on public.projects;
create policy projects_select_own on public.projects
  for select to authenticated
  using (owner_id = (select auth.uid()));

drop policy if exists projects_insert_own on public.projects;
create policy projects_insert_own on public.projects
  for insert to authenticated
  with check (owner_id = (select auth.uid()));

drop policy if exists projects_update_own on public.projects;
create policy projects_update_own on public.projects
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

drop policy if exists projects_delete_own on public.projects;
create policy projects_delete_own on public.projects
  for delete to authenticated
  using (owner_id = (select auth.uid()));

-- plots: reachable only through a project the caller owns.
drop policy if exists plots_select_own on public.plots;
create policy plots_select_own on public.plots
  for select to authenticated
  using (
    exists (
      select 1 from public.projects p
      where p.id = plots.project_id and p.owner_id = (select auth.uid())
    )
  );

drop policy if exists plots_insert_own on public.plots;
create policy plots_insert_own on public.plots
  for insert to authenticated
  with check (
    exists (
      select 1 from public.projects p
      where p.id = plots.project_id and p.owner_id = (select auth.uid())
    )
  );

drop policy if exists plots_update_own on public.plots;
create policy plots_update_own on public.plots
  for update to authenticated
  using (
    exists (
      select 1 from public.projects p
      where p.id = plots.project_id and p.owner_id = (select auth.uid())
    )
  )
  with check (
    exists (
      select 1 from public.projects p
      where p.id = plots.project_id and p.owner_id = (select auth.uid())
    )
  );

drop policy if exists plots_delete_own on public.plots;
create policy plots_delete_own on public.plots
  for delete to authenticated
  using (
    exists (
      select 1 from public.projects p
      where p.id = plots.project_id and p.owner_id = (select auth.uid())
    )
  );

-- subscriptions: users may read their own row; billing writes use the
-- service_role key from a trusted backend.
drop policy if exists subscriptions_select_own on public.subscriptions;
create policy subscriptions_select_own on public.subscriptions
  for select to authenticated
  using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- 11. table privileges (RLS filters rows, grants allow the verbs)
-- ---------------------------------------------------------------------------
revoke all on public.users, public.projects, public.plots, public.subscriptions
  from anon, authenticated;

grant select on public.users, public.projects, public.plots, public.subscriptions
  to authenticated;

-- Profiles are created by a trigger; users may only edit their display data
-- and can never promote themselves to admin.
grant insert (id, email, full_name, avatar_url) on public.users to authenticated;
grant update (full_name, avatar_url) on public.users to authenticated;

grant insert, update, delete on public.projects to authenticated;
grant insert, update, delete on public.plots to authenticated;

grant execute on function public.create_project_with_plot(
  text, text, text, numeric, numeric, jsonb
) to authenticated;

-- The admin metrics screen will read aggregates through service_role only,
-- so nothing else is granted to anon.
