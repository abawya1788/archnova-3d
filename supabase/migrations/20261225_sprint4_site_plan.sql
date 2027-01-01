-- ---------------------------------------------------------------------------
-- Sprint 4: site layout (entrance, garden, drive, path) stored with the plan
--
-- The plan keeps living in `projects.floor_plan` as a single JSON array. Room
-- entries look exactly as they did in Sprint 3; outdoor areas add a
-- `"type": "zone"` tag, which lets this RPC count rooms correctly without a
-- second column, a second table or a breaking change for existing rows.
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
  v_item jsonb;
  v_rooms integer := 0;
  v_zones integer := 0;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated' using errcode = '28000';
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

-- PostgREST caches function and table metadata; reload it after the change.
notify pgrst, 'reload schema';
