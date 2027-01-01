-- ---------------------------------------------------------------------------
-- Sprint 3: 2D room designer persisted on the project row
--
-- The floor plan is stored as a JSONB array on `projects` rather than in
-- separate tables: a plan is always read, validated and replaced as a whole,
-- and the existing project RLS policies already scope it to its owner. The
-- derived `projects.rooms` counter is kept in sync by the RPC below.
-- ---------------------------------------------------------------------------

alter table public.projects
  add column if not exists floor_plan jsonb not null default '[]'::jsonb;

alter table public.projects
  drop constraint if exists projects_floor_plan_is_array;

alter table public.projects
  add constraint projects_floor_plan_is_array
  check (jsonb_typeof(floor_plan) = 'array');

-- ---------------------------------------------------------------------------
-- Replaces a project's plan after validating the payload shape.
--
-- Structural rules (areas, setbacks, opening sizes) are enforced client side by
-- `BuildingRules`; this function guards the invariants the database can cheaply
-- check and refuses payloads that would break the canvas or the counters.
-- ---------------------------------------------------------------------------
create or replace function public.save_floor_plan(
  p_project_id uuid,
  p_rooms jsonb
)
returns public.projects
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_project public.projects;
  v_room jsonb;
  v_count integer := 0;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;

  if p_rooms is null or jsonb_typeof(p_rooms) <> 'array' then
    raise exception 'Floor plan must be a JSON array' using errcode = '22023';
  end if;

  if jsonb_array_length(p_rooms) > 40 then
    raise exception 'A floor plan is limited to 40 rooms' using errcode = '23514';
  end if;

  for v_room in select * from jsonb_array_elements(p_rooms) loop
    if jsonb_typeof(v_room) <> 'object' then
      raise exception 'Each room must be a JSON object' using errcode = '22023';
    end if;

    if coalesce(btrim(v_room ->> 'id'), '') = ''
       or coalesce(btrim(v_room ->> 'name'), '') = '' then
      raise exception 'Each room needs an id and a name' using errcode = '23514';
    end if;

    if jsonb_typeof(v_room -> 'x') <> 'number'
       or jsonb_typeof(v_room -> 'y') <> 'number'
       or jsonb_typeof(v_room -> 'width') <> 'number'
       or jsonb_typeof(v_room -> 'height') <> 'number' then
      raise exception 'Room geometry must be numeric' using errcode = '22023';
    end if;

    if (v_room ->> 'width')::numeric <= 0
       or (v_room ->> 'height')::numeric <= 0 then
      raise exception 'Room dimensions must be positive' using errcode = '23514';
    end if;

    if v_room ? 'openings' and jsonb_typeof(v_room -> 'openings') <> 'array' then
      raise exception 'Room openings must be a JSON array' using errcode = '22023';
    end if;

    v_count := v_count + 1;
  end loop;

  update public.projects
     set floor_plan = p_rooms,
         rooms = v_count
   where id = p_project_id
     and owner_id = auth.uid()
  returning * into v_project;

  if v_project.id is null then
    raise exception 'Project not found or not owned by you'
      using errcode = '42501';
  end if;

  return v_project;
end;
$$;

revoke all on function public.save_floor_plan(uuid, jsonb) from public;
revoke all on function public.save_floor_plan(uuid, jsonb) from anon;
grant execute on function public.save_floor_plan(uuid, jsonb) to authenticated;

-- The existing `grant select on public.projects` covers the new column, and the
-- `grant insert, update, delete on public.projects` already lets an owner write
-- it directly; the RPC is the supported path because it keeps `rooms` in sync.
