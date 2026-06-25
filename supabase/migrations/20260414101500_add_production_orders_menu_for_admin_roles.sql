insert into public."AppMenus" (
  module_label,
  menu_label,
  route_location,
  description,
  sort_order
)
values (
  'Production',
  'PO (Production Order)',
  '/production/orders',
  'Create production orders and define release lines',
  65
)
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
  '/production/orders',
  true,
  wr.created_by
from public."WarehouseRoles" wr
where wr.role_key = 'admin'
on conflict (warehouse_role_id, route_location) do update
set can_access = true;
