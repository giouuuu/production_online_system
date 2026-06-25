class SidebarRouteAccessItem {
  const SidebarRouteAccessItem({
    required this.route,
    required this.label,
    required this.moduleLabel,
    required this.sortOrder,
    this.requiredActionPermissionKey,
  });

  final String route;
  final String label;
  final String moduleLabel;
  final int sortOrder;
  final String? requiredActionPermissionKey;
}

const List<SidebarRouteAccessItem> sidebarRouteCatalog =
    <SidebarRouteAccessItem>[
      SidebarRouteAccessItem(
        route: '/production/dashboard',
        label: 'Dashboard',
        moduleLabel: 'Production',
        sortOrder: 10,
      ),
      SidebarRouteAccessItem(
        route: '/production/cutting',
        label: 'Cutting',
        moduleLabel: 'Production',
        sortOrder: 20,
      ),
      SidebarRouteAccessItem(
        route: '/production/sewing',
        label: 'Sewing',
        moduleLabel: 'Production',
        sortOrder: 30,
      ),
      SidebarRouteAccessItem(
        route: '/production/embroidery',
        label: 'Embroidery',
        moduleLabel: 'Production',
        sortOrder: 40,
      ),
      SidebarRouteAccessItem(
        route: '/production/qc-alerts',
        label: 'QC Alerts',
        moduleLabel: 'Production',
        sortOrder: 50,
      ),
      SidebarRouteAccessItem(
        route: '/production/packing',
        label: 'Packing',
        moduleLabel: 'Production',
        sortOrder: 60,
      ),
      SidebarRouteAccessItem(
        route: '/production/stain',
        label: 'Stain',
        moduleLabel: 'Production',
        sortOrder: 70,
      ),
      SidebarRouteAccessItem(
        route: '/production/rejected',
        label: 'Rejected',
        moduleLabel: 'Production',
        sortOrder: 80,
      ),
      SidebarRouteAccessItem(
        route: '/production/orders',
        label: 'Orders',
        moduleLabel: 'Production',
        sortOrder: 90,
      ),
      SidebarRouteAccessItem(
        route: '/inventory/dashboard',
        label: 'Dashboard',
        moduleLabel: 'Inventory',
        sortOrder: 110,
      ),
      SidebarRouteAccessItem(
        route: '/inventory/sku-locations',
        label: 'SKU Locations',
        moduleLabel: 'Inventory',
        sortOrder: 120,
      ),
      SidebarRouteAccessItem(
        route: '/inventory/transfers',
        label: 'Transfers',
        moduleLabel: 'Inventory',
        sortOrder: 130,
      ),
      SidebarRouteAccessItem(
        route: '/inventory/movements',
        label: 'Movements',
        moduleLabel: 'Inventory',
        sortOrder: 140,
      ),
      SidebarRouteAccessItem(
        route: '/warehouse/dashboard',
        label: 'Dashboard',
        moduleLabel: 'Warehouse',
        sortOrder: 210,
      ),
      SidebarRouteAccessItem(
        route: '/warehouse/open-bins',
        label: 'Open Bins',
        moduleLabel: 'Warehouse',
        sortOrder: 220,
      ),
      SidebarRouteAccessItem(
        route: '/warehouse/pick-zone',
        label: 'Pick Zone',
        moduleLabel: 'Warehouse',
        sortOrder: 230,
      ),
      SidebarRouteAccessItem(
        route: '/warehouse/bulk-zone',
        label: 'Bulk Zone',
        moduleLabel: 'Warehouse',
        sortOrder: 240,
      ),
      SidebarRouteAccessItem(
        route: '/auth/access-roles',
        label: 'Roles',
        moduleLabel: 'Admin',
        sortOrder: 310,
        requiredActionPermissionKey: 'admin.roles.manage',
      ),
      SidebarRouteAccessItem(
        route: '/auth/login',
        label: 'Users',
        moduleLabel: 'Admin',
        sortOrder: 320,
        requiredActionPermissionKey: 'admin.users.assign_roles',
      ),
      SidebarRouteAccessItem(
        route: '/auth/dashboard',
        label: 'Admin Dashboard',
        moduleLabel: 'Admin',
        sortOrder: 330,
      ),
    ];
