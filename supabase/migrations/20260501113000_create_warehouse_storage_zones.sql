create table if not exists public.warehouse_open_bin_groups (
  id uuid primary key default gen_random_uuid(),
  warehouse_id uuid not null references public."Warehouses"(id) on delete cascade,
  zone_type text not null default 'open_bin' check (zone_type in ('open_bin', 'pick_zone', 'bulk_zone')),
  name text not null,
  label_prefix text not null,
  rows_count integer not null check (rows_count >= 1 and rows_count <= 26),
  columns_count integer not null check (columns_count >= 1 and columns_count <= 99),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  created_by uuid references auth.users(id) on delete set null,
  unique (warehouse_id, name)
);

create index if not exists warehouse_open_bin_groups_warehouse_idx
  on public.warehouse_open_bin_groups (warehouse_id, created_at desc);

create index if not exists warehouse_open_bin_groups_zone_type_idx
  on public.warehouse_open_bin_groups (warehouse_id, zone_type, created_at desc);

alter table public.warehouse_open_bin_groups enable row level security;

drop policy if exists "Authenticated users can view warehouse open bin groups"
  on public.warehouse_open_bin_groups;
drop policy if exists "Authenticated users can create warehouse open bin groups"
  on public.warehouse_open_bin_groups;
drop policy if exists "Authenticated users can update warehouse open bin groups"
  on public.warehouse_open_bin_groups;
drop policy if exists "Authenticated users can delete warehouse open bin groups"
  on public.warehouse_open_bin_groups;

create policy "Authenticated users can view warehouse open bin groups"
  on public.warehouse_open_bin_groups
  for select
  to authenticated
  using (true);

create policy "Authenticated users can create warehouse open bin groups"
  on public.warehouse_open_bin_groups
  for insert
  to authenticated
  with check (true);

create policy "Authenticated users can update warehouse open bin groups"
  on public.warehouse_open_bin_groups
  for update
  to authenticated
  using (true)
  with check (true);

create policy "Authenticated users can delete warehouse open bin groups"
  on public.warehouse_open_bin_groups
  for delete
  to authenticated
  using (true);

create table if not exists public.warehouse_open_bins (
  id uuid primary key default gen_random_uuid(),
  warehouse_id uuid not null references public."Warehouses"(id) on delete cascade,
  group_id uuid not null references public.warehouse_open_bin_groups(id) on delete cascade,
  row_index integer not null check (row_index >= 1),
  column_index integer not null check (column_index >= 1),
  cell_label text not null,
  bin_code text not null,
  is_active boolean not null default true,
  is_occupied boolean not null default false,
  packed_item_count integer not null default 0 check (packed_item_count >= 0),
  max_item_count integer not null default 100 check (max_item_count > 0),
  current_product_variant_id uuid references public.product_variants(id) on delete set null,
  current_production_order_detail_id uuid references public.production_order_details(id) on delete set null,
  note text,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  unique (group_id, row_index, column_index),
  unique (warehouse_id, bin_code)
);

create index if not exists warehouse_open_bins_warehouse_idx
  on public.warehouse_open_bins (warehouse_id, group_id);

create index if not exists warehouse_open_bins_variant_idx
  on public.warehouse_open_bins (warehouse_id, current_product_variant_id, is_active);

create index if not exists warehouse_open_bins_capacity_idx
  on public.warehouse_open_bins (warehouse_id, max_item_count, packed_item_count);

alter table public.warehouse_open_bins enable row level security;

drop policy if exists "Authenticated users can view warehouse open bins"
  on public.warehouse_open_bins;
drop policy if exists "Authenticated users can create warehouse open bins"
  on public.warehouse_open_bins;
drop policy if exists "Authenticated users can update warehouse open bins"
  on public.warehouse_open_bins;
drop policy if exists "Authenticated users can delete warehouse open bins"
  on public.warehouse_open_bins;

create policy "Authenticated users can view warehouse open bins"
  on public.warehouse_open_bins
  for select
  to authenticated
  using (true);

create policy "Authenticated users can create warehouse open bins"
  on public.warehouse_open_bins
  for insert
  to authenticated
  with check (true);

create policy "Authenticated users can update warehouse open bins"
  on public.warehouse_open_bins
  for update
  to authenticated
  using (true)
  with check (true);

create policy "Authenticated users can delete warehouse open bins"
  on public.warehouse_open_bins
  for delete
  to authenticated
  using (true);

create table if not exists public.warehouse_bulk_entries (
  id uuid primary key default gen_random_uuid(),
  warehouse_id uuid not null references public."Warehouses"(id) on delete cascade,
  bulk_bin_id uuid not null references public.warehouse_open_bins(id) on delete cascade,
  source_open_bin_id uuid references public.warehouse_open_bins(id) on delete set null,
  product_variant_id uuid not null references public.product_variants(id) on delete restrict,
  production_order_detail_id uuid references public.production_order_details(id) on delete set null,
  entry_code text not null unique,
  quantity integer not null check (quantity > 0),
  status text not null default 'active' check (status in ('active', 'depleted', 'moved')),
  note text,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  created_by uuid references public."Users"(id) on delete set null
);

create index if not exists warehouse_bulk_entries_bin_idx
  on public.warehouse_bulk_entries (bulk_bin_id, status, created_at desc);

create index if not exists warehouse_bulk_entries_warehouse_variant_idx
  on public.warehouse_bulk_entries (warehouse_id, product_variant_id, status, created_at desc);

alter table public.warehouse_bulk_entries enable row level security;

drop policy if exists "Authenticated users can view warehouse bulk entries"
  on public.warehouse_bulk_entries;
drop policy if exists "Authenticated users can create warehouse bulk entries"
  on public.warehouse_bulk_entries;
drop policy if exists "Authenticated users can update warehouse bulk entries"
  on public.warehouse_bulk_entries;
drop policy if exists "Authenticated users can delete warehouse bulk entries"
  on public.warehouse_bulk_entries;

create policy "Authenticated users can view warehouse bulk entries"
  on public.warehouse_bulk_entries
  for select
  to authenticated
  using (true);

create policy "Authenticated users can create warehouse bulk entries"
  on public.warehouse_bulk_entries
  for insert
  to authenticated
  with check (true);

create policy "Authenticated users can update warehouse bulk entries"
  on public.warehouse_bulk_entries
  for update
  to authenticated
  using (true)
  with check (true);

create policy "Authenticated users can delete warehouse bulk entries"
  on public.warehouse_bulk_entries
  for delete
  to authenticated
  using (true);

insert into public."AppMenus" (
  module_label,
  menu_label,
  route_location,
  description,
  sort_order
)
values
  ('Warehouse', 'Pick Zone', '/warehouse/pick-zone', 'Pick-face slot assignment and replenishment', 115),
  ('Warehouse', 'Bulk Zone', '/warehouse/bulk-zone', 'Overflow storage tracking and slot balancing', 118)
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
select
  wr.id,
  am.route_location,
  true,
  wr.created_by
from public."WarehouseRoles" wr
join public."AppMenus" am
  on am.route_location in ('/warehouse/pick-zone', '/warehouse/bulk-zone')
where wr.role_key = 'admin'
on conflict (warehouse_role_id, route_location) do update
set can_access = true;
