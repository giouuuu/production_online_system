import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/core/rbac/admin_route_access_dto.dart';
import 'package:production_inventory_system/app/widgets/dashboard_shell_scaffold.dart';
import 'package:production_inventory_system/core/rbac/route_access_service.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/auth/2_presentation/screens/auth_complete_profile_screen.dart';
import 'package:production_inventory_system/features/auth/2_presentation/screens/admin_roles_screen.dart';
import 'package:production_inventory_system/features/auth/2_presentation/screens/admin_users_screen.dart';
import 'package:production_inventory_system/features/auth/2_presentation/screens/auth_entry_screen.dart';
import 'package:production_inventory_system/features/auth/1_domain/services/auth_post_login_service.dart';
import 'package:production_inventory_system/features/auth/2_presentation/screens/auth_login_screen.dart';
import 'package:production_inventory_system/features/auth/2_presentation/screens/auth_warehouse_selection_screen.dart';
import 'package:production_inventory_system/features/transfer/2_presentation/screens/inventory_movements_screen.dart';
import 'package:production_inventory_system/features/transfer/2_presentation/screens/transfer_create_screen.dart';
import 'package:production_inventory_system/features/transfer/2_presentation/screens/transfer_detail_screen.dart';
import 'package:production_inventory_system/features/transfer/2_presentation/screens/transfer_list_screen.dart';
import 'package:production_inventory_system/features/production/2_presentation/screens/production_order_list_screen.dart';
import 'package:production_inventory_system/features/production/2_presentation/screens/production_order_create_screen.dart';
import 'package:production_inventory_system/features/production/2_presentation/screens/production_rejected_screen.dart';
import 'package:production_inventory_system/features/inventory/2_presentation/screens/inventory_workspace_screen.dart';
import 'package:production_inventory_system/features/production/2_presentation/screens/production_workspace_screen.dart';
import 'package:production_inventory_system/features/stain/2_presentation/screens/stain_workspace_screen.dart';
import 'package:production_inventory_system/features/warehouse/2_presentation/screens/warehouse_workspace_screen.dart';

final class AppRoutePaths {
  static const String entryLogin = '/';

  static const String productionDashboard = '/production/dashboard';
  static const String productionCutting = '/production/cutting';
  static const String productionSewing = '/production/sewing';
  static const String productionEmbroidery = '/production/embroidery';
  static const String productionPrinting = '/production/printing';
  static const String productionQcAlerts = '/production/qc-alerts';
  static const String productionPacking = '/production/packing';
  static const String productionStain = '/production/stain';
  static const String productionRejected = '/production/rejected';
  static const String productionOrders = '/production/orders';
  static const String productionOrdersCreate = '/production/orders/create';

  static const String inventoryDashboard = '/inventory/dashboard';
  static const String inventoryLocations = '/inventory/sku-locations';
  static const String inventoryTransfers = '/inventory/transfers';
  static const String inventoryTransfersCreate = '/inventory/transfers/new';
  static const String inventoryTransferDetail = '/inventory/transfers/:transferId';
  static const String inventoryMovements = '/inventory/movements';

  static const String warehouseDashboard = '/warehouse/dashboard';
  static const String warehouseOpenBins = '/warehouse/open-bins';
  static const String warehousePickZone = '/warehouse/pick-zone';
  static const String warehouseBulkZone = '/warehouse/bulk-zone';

  static const String authDashboard = '/auth/dashboard';
  static const String authLogin = '/auth/login';
  static const String authRoles = '/auth/access-roles';
  static const String authCompleteProfile = '/auth/complete-profile';
  static const String authWarehouseSelection = '/auth/warehouse-selection';
  static const String authForbidden = '/auth/forbidden';
}

class AppShellSubroute {
  const AppShellSubroute({
    required this.label,
    required this.description,
    required this.location,
    required this.builder,
  });

  final String label;
  final String description;
  final String location;
  final WidgetBuilder builder;
}

class AppShellModule {
  const AppShellModule({
    required this.label,
    required this.description,
    required this.icon,
    required this.defaultLocation,
    required this.subroutes,
  });

