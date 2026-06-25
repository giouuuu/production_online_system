create table if not exists public."AppMenus" (
  id uuid primary key default gen_random_uuid(),
  module_label text not null,
  menu_label text not null,
  route_location text not null unique,
  description text not null,
  sort_order integer not null default 0,
  created_at timestamp with time zone not null default now()
);

alter table public."AppMenus" enable row level security;

create policy "Authenticated users can view app menus"
on public."AppMenus"
for select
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
  ('Analytics', 'Overview', '/analytics/overview', 'Realtime operational picture', 10),
  ('Analytics', 'Line Performance', '/analytics/line-performance', 'Throughput, bottlenecks, and shift pressure', 20),
  ('Analytics', 'Stock Pulse', '/analytics/stock-pulse', 'Inventory and dispatch readiness lens', 30),
  ('Production', 'Dashboard', '/production/dashboard', 'Production summary and stage health', 40),
  ('Production', 'Stage Monitor', '/production/stage-monitor', 'Scan-first progression control', 50),
  ('Production', 'QC Alerts', '/production/qc-alerts', 'Reject pressure and exception review', 60),
  ('Production', 'PO (Production Order)', '/production/orders', 'Create production orders and define release lines', 65),
  ('Inventory', 'Dashboard', '/inventory/dashboard', 'Inventory integrity snapshot', 70),
  ('Inventory', 'SKU Locations', '/inventory/sku-locations', 'Location discipline and slot posture', 80),
  ('Inventory', 'Movements', '/inventory/movements', 'Inbound, transfer, and outbound scan logs', 90),
  ('Warehouse', 'Dashboard', '/warehouse/dashboard', 'Warehouse posture and zone telemetry', 100),
  ('Warehouse', 'Open Bins', '/warehouse/open-bins', 'Low-volume storage assignments', 110),
  ('Warehouse', 'Dispatch Zones', '/warehouse/dispatch-zones', 'Outbound staging and validation areas', 120),
  ('Fulfillment', 'Dashboard', '/fulfillment/dashboard', 'Outbound fulfillment summary', 130),
  ('Fulfillment', 'Pick Waves', '/fulfillment/pick-waves', 'Wave execution and pick completion', 140),
  ('Fulfillment', 'Dispatch Gates', '/fulfillment/dispatch-gates', 'Hard-gate validation before shipment', 150),
  ('Stain', 'Stain Dashboard', '/stain/dashboard', 'Stain backlog and rework posture', 160),
  ('Stain', 'Stain Entries', '/stain/entries', 'Flagged shirts and item-level intake', 170),
  ('Stain', 'Re-QC Queue', '/stain/re-qc-queue', 'Clearance queue before packing', 180),
  ('Admin', 'Roles', '/auth/access-roles', 'Role matrix, access scope, and approval review', 190),
  ('Admin', 'Users', '/auth/login', 'User access, membership, and account management', 200),
  ('Admin', 'Admin Dashboard', '/auth/dashboard', 'Administrative overview and access posture', 210)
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
cross join public."AppMenus" am
where wr.role_key = 'admin'
on conflict (warehouse_role_id, route_location) do update
set can_access = true;
