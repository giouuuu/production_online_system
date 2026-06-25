create table if not exists public.transfer_requests (
  id uuid primary key default gen_random_uuid(),
  request_code text not null unique,
  from_warehouse_id uuid not null,
  to_warehouse_id uuid not null,
  status text not null default 'open' check (status in ('open','approved','in_transit','delivered','received','cancelled')),
  notes text null,
  approved_at timestamptz null,
  dispatched_at timestamptz null,
  delivered_at timestamptz null,
  received_at timestamptz null,
  cancelled_at timestamptz null,
  cancellation_note text null,
  created_by uuid null,
  updated_by uuid null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.transfer_request_items (
  id uuid primary key default gen_random_uuid(),
  transfer_request_id uuid not null references public.transfer_requests(id) on delete cascade,
  product_variant_id uuid not null,
  sku text not null,
  item_name text not null,
  uom text null,
  qty_requested integer not null check (qty_requested >= 0),
  qty_approved integer not null default 0 check (qty_approved >= 0),
  qty_dispatched integer not null default 0 check (qty_dispatched >= 0),
  qty_received integer not null default 0 check (qty_received >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (transfer_request_id, product_variant_id)
);

create table if not exists public.transfer_request_events (
  id uuid primary key default gen_random_uuid(),
  transfer_request_id uuid not null references public.transfer_requests(id) on delete cascade,
  event_type text not null,
  event_title text not null,
  event_detail text null,
  actor_user_id uuid null,
  actor_name text null,
  created_at timestamptz not null default now()
);

create table if not exists public.inventory_transfer_movements (
  id uuid primary key default gen_random_uuid(),
  transfer_request_id uuid not null references public.transfer_requests(id) on delete cascade,
  warehouse_id uuid not null,
  movement_type text not null check (movement_type in ('transfer_out','transfer_in')),
  moved_at timestamptz not null default now(),
  product_variant_id uuid not null,
  sku text not null,
  item_name text not null,
  quantity integer not null check (quantity >= 0),
  from_warehouse_id uuid not null,
  to_warehouse_id uuid not null,
  created_by uuid null,
  created_at timestamptz not null default now(),
  unique (transfer_request_id, warehouse_id, movement_type, product_variant_id)
);

create index if not exists transfer_requests_from_status_idx
on public.transfer_requests (from_warehouse_id, status, created_at desc);

create index if not exists transfer_requests_to_status_idx
on public.transfer_requests (to_warehouse_id, status, created_at desc);

create index if not exists transfer_request_items_transfer_idx
on public.transfer_request_items (transfer_request_id);

create index if not exists transfer_request_events_transfer_idx
on public.transfer_request_events (transfer_request_id, created_at desc);

create index if not exists inventory_transfer_movements_transfer_idx
on public.inventory_transfer_movements (transfer_request_id, moved_at desc);

alter table public.transfer_requests enable row level security;
alter table public.transfer_request_items enable row level security;
alter table public.transfer_request_events enable row level security;
alter table public.inventory_transfer_movements enable row level security;

create policy "Authenticated users can manage transfer requests"
on public.transfer_requests
for all
to authenticated
using (true)
with check (true);

create policy "Authenticated users can manage transfer request items"
on public.transfer_request_items
for all
to authenticated
using (true)
with check (true);

create policy "Authenticated users can view transfer request events"
on public.transfer_request_events
for select
to authenticated
using (true);

create policy "Authenticated users can insert transfer request events"
on public.transfer_request_events
for insert
to authenticated
with check (true);

create policy "Authenticated users can view transfer movements"
on public.inventory_transfer_movements
for select
to authenticated
using (true);

create policy "Authenticated users can insert transfer movements"
on public.inventory_transfer_movements
for insert
to authenticated
with check (true);

create or replace function public.set_updated_at_timestamp()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger set_transfer_requests_updated_at
before update on public.transfer_requests
for each row execute function public.set_updated_at_timestamp();

create trigger set_transfer_request_items_updated_at
before update on public.transfer_request_items
for each row execute function public.set_updated_at_timestamp();

create or replace function public.transfer_requests_log_event(
  p_transfer_request_id uuid,
  p_event_type text,
  p_event_title text,
  p_event_detail text,
  p_actor_user_id uuid,
  p_actor_name text
)
returns void
language plpgsql
as $$
begin
  insert into public.transfer_request_events (
    transfer_request_id,
    event_type,
    event_title,
    event_detail,
    actor_user_id,
    actor_name
  ) values (
    p_transfer_request_id,
    p_event_type,
    p_event_title,
    p_event_detail,
    p_actor_user_id,
    p_actor_name
  );
end;
$$;

create or replace function public.transfer_request_available_to_transfer(
  p_from_warehouse_id uuid,
  p_product_variant_id uuid,
  p_exclude_transfer_id uuid default null
)
returns integer
language plpgsql
as $$
declare
  v_on_hand integer := 0;
  v_reserved integer := 0;
begin
  select coalesce(sum(quantity_on_hand), 0)
  into v_on_hand
  from public.inventory_stock
  where warehouse_id = p_from_warehouse_id
    and variant_id = p_product_variant_id;

  select coalesce(sum(tri.qty_approved), 0)
  into v_reserved
  from public.transfer_request_items tri
  join public.transfer_requests tr on tr.id = tri.transfer_request_id
  where tr.from_warehouse_id = p_from_warehouse_id
    and tri.product_variant_id = p_product_variant_id
    and tr.status = 'approved'
    and (p_exclude_transfer_id is null or tr.id <> p_exclude_transfer_id);

  return greatest(v_on_hand - v_reserved, 0);
end;
$$;

create or replace function public.transfer_request_reserved_qty(
  p_from_warehouse_id uuid,
  p_product_variant_id uuid
)
returns integer
language sql
as $$
  select coalesce(sum(tri.qty_approved), 0)::integer
  from public.transfer_request_items tri
  join public.transfer_requests tr on tr.id = tri.transfer_request_id
  where tr.from_warehouse_id = p_from_warehouse_id
    and tri.product_variant_id = p_product_variant_id
    and tr.status = 'approved';
$$;

create or replace function public.transfer_request_transition(
  p_transfer_request_id uuid,
  p_to_status text,
  p_actor_user_id uuid default null,
  p_actor_name text default null,
  p_cancellation_note text default null
)
returns jsonb
language plpgsql
as $$
declare
  v_transfer public.transfer_requests%rowtype;
  v_now timestamptz := now();
  v_allowed boolean := false;
  v_item record;
  v_received_qty integer;
begin
  select * into v_transfer
  from public.transfer_requests
  where id = p_transfer_request_id
  for update;

  if not found then
    raise exception 'Transfer request not found.';
  end if;

  if p_to_status not in ('approved','in_transit','delivered','received','cancelled') then
    raise exception 'Invalid transition target status: %', p_to_status;
  end if;

  v_allowed := (
    (v_transfer.status = 'open' and p_to_status in ('approved', 'cancelled')) or
    (v_transfer.status = 'approved' and p_to_status in ('in_transit', 'cancelled')) or
    (v_transfer.status = 'in_transit' and p_to_status = 'delivered') or
    (v_transfer.status = 'delivered' and p_to_status = 'received')
  );

  if not v_allowed then
    raise exception 'Invalid transition from % to %.', v_transfer.status, p_to_status;
  end if;

  if p_to_status = 'cancelled' and coalesce(trim(p_cancellation_note), '') = '' then
    raise exception 'Cancellation note is required.';
  end if;

  if p_to_status = 'in_transit' then
    update public.transfer_request_items
    set qty_dispatched = qty_approved
    where transfer_request_id = p_transfer_request_id;

    insert into public.inventory_transfer_movements (
      transfer_request_id,
      warehouse_id,
      movement_type,
      moved_at,
      product_variant_id,
      sku,
      item_name,
      quantity,
      from_warehouse_id,
      to_warehouse_id,
      created_by
    )
    select
      p_transfer_request_id,
      v_transfer.from_warehouse_id,
      'transfer_out',
      v_now,
      tri.product_variant_id,
      tri.sku,
      tri.item_name,
      tri.qty_approved,
      v_transfer.from_warehouse_id,
      v_transfer.to_warehouse_id,
      p_actor_user_id
    from public.transfer_request_items tri
    where tri.transfer_request_id = p_transfer_request_id
      and tri.qty_approved > 0
    on conflict (transfer_request_id, warehouse_id, movement_type, product_variant_id)
    do nothing;
  end if;

  if p_to_status = 'received' then
    update public.transfer_request_items
    set qty_received = coalesce(nullif(qty_dispatched, 0), qty_approved)
    where transfer_request_id = p_transfer_request_id;

    insert into public.inventory_transfer_movements (
      transfer_request_id,
      warehouse_id,
      movement_type,
      moved_at,
      product_variant_id,
      sku,
      item_name,
      quantity,
      from_warehouse_id,
      to_warehouse_id,
      created_by
    )
    select
      p_transfer_request_id,
      v_transfer.to_warehouse_id,
      'transfer_in',
      v_now,
      tri.product_variant_id,
      tri.sku,
      tri.item_name,
      coalesce(nullif(tri.qty_dispatched, 0), tri.qty_approved),
      v_transfer.from_warehouse_id,
      v_transfer.to_warehouse_id,
      p_actor_user_id
    from public.transfer_request_items tri
    where tri.transfer_request_id = p_transfer_request_id
      and coalesce(nullif(tri.qty_dispatched, 0), tri.qty_approved) > 0
    on conflict (transfer_request_id, warehouse_id, movement_type, product_variant_id)
    do nothing;
  end if;

  update public.transfer_requests
  set
    status = p_to_status,
    approved_at = case when p_to_status = 'approved' then v_now else approved_at end,
    dispatched_at = case when p_to_status = 'in_transit' then v_now else dispatched_at end,
    delivered_at = case when p_to_status = 'delivered' then v_now else delivered_at end,
    received_at = case when p_to_status = 'received' then v_now else received_at end,
    cancelled_at = case when p_to_status = 'cancelled' then v_now else cancelled_at end,
    cancellation_note = case when p_to_status = 'cancelled' then trim(p_cancellation_note) else cancellation_note end,
    updated_by = p_actor_user_id
  where id = p_transfer_request_id;

  perform public.transfer_requests_log_event(
    p_transfer_request_id,
    'status_changed',
    initcap(replace(p_to_status, '_', ' ')),
    case
      when p_to_status = 'cancelled' then coalesce(trim(p_cancellation_note), '')
      else format('Status changed from %s to %s.', v_transfer.status, p_to_status)
    end,
    p_actor_user_id,
    p_actor_name
  );

  return jsonb_build_object('success', true, 'status', p_to_status);
end;
$$;

create or replace function public.transfer_request_approve(
  p_transfer_request_id uuid,
  p_items jsonb,
  p_actor_user_id uuid default null,
  p_actor_name text default null
)
returns jsonb
language plpgsql
as $$
declare
  v_transfer public.transfer_requests%rowtype;
  v_item record;
  v_approved integer;
  v_available integer;
begin
  select * into v_transfer
  from public.transfer_requests
  where id = p_transfer_request_id
  for update;

  if not found then
    raise exception 'Transfer request not found.';
  end if;

  if v_transfer.status <> 'open' then
    raise exception 'Only open transfers can be approved.';
  end if;

  for v_item in
    select tri.id, tri.qty_requested, tri.product_variant_id, payload.approved_qty
    from public.transfer_request_items tri
    join lateral (
      select (j->>'approved_qty')::integer as approved_qty
      from jsonb_array_elements(p_items) j
      where (j->>'item_id')::uuid = tri.id
      limit 1
    ) payload on true
    where tri.transfer_request_id = p_transfer_request_id
  loop
    v_approved := coalesce(v_item.approved_qty, 0);

    if v_approved < 0 then
      raise exception 'Approved quantity cannot be negative.';
    end if;

    if v_approved > v_item.qty_requested then
      raise exception 'Approved quantity cannot exceed requested quantity.';
    end if;

    v_available := public.transfer_request_available_to_transfer(
      v_transfer.from_warehouse_id,
      v_item.product_variant_id,
      p_transfer_request_id
    );

    if v_approved > v_available then
      raise exception 'Approved quantity cannot exceed available_to_transfer.';
    end if;

    update public.transfer_request_items
    set qty_approved = v_approved
    where id = v_item.id;
  end loop;

  perform public.transfer_requests_log_event(
    p_transfer_request_id,
    'approved',
    'Approved transfer quantities',
    null,
    p_actor_user_id,
    p_actor_name
  );

  return public.transfer_request_transition(
    p_transfer_request_id,
    'approved',
    p_actor_user_id,
    p_actor_name,
    null
  );
end;
$$;

create or replace function public.transfer_request_save(
  p_transfer_request_id uuid,
  p_from_warehouse_id uuid,
  p_to_warehouse_id uuid,
  p_notes text,
  p_items jsonb,
  p_actor_user_id uuid default null,
  p_actor_name text default null
)
returns uuid
language plpgsql
as $$
declare
  v_transfer_id uuid;
  v_item jsonb;
  v_request_code text;
  v_now_tag text;
begin
  if p_transfer_request_id is null then
    v_now_tag := to_char(now(), 'YYMMDDHH24MISS');
    v_request_code := format('TR-%s-%s', v_now_tag, substring(gen_random_uuid()::text, 1, 4));

    insert into public.transfer_requests (
      request_code,
      from_warehouse_id,
      to_warehouse_id,
      status,
      notes,
      created_by,
      updated_by
    ) values (
      v_request_code,
      p_from_warehouse_id,
      p_to_warehouse_id,
      'open',
      nullif(trim(p_notes), ''),
      p_actor_user_id,
      p_actor_user_id
    )
    returning id into v_transfer_id;

    perform public.transfer_requests_log_event(
      v_transfer_id,
      'created',
      'Transfer created',
      null,
      p_actor_user_id,
      p_actor_name
    );
  else
    v_transfer_id := p_transfer_request_id;

    update public.transfer_requests
    set
      from_warehouse_id = p_from_warehouse_id,
      to_warehouse_id = p_to_warehouse_id,
      notes = nullif(trim(p_notes), ''),
      updated_by = p_actor_user_id
    where id = v_transfer_id
      and status = 'open';

    if not found then
      raise exception 'Only open transfers can be edited.';
    end if;
  end if;

  delete from public.transfer_request_items
  where transfer_request_id = v_transfer_id;

  for v_item in select * from jsonb_array_elements(p_items)
  loop
    insert into public.transfer_request_items (
      transfer_request_id,
      product_variant_id,
      sku,
      item_name,
      uom,
      qty_requested
    ) values (
      v_transfer_id,
      (v_item->>'product_variant_id')::uuid,
      coalesce(v_item->>'sku', ''),
      coalesce(v_item->>'item_name', ''),
      nullif(v_item->>'uom', ''),
      greatest(coalesce((v_item->>'qty_requested')::integer, 0), 0)
    );
  end loop;

  perform public.transfer_requests_log_event(
    v_transfer_id,
    'saved',
    'Transfer saved',
    'Details and items updated.',
    p_actor_user_id,
    p_actor_name
  );

  return v_transfer_id;
end;
$$;

create or replace function public.transfer_request_delete(
  p_transfer_request_id uuid,
  p_actor_user_id uuid default null,
  p_actor_name text default null
)
returns void
language plpgsql
as $$
declare
  v_transfer public.transfer_requests%rowtype;
begin
  select * into v_transfer
  from public.transfer_requests
  where id = p_transfer_request_id
  for update;

  if not found then
    return;
  end if;

  if v_transfer.status in ('in_transit', 'delivered', 'received') then
    raise exception 'Cannot delete transfer once in transit/delivered/received.';
  end if;

  perform public.transfer_requests_log_event(
    p_transfer_request_id,
    'deleted',
    'Transfer deleted',
    null,
    p_actor_user_id,
    p_actor_name
  );

  delete from public.transfer_requests where id = p_transfer_request_id;
end;
$$;

insert into public."AppMenus" (
  module_label,
  menu_label,
  route_location,
  description,
  sort_order
)
values
  ('Inventory', 'Transfers', '/inventory/transfers', 'Warehouse transfer requests and lifecycle controls', 95)
on conflict (route_location) do update
set
  module_label = excluded.module_label,
  menu_label = excluded.menu_label,
  description = excluded.description,
  sort_order = excluded.sort_order;

insert into public."WarehouseRoleMenuAccess" (
  warehouse_role_id,
  route_location,
  can_access,
  created_by
)
select wr.id, '/inventory/transfers', true, wr.created_by
from public."WarehouseRoles" wr
where wr.role_key = 'admin'
on conflict (warehouse_role_id, route_location) do update
set can_access = true;