  final String label;
  final String description;
  final IconData icon;
  final String defaultLocation;
  final List<AppShellSubroute> subroutes;
}

final class AppRouter {
  static final List<AppShellModule> modules = <AppShellModule>[
    AppShellModule(
      label: 'Production',
      description: 'Line throughput, WIP, and stage control',
      icon: Icons.precision_manufacturing_rounded,
      defaultLocation: AppRoutePaths.productionOrders,
      subroutes: <AppShellSubroute>[
        AppShellSubroute(
          label: 'Dashboard',
          description: 'Production summary and stage health',
          location: AppRoutePaths.productionDashboard,
          builder: (_) =>
              const ProductionWorkspaceScreenProvider(viewKey: 'dashboard'),
        ),
        AppShellSubroute(
          label: 'Cutting',
          description: 'Track cut bundles and release readiness',
          location: AppRoutePaths.productionCutting,
          builder: (_) =>
              const ProductionWorkspaceScreenProvider(viewKey: 'cutting'),
        ),
        AppShellSubroute(
          label: 'Sewing',
          description: 'Monitor sewing output and line balance',
          location: AppRoutePaths.productionSewing,
          builder: (_) =>
              const ProductionWorkspaceScreenProvider(viewKey: 'sewing'),
        ),
        AppShellSubroute(
          label: 'Embroidery',
          description: 'Control embroidery queue and approvals',
          location: AppRoutePaths.productionEmbroidery,
          builder: (_) =>
              const ProductionWorkspaceScreenProvider(viewKey: 'embroidery'),
        ),
        AppShellSubroute(
          label: 'Printing',
          description: 'Track print queue and line activity',
          location: AppRoutePaths.productionPrinting,
          builder: (_) =>
              const ProductionWorkspaceScreenProvider(viewKey: 'printing'),
        ),
        AppShellSubroute(
          label: 'QC Alerts',
          description: 'Reject pressure and exception review',
          location: AppRoutePaths.productionQcAlerts,
          builder: (_) =>
              const ProductionWorkspaceScreenProvider(viewKey: 'qc-alerts'),
        ),
        AppShellSubroute(
          label: 'Packing',
          description: 'Track packing queue and shipment readiness',
          location: AppRoutePaths.productionPacking,
          builder: (_) =>
              const ProductionWorkspaceScreenProvider(viewKey: 'packing'),
        ),
        AppShellSubroute(
          label: 'Stain',
          description: 'Rework and re-QC flow monitoring',
          location: AppRoutePaths.productionStain,
          builder: (_) =>
              const StainWorkspaceScreenProvider(viewKey: 'dashboard'),
        ),
        AppShellSubroute(
          label: 'Rejected',
          description: '',
          location: AppRoutePaths.productionRejected,
          builder: (_) => const ProductionRejectedScreenProvider(),
        ),
        AppShellSubroute(
          label: 'Orders',
          description: 'View, create, and manage production orders',
          location: AppRoutePaths.productionOrders,
          builder: (_) => const ProductionOrderListScreenProvider(),
        ),
      ],
    ),
    AppShellModule(
      label: 'Inventory',
      description: 'SKU stock, locations, and movement health',
      icon: Icons.inventory_2_rounded,
      defaultLocation: AppRoutePaths.inventoryDashboard,
      subroutes: <AppShellSubroute>[
        AppShellSubroute(
          label: 'Dashboard',
          description: 'Inventory integrity snapshot',
          location: AppRoutePaths.inventoryDashboard,
          builder: (_) =>
              const InventoryWorkspaceScreenProvider(viewKey: 'dashboard'),
        ),
        AppShellSubroute(
          label: 'SKU Locations',
          description: 'Location discipline and slot posture',
          location: AppRoutePaths.inventoryLocations,
          builder: (_) =>
              const InventoryWorkspaceScreenProvider(viewKey: 'sku-locations'),
        ),
        AppShellSubroute(
          label: 'Transfers',
          description: 'Request, approve, and track internal transfers',
          location: AppRoutePaths.inventoryTransfers,
          builder: (_) => const TransferListScreenProvider(),
        ),
        AppShellSubroute(
          label: 'Movements',
          description: 'Review transfer in and transfer out history',
          location: AppRoutePaths.inventoryMovements,
          builder: (_) => const InventoryMovementsScreenProvider(),
        ),
      ],
    ),
    AppShellModule(
      label: 'Warehouse',
      description: 'Bins, bulk storage, and dispatch zones',
      icon: Icons.warehouse_rounded,
      defaultLocation: AppRoutePaths.warehouseDashboard,
      subroutes: <AppShellSubroute>[
        AppShellSubroute(
          label: 'Dashboard',
          description: 'Warehouse posture and zone telemetry',
          location: AppRoutePaths.warehouseDashboard,
          builder: (_) =>
              const WarehouseWorkspaceScreenProvider(viewKey: 'dashboard'),
        ),
        AppShellSubroute(
          label: 'Open Bins',
          description: 'Low-volume storage assignments',
          location: AppRoutePaths.warehouseOpenBins,
          builder: (_) =>
              const WarehouseWorkspaceScreenProvider(viewKey: 'open-bins'),
        ),
        AppShellSubroute(
          label: 'Pick Zone',
          description: 'Pick-face slot assignment and replenishment',
          location: AppRoutePaths.warehousePickZone,
          builder: (_) =>
              const WarehouseWorkspaceScreenProvider(viewKey: 'pick-zone'),
        ),
        AppShellSubroute(
          label: 'Bulk Zone',
          description: 'Overflow storage tracking and slot balancing',
          location: AppRoutePaths.warehouseBulkZone,
          builder: (_) =>
              const WarehouseWorkspaceScreenProvider(viewKey: 'bulk-zone'),
        ),
      ],
    ),
    AppShellModule(
      label: 'Admin',
      description: 'Roles, users, and administrative control',
      icon: Icons.admin_panel_settings_rounded,
      defaultLocation: AppRoutePaths.authRoles,
      subroutes: <AppShellSubroute>[
        AppShellSubroute(
          label: 'Roles',
          description: 'Role matrix, access scope, and approval review',
          location: AppRoutePaths.authRoles,
          builder: (BuildContext context) {
            final GoRouterState state = GoRouterState.of(context);
            return AdminRolesScreenProvider(
              roleId: state.uri.queryParameters['roleId'],
            );
          },
        ),
        AppShellSubroute(
          label: 'Users',
          description: 'User access, membership, and account management',
          location: AppRoutePaths.authLogin,
          builder: (_) => const AdminUsersScreenProvider(),
        ),
        AppShellSubroute(
          label: 'Admin Dashboard',
          description: 'Administrative overview and access posture',
          location: AppRoutePaths.authDashboard,
          builder: (_) =>
              const AuthLoginScreenProvider(viewKey: 'access-dashboard'),
        ),
      ],
    ),
  ];

