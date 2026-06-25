delete from public."WarehouseRoleMenuAccess"
where route_location = '/production/stage-monitor';

delete from public."AppMenus"
where route_location = '/production/stage-monitor';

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
    'Cutting',
    '/production/cutting',
    'Track cut bundles and release readiness',
    50
  ),
  (
    'Production',
    'Sewing',
    '/production/sewing',
    'Monitor sewing output and line balance',
    55
  ),
  (
    'Production',
    'Embroidery',
    '/production/embroidery',
    'Control embroidery queue and approvals',
    60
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
    ('/production/cutting'),
    ('/production/sewing'),
    ('/production/embroidery')
) as menu_route(route_location)
where wr.role_key = 'admin'
on conflict (warehouse_role_id, route_location) do update
set can_access = true;
