-- ---------------------------------------------------------------------------
-- Sprint 11: project_members — real collaboration, enforced by the database
--
-- The rules mirror lib/features/team/domain/team_rules.dart, so the invite sheet
-- and the backend reject the same input with the same reason:
--
--   * one owner per project, and the owner can never be demoted or removed;
--   * at most 8 people (owner included) — TeamRules.maxCollaborators;
--   * one row per address per project, compared case-insensitively;
--   * an invitation starts as `invited` and becomes `active` the moment an
--     account with that address exists (signup or already-registered invite).
--
-- Access is per project: owners manage the team, editors read and write the
-- plan, viewers read only. `public.my_project_role()` is the single place that
-- resolves "who is the caller on this project", so no policy has to query
-- `project_members` against itself (which would recurse).
-- ---------------------------------------------------------------------------

create table if not exists public.project_members (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects (id) on delete cascade,
  user_id uuid references public.users (id) on delete cascade,
  email text not null check (char_length(btrim(email)) between 3 and 160),
  role text not null default 'viewer'
    check (role in ('owner', 'editor', 'viewer')),
  status text not null default 'invited'
    check (status in ('invited', 'active')),
  invited_by uuid references public.users (id) on delete set null,
  invited_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- One address per project, whatever the casing the invitee typed.
create unique index if not exists project_members_project_email_key
  on public.project_members (project_id, lower(btrim(email)));

-- A project has exactly one owner row.
create unique index if not exists project_members_one_owner_key
  on public.project_members (project_id)
  where role = 'owner';

create index if not exists project_members_user_idx
  on public.project_members (user_id);

create index if not exists project_members_email_idx
  on public.project_members (lower(btrim(email)));

drop trigger if exists project_members_touch_updated_at on public.project_members;
create trigger project_members_touch_updated_at
  before update on public.project_members
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------------
-- 1. Role resolution
-- ---------------------------------------------------------------------------
-- Security definer: a policy on `projects` may call this, and the function
-- itself must read `projects` and `project_members` without re-entering RLS.
create or replace function public.my_project_role(p_project_id uuid)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (
      select 'owner'::text
      from public.projects p
      where p.id = p_project_id
        and p.owner_id = auth.uid()
    ),
    (
      select m.role
      from public.project_members m
      where m.project_id = p_project_id
        and m.status = 'active'
        and (
          m.user_id = auth.uid()
          or (
            m.user_id is null
            and lower(m.email) = lower(
              coalesce(
                (select u.email from public.users u where u.id = auth.uid()),
                ''
              )
            )
          )
        )
      limit 1
    )
  );
$$;

comment on function public.my_project_role(uuid) is
  'Role of the signed-in account on one project (owner/editor/viewer) or null.';