  static final Set<String> shellRouteLocations = modules
      .expand(
        (AppShellModule module) =>
            module.subroutes.map((AppShellSubroute route) => route.location),
      )
      .toSet();

  static final Set<String> protectedRouteLocations = <String>{
    ...shellRouteLocations,
    AppRoutePaths.productionOrdersCreate,
    AppRoutePaths.inventoryTransfersCreate,
  };

  static final Set<String> adminRouteLocations = <String>{
    AppRoutePaths.authRoles,
    AppRoutePaths.authLogin,
    AppRoutePaths.authDashboard,
  };

  static List<AppShellModule> filterModulesByAllowedRoutes(
    Set<String> allowedRoutes,
  ) {
    if (allowedRoutes.isEmpty) {
      return modules;
    }

    return modules
        .map((AppShellModule module) {
          final List<AppShellSubroute> visibleSubroutes = module.subroutes
              .where(
                (AppShellSubroute route) =>
                    allowedRoutes.contains(route.location),
              )
              .toList();

          if (visibleSubroutes.isEmpty) {
            return null;
          }

          return AppShellModule(
            label: module.label,
            description: module.description,
            icon: module.icon,
            defaultLocation:
                visibleSubroutes.any(
                  (AppShellSubroute route) =>
                      route.location == module.defaultLocation,
                )
                ? module.defaultLocation
                : visibleSubroutes.first.location,
            subroutes: visibleSubroutes,
          );
        })
        .whereType<AppShellModule>()
        .toList();
  }

