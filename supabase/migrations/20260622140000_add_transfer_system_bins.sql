-- Adds system-managed warehouse locations for transfer staging and receiving.
-- This keeps warehouse_inventory_events consistent by giving transfer flows
-- real from/to bins inside the existing warehouse_open_bin_groups/bins model.

alter table public.warehouse_open_bin_groups
drop constraint if exists warehouse_open_bin_groups_zone_type_check;

alter table public.warehouse_open_bin_groups
add constraint warehouse_open_bin_groups_zone_type_check
check (
  zone_type in (
    'open_bin',
    'pick_zone',
    'bulk_zone',
    'transfer_hold',
    'receiving_dock'
  )
);

alter table public.warehouse_open_bin_groups
add column if not exists is_system boolean not null default false;

alter table public.warehouse_open_bins
add column if not exists is_system boolean not null default false;

with warehouses as (
  select id
  from public."Warehouses"
),
insert_transfer_hold_groups as (
  insert into public.warehouse_open_bin_groups (
    warehouse_id,
    zone_type,
    name,
    label_prefix,
    rows_count,
    columns_count,
    created_by,
    is_system
  )
  select
    w.id,
    'transfer_hold',
    'Transfer Hold',
    'TH',
    1,
    1,
    null,
    true
  from warehouses w
  where not exists (
    select 1
    from public.warehouse_open_bin_groups g
    where g.warehouse_id = w.id
      and g.zone_type = 'transfer_hold'
      and g.is_system = true
  )
  returning id, warehouse_id
),
insert_receiving_dock_groups as (
  insert into public.warehouse_open_bin_groups (
    warehouse_id,
    zone_type,
    name,
    label_prefix,
    rows_count,
    columns_count,
    created_by,
    is_system
  )
  select
    w.id,
    'receiving_dock',
    'Receiving Dock',
    'RD',
    1,
    1,
    null,
    true
  from warehouses w
  where not exists (
    select 1
    from public.warehouse_open_bin_groups g
    where g.warehouse_id = w.id
      and g.zone_type = 'receiving_dock'
      and g.is_system = true
  )
  returning id, warehouse_id
)
select 1;

insert into public.warehouse_open_bins (
  warehouse_id,
  group_id,
  row_index,
  column_index,
  cell_label,
  bin_code,
  is_active,
  is_occupied,
  packed_item_count,
  max_item_count,
  note,
  is_system
)
select
  g.warehouse_id,
  g.id,
  1,
  1,
  'A1',
  'SYS-TRANSFER-HOLD',
  true,
  false,
  0,
  999999,
  'System transfer staging bin',
  true
from public.warehouse_open_bin_groups g
where g.zone_type = 'transfer_hold'
  and g.is_system = true
  and not exists (
    select 1
    from public.warehouse_open_bins b
    where b.group_id = g.id
      and b.is_system = true
  );

insert into public.warehouse_open_bins (
  warehouse_id,
  group_id,
  row_index,
  column_index,
  cell_label,
  bin_code,
  is_active,
  is_occupied,
  packed_item_count,
  max_item_count,
  note,
  is_system
)
select
  g.warehouse_id,
  g.id,
  1,
  1,
  'A1',
  'SYS-RECEIVING-DOCK',
  true,
  false,
  0,
  999999,
  'System receiving dock bin',
  true
from public.warehouse_open_bin_groups g
where g.zone_type = 'receiving_dock'
  and g.is_system = true
  and not exists (
    select 1
    from public.warehouse_open_bins b
    where b.group_id = g.id
      and b.is_system = true
  );