create or replace function public.is_project_member(p_project_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.my_project_role(p_project_id) is not null;
$$;

create or replace function public.can_edit_project(p_project_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.my_project_role(p_project_id) in ('owner', 'editor');
$$;

revoke all on function public.my_project_role(uuid) from public, anon;
revoke all on function public.is_project_member(uuid) from public, anon;
revoke all on function public.can_edit_project(uuid) from public, anon;
grant execute on function public.my_project_role(uuid) to authenticated;
grant execute on function public.is_project_member(uuid) to authenticated;
grant execute on function public.can_edit_project(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 2. Invariants TeamRules also enforces in the UI
-- ---------------------------------------------------------------------------
create or replace function public.project_members_guard()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
  v_other_owners integer;
begin
  if tg_op in ('INSERT', 'UPDATE') then
    new.email := lower(btrim(new.email));

    if new.email !~ '^[^@\s]+@[^@\s]+\.[^@\s]{2,}$' then
      raise exception 'That does not look like an email address.'
        using errcode = '23514';
    end if;

    if new.role = 'owner' and tg_op = 'INSERT' then
      select count(*) into v_other_owners
      from public.project_members m
      where m.project_id = new.project_id and m.role = 'owner';

      if v_other_owners > 0 then
        raise exception 'A project has one owner. Invite as editor or viewer and transfer ownership separately.'
          using errcode = '23514';
      end if;
    end if;
  end if;

  if tg_op = 'INSERT' then
    -- Inviting an address that already has an account joins immediately; an
    -- unknown address stays `invited` until that person signs up.
    if new.user_id is null then
      select u.id into new.user_id
      from public.users u
      where lower(u.email) = new.email;

      if new.user_id is not null then
        new.status := 'active';
      end if;
    end if;

    select count(*) into v_count
    from public.project_members m
    where m.project_id = new.project_id;

    -- TeamRules rejects the invitation once the list already holds 8 people.
    if v_count >= 8 then
      raise exception 'This workspace is full (8 people). Remove a collaborator first.'
        using errcode = '23514';
    end if;
  end if;

  if tg_op = 'UPDATE' and old.role = 'owner' and new.role <> 'owner' then
    raise exception 'This project needs an owner. Invite a second owner before changing this role.'
      using errcode = '23514';
  end if;

  -- Deleting the project itself cascades into this table; the parent row is
  -- already gone by then, so only a standalone owner removal is refused.
  if tg_op = 'DELETE' and old.role = 'owner'
     and exists (select 1 from public.projects p where p.id = old.project_id) then
    raise exception 'The owner cannot be removed from a project they own.'
      using errcode = '23514';
  end if;

  if tg_op = 'DELETE' then
    return old;
  end if;

  return new;
end;
$$;

drop trigger if exists project_members_guard on public.project_members;
create trigger project_members_guard
  before insert or update or delete on public.project_members
  for each row execute function public.project_members_guard();

-- ---------------------------------------------------------------------------
-- 3. Every project starts with its owner row
-- ---------------------------------------------------------------------------
create or replace function public.seed_project_owner_member()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_email text;
  v_name text;
begin
  select u.email, u.full_name into v_email, v_name
  from public.users u where u.id = new.owner_id;

  if v_email is null then
    return new;
  end if;

  insert into public.project_members (
    project_id, user_id, email, role, status
  )
  values (new.id, new.owner_id, v_email, 'owner', 'active')
  on conflict do nothing;

  return new;
end;
$$;

drop trigger if exists projects_seed_owner_member on public.projects;
create trigger projects_seed_owner_member
  after insert on public.projects
  for each row execute function public.seed_project_owner_member();

-- Backfill existing projects (idempotent).
insert into public.project_members (project_id, user_id, email, role, status)
select p.id, p.owner_id, u.email, 'owner', 'active'
from public.projects p
join public.users u on u.id = p.owner_id
where not exists (
  select 1 from public.project_members m
  where m.project_id = p.id and m.role = 'owner'
);

-- ---------------------------------------------------------------------------
-- 4. An invitation binds itself to the account that owns the address
-- ---------------------------------------------------------------------------
create or replace function public.link_member_on_signup()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.project_members m
     set user_id = new.id,
         status = 'active'
   where m.user_id is null
     and lower(m.email) = lower(new.email);

  return new;
end;
$$;

drop trigger if exists on_user_join_projects on public.users;
create trigger on_user_join_projects
  after insert or update of email on public.users
  for each row execute function public.link_member_on_signup();

-- ---------------------------------------------------------------------------
-- 5. RLS on project_members
-- ---------------------------------------------------------------------------
alter table public.project_members enable row level security;

-- Anyone on the project sees the member list; the owner manages it.
drop policy if exists project_members_select_member on public.project_members;
create policy project_members_select_member on public.project_members
  for select to authenticated
  using (public.is_project_member(project_id));

drop policy if exists project_members_insert_owner on public.project_members;
create policy project_members_insert_owner on public.project_members
  for insert to authenticated
  with check (public.my_project_role(project_id) = 'owner');

drop policy if exists project_members_update_owner on public.project_members;
create policy project_members_update_owner on public.project_members
  for update to authenticated
  using (public.my_project_role(project_id) = 'owner')
  with check (public.my_project_role(project_id) = 'owner');

drop policy if exists project_members_delete_owner on public.project_members;
create policy project_members_delete_owner on public.project_members
  for delete to authenticated
  using (public.my_project_role(project_id) = 'owner');

revoke all on public.project_members from anon, authenticated;
grant select, insert, update, delete on public.project_members to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Projects and plots: members see them, only owners change the land
-- ---------------------------------------------------------------------------
drop policy if exists projects_select_own on public.projects;
drop policy if exists projects_select_member on public.projects;
create policy projects_select_member on public.projects
  for select to authenticated
  -- The inline `owner_id` branch is what makes `insert ... returning` work:
  -- RETURNING is checked against the select policy before the after-insert
  -- trigger has written the owner's project_members row.
  using (owner_id = (select auth.uid()) or public.is_project_member(id));

drop policy if exists plots_select_own on public.plots;
drop policy if exists plots_select_member on public.plots;
create policy plots_select_member on public.plots
  for select to authenticated
  using (
    exists (
      select 1 from public.projects p
      where p.id = plots.project_id and p.owner_id = (select auth.uid())
    )
    or public.is_project_member(project_id)
  );

-- The boundary defines the land everything else is measured against, so an
-- editor cannot move it; only the owner writes `plots`.
drop policy if exists plots_insert_own on public.plots;
drop policy if exists plots_insert_owner on public.plots;
create policy plots_insert_owner on public.plots
  for insert to authenticated
  with check (public.my_project_role(project_id) = 'owner');

drop policy if exists plots_update_own on public.plots;
drop policy if exists plots_update_owner on public.plots;
create policy plots_update_owner on public.plots
  for update to authenticated
  using (public.my_project_role(project_id) = 'owner')
  with check (public.my_project_role(project_id) = 'owner');

drop policy if exists plots_delete_own on public.plots;
drop policy if exists plots_delete_owner on public.plots;
create policy plots_delete_owner on public.plots
  for delete to authenticated
  using (public.my_project_role(project_id) = 'owner');

-- ---------------------------------------------------------------------------
-- 7. save_floor_plan: owner and editor write, viewer is refused
-- ---------------------------------------------------------------------------
create or replace function public.save_floor_plan(
  p_project_id uuid,
  p_rooms jsonb
)
returns public.projects
language plpgsql
security definer
set search_path = public
as $$
declare
  v_project public.projects;
  v_item jsonb;
  v_rooms integer := 0;
  v_zones integer := 0;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;

  if not public.can_edit_project(p_project_id) then
    raise exception 'Project not found or not editable by you'
      using errcode = '42501';
  end if;

  if p_rooms is null or jsonb_typeof(p_rooms) <> 'array' then
    raise exception 'Floor plan must be a JSON array' using errcode = '22023';
  end if;

  if jsonb_array_length(p_rooms) > 60 then
    raise exception 'A plan is limited to 60 entries' using errcode = '23514';
  end if;

  for v_item in select * from jsonb_array_elements(p_rooms) loop
    if jsonb_typeof(v_item) <> 'object' then
      raise exception 'Each plan entry must be a JSON object'
        using errcode = '22023';
    end if;

    if coalesce(btrim(v_item ->> 'id'), '') = '' then
      raise exception 'Each plan entry needs an id' using errcode = '23514';
    end if;

    if jsonb_typeof(v_item -> 'x') <> 'number'
       or jsonb_typeof(v_item -> 'y') <> 'number'
       or jsonb_typeof(v_item -> 'width') <> 'number'
       or jsonb_typeof(v_item -> 'height') <> 'number' then
      raise exception 'Plan geometry must be numeric' using errcode = '22023';
    end if;

    if (v_item ->> 'width')::numeric <= 0
       or (v_item ->> 'height')::numeric <= 0 then
      raise exception 'Plan dimensions must be positive' using errcode = '23514';
    end if;

    if v_item ->> 'type' = 'zone' then
      if (v_item ->> 'kind') not in ('entrance', 'garden', 'driveway', 'path') then
        raise exception 'Unknown site zone kind: %', v_item ->> 'kind'
          using errcode = '22023';
      end if;
      v_zones := v_zones + 1;
      if v_zones > 20 then
        raise exception 'A site plan is limited to 20 outdoor areas'
          using errcode = '23514';
      end if;
      continue;
    end if;

    if coalesce(btrim(v_item ->> 'name'), '') = '' then
      raise exception 'Each room needs an id and a name'
        using errcode = '23514';
    end if;

    if v_item ? 'openings' and jsonb_typeof(v_item -> 'openings') <> 'array' then
      raise exception 'Room openings must be a JSON array'
        using errcode = '22023';
    end if;

    v_rooms := v_rooms + 1;
    if v_rooms > 40 then
      raise exception 'A floor plan is limited to 40 rooms'
        using errcode = '23514';
    end if;
  end loop;

  update public.projects
     set floor_plan = p_rooms,
         rooms = v_rooms
   where id = p_project_id
  returning * into v_project;

  if v_project.id is null then
    raise exception 'Project not found or not editable by you'
      using errcode = '42501';
  end if;

  return v_project;
end;
$$;

revoke all on function public.save_floor_plan(uuid, jsonb) from public, anon;
grant execute on function public.save_floor_plan(uuid, jsonb) to authenticated;

-- A viewer must not update the plan row directly either.
drop policy if exists projects_update_own on public.projects;
drop policy if exists projects_update_owner on public.projects;
create policy projects_update_owner on public.projects
  for update to authenticated
  using (public.my_project_role(id) = 'owner')
  with check (public.my_project_role(id) = 'owner');

drop policy if exists projects_delete_own on public.projects;
drop policy if exists projects_delete_owner on public.projects;
create policy projects_delete_owner on public.projects
  for delete to authenticated
  using (public.my_project_role(id) = 'owner');

-- ---------------------------------------------------------------------------
-- 8. Admin role helpers the dashboard relies on
-- ---------------------------------------------------------------------------
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.users u
    where u.id = auth.uid() and u.role = 'admin'
  );
$$;

revoke all on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated;

-- ---------------------------------------------------------------------------
-- 9. The billing ledger stays write-only for the service role, but an admin may
--    audit it from the dashboard. Everybody else still gets a 403.
-- ---------------------------------------------------------------------------
drop policy if exists billing_events_select_admin on public.billing_events;
create policy billing_events_select_admin on public.billing_events
  for select to authenticated
  using (public.is_admin());

grant select on public.billing_events to authenticated;

notify pgrst, 'reload schema';