  static String resolveAccessibleShellLocation(
    Set<String> allowedRoutes, {
    String fallback = AppRoutePaths.authWarehouseSelection,
  }) {
    final List<AppShellModule> visibleModules = filterModulesByAllowedRoutes(
      allowedRoutes,
    );
    if (visibleModules.isNotEmpty) {
      return visibleModules.first.defaultLocation;
    }

    return fallback;
  }

  static String shellLocationFor(String location) {
    switch (location) {
      case AppRoutePaths.productionOrdersCreate:
        return AppRoutePaths.productionOrders;
      case AppRoutePaths.inventoryTransfersCreate:
      case AppRoutePaths.inventoryTransferDetail:
        return AppRoutePaths.inventoryTransfers;
      default:
        if (location.startsWith('${AppRoutePaths.inventoryTransfers}/')) {
          return AppRoutePaths.inventoryTransfers;
        }
        return location;
    }
  }

  static AppShellModule moduleForLocation(String location) {
    final String shellLocation = shellLocationFor(location);
    return modules.firstWhere(
      (AppShellModule module) => module.subroutes.any(
        (AppShellSubroute route) => route.location == shellLocation,
      ),
      orElse: () => modules.first,
    );
  }

  static AppShellSubroute subrouteForLocation(String location) {
    final AppShellModule module = moduleForLocation(location);
    final String shellLocation = shellLocationFor(location);
    return module.subroutes.firstWhere(
      (AppShellSubroute route) => route.location == shellLocation,
      orElse: () => module.subroutes.first,
    );
  }

