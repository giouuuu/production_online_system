create or replace function public.create_warehouse_with_admin(
  p_code text,
  p_name text
)
returns table (
  id uuid,
  code text,
  name text,
  is_active boolean
)
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_code text := btrim(coalesce(p_code, ''));
  v_name text := btrim(coalesce(p_name, ''));
  v_warehouse_id uuid;
  v_warehouse_role_id uuid;
begin
  if v_user_id is null then
    raise exception 'No authenticated user found.';
  end if;

  if v_code = '' then
    raise exception 'Warehouse code is required.';
  end if;

  if v_name = '' then
    raise exception 'Warehouse name is required.';
  end if;

  insert into public."Warehouses" (
    code,
    name,
    created_by
  )
  values (
    v_code,
    v_name,
    v_user_id
  )
  returning "Warehouses".id, "Warehouses".code, "Warehouses".name, "Warehouses".is_active
  into id, code, name, is_active;

  v_warehouse_id := id;

  insert into public."WarehouseRoles" (
    warehouse_id,
    role_key,
    name,
    description,
    created_by
  )
  values (
    v_warehouse_id,
    'admin',
    'Warehouse Admin',
    'Auto-created admin role assigned to warehouse creator.',
    v_user_id
  )
  returning "WarehouseRoles".id
  into v_warehouse_role_id;

  insert into public."WarehouseUsers" (
    warehouse_id,
    user_id,
    status,
    invited_by
  )
  values (
    v_warehouse_id,
    v_user_id,
    'active',
    v_user_id
  )
  on conflict (warehouse_id, user_id) do update
  set
    status = excluded.status,
    invited_by = excluded.invited_by,
    joined_at = coalesce(public."WarehouseUsers".joined_at, now());

  insert into public."UserWarehouseRoles" (
    user_id,
    warehouse_role_id,
    assigned_by,
    is_active
  )
  values (
    v_user_id,
    v_warehouse_role_id,
    v_user_id,
    true
  );

  insert into public."WarehouseRoleMenuAccess" (
    warehouse_role_id,
    route_location,
    can_access,
    created_by
  )
  select
    v_warehouse_role_id,
    am.route_location,
    true,
    v_user_id
  from public."AppMenus" am
  on conflict (warehouse_role_id, route_location) do update
  set
    can_access = excluded.can_access;

  return next;
end;
$$;

grant execute on function public.create_warehouse_with_admin(text, text) to authenticated;
