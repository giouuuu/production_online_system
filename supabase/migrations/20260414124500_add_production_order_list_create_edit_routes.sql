insert into public."AppMenus" (
  module_label,
  menu_label,
  route_location,
  description,
  sort_order
)
values
  (
    'Production',
    'PO List',
    '/production/orders',
    'View, create, and manage production orders',
    65
  ),
  (
    'Production',
    'PO Create',
    '/production/orders/create',
    'Create a new production order from the production order queue',
    66
  ),
  (
    'Production',
    'PO Edit',
    '/production/orders/edit',
    'Open an existing production order and update its header or lines',
    67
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
  menu_route.route_location,
  true,
  wr.created_by
from public."WarehouseRoles" wr
cross join (
  values
    ('/production/orders'),
    ('/production/orders/create'),
    ('/production/orders/edit')
) as menu_route(route_location)
where wr.role_key = 'admin'
on conflict (warehouse_role_id, route_location) do update
set can_access = true;