  static GoRouter createRouter(
    AppSessionController sessionController,
  ) => GoRouter(
    initialLocation: sessionController.initialLocation,
    refreshListenable: sessionController,
    redirect: (BuildContext context, GoRouterState state) async {
      final String location = state.uri.path;
      final bool isEntryRoute = location == AppRoutePaths.entryLogin;
      final bool isProfileRoute = location == AppRoutePaths.authCompleteProfile;
      final bool isWarehouseRoute =
          location == AppRoutePaths.authWarehouseSelection;
      final bool isForbiddenRoute = location == AppRoutePaths.authForbidden;
      final bool isPublicAuthRoute = isEntryRoute || isProfileRoute;

      if (!sessionController.isAuthenticated) {
        return isPublicAuthRoute || isWarehouseRoute
            ? null
            : AppRoutePaths.entryLogin;
      }

      if (!sessionController.hasCompletedRequiredProfile) {
        return isProfileRoute ? null : AppRoutePaths.authCompleteProfile;
      }

      if (sessionController.selectedWarehouse == null) {
        return isWarehouseRoute ? null : AppRoutePaths.authWarehouseSelection;
      }

      final String? deviceAssignedWarehouseId =
          sessionController.deviceAssignedWarehouseId;
      if (deviceAssignedWarehouseId != null &&
          sessionController.selectedWarehouse!.id !=
              deviceAssignedWarehouseId) {
        sessionController.clearSelectedWarehouse();
        return AppRoutePaths.authWarehouseSelection;
      }

      if (isPublicAuthRoute) {
        return resolveAccessibleShellLocation(
          sessionController.allowedRouteLocations,
        );
      }

      if (isWarehouseRoute) {
        return sessionController.allowedRouteLocations.isEmpty
            ? AppRoutePaths.authForbidden
            : resolveAccessibleShellLocation(
                sessionController.allowedRouteLocations,
              );
      }

      if (isForbiddenRoute) {
        return null;
      }

      final bool isProtectedRoute = protectedRouteLocations.contains(location);
      final String permissionLocation = shellLocationFor(location);
      final bool isAdminRoute = adminRouteLocations.contains(
        permissionLocation,
      );
      if (isProtectedRoute && sessionController.allowedRouteLocations.isEmpty) {
        return AppRoutePaths.authForbidden;
      }

      if (isProtectedRoute && isAdminRoute) {
        final AdminRouteAccessDto? cachedAdminAccess =
            sessionController.routeAccessByPath[permissionLocation];
        if (cachedAdminAccess?.canView ?? false) {
          return null;
        }
        if (sessionController.isOfflineMode) {
          return sessionController.allowedRouteLocations.isEmpty
              ? AppRoutePaths.authForbidden
              : resolveAccessibleShellLocation(
                  sessionController.allowedRouteLocations,
                );
        }
        final String? warehouseId = sessionController.selectedWarehouse?.id;
        final bool canViewAdminRoute =
            (await getIt<RouteAccessService>().getRouteAccess(
              routeLocation: permissionLocation,
              warehouseId: warehouseId,
            )).canView;
        if (canViewAdminRoute) {
          return null;
        }
        return sessionController.allowedRouteLocations.isEmpty
            ? AppRoutePaths.authForbidden
            : resolveAccessibleShellLocation(
                sessionController.allowedRouteLocations,
              );
      } else if (isProtectedRoute &&
          !sessionController.allowedRouteLocations.contains(
            permissionLocation,
          )) {
        if (sessionController.isOfflineMode) {
          return sessionController.allowedRouteLocations.isEmpty
              ? AppRoutePaths.authForbidden
              : resolveAccessibleShellLocation(
                  sessionController.allowedRouteLocations,
                );
        }
        final Set<String> refreshedAllowedRoutes =
            await getIt<AuthPostLoginService>().refreshAllowedRoutes(
              force: true,
            );
        if (refreshedAllowedRoutes.contains(permissionLocation)) {
          return null;
        }
        return refreshedAllowedRoutes.isEmpty
            ? AppRoutePaths.authForbidden
            : resolveAccessibleShellLocation(refreshedAllowedRoutes);
      }

      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutePaths.entryLogin,
        builder: (BuildContext context, GoRouterState state) =>
            const AuthEntryScreenProvider(),
      ),
      GoRoute(
        path: AppRoutePaths.authCompleteProfile,
        builder: (BuildContext context, GoRouterState state) =>
            const AuthCompleteProfileScreenProvider(),
      ),
      GoRoute(
        path: AppRoutePaths.authWarehouseSelection,
        builder: (BuildContext context, GoRouterState state) =>
            const AuthWarehouseSelectionScreenProvider(),
      ),
      GoRoute(
        path: AppRoutePaths.authForbidden,
        builder: (BuildContext context, GoRouterState state) => const Scaffold(
          body: Center(
            child: Text(
              'No routes are available for your account in this warehouse.',
            ),
          ),
        ),
      ),
      ShellRoute(
        builder: (BuildContext context, GoRouterState state, Widget child) {
          return DashboardShellScaffold(
            currentLocation: state.uri.path,
            modules: filterModulesByAllowedRoutes(
              sessionController.allowedRouteLocations,
            ),
            child: child,
          );
        },
        routes:
            modules
                .expand(
                  (AppShellModule module) => module.subroutes.map(
                    (AppShellSubroute subroute) => GoRoute(
                      path: subroute.location,
                      builder: (BuildContext context, GoRouterState state) =>
                          subroute.builder(context),
                    ),
                  ),
                )
                .toList()
              ..addAll(<GoRoute>[
                GoRoute(
                  path: AppRoutePaths.productionOrdersCreate,
                  builder: (BuildContext context, GoRouterState state) =>
                      const ProductionOrderFormScreenProvider(),
                ),
                GoRoute(
                  path: AppRoutePaths.inventoryTransfersCreate,
                  builder: (BuildContext context, GoRouterState state) =>
                      const TransferCreateScreenProvider(),
                ),
                GoRoute(
                  path: AppRoutePaths.inventoryTransferDetail,
                  builder: (BuildContext context, GoRouterState state) =>
                      TransferDetailScreenProvider(
                        transferId: state.pathParameters['transferId'] ?? '',
                      ),
                ),
              ]),
      ),
    ],
  );
}
