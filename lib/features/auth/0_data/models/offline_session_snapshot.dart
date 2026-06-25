import 'package:production_inventory_system/core/rbac/admin_route_access_dto.dart';
import 'package:production_inventory_system/features/auth/0_data/models/auth_user_profile.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

class OfflineSessionSnapshot {
  const OfflineSessionSnapshot({
    required this.accountId,
    required this.userProfile,
    required this.availableWarehouses,
    required this.selectedWarehouse,
    required this.allowedRouteLocations,
    required this.routeAccessByPath,
    required this.lastSyncedAt,
  });

  final String accountId;
  final AuthUserProfile userProfile;
  final List<WarehouseSummary> availableWarehouses;
  final WarehouseSummary? selectedWarehouse;
  final Set<String> allowedRouteLocations;
  final Map<String, AdminRouteAccessDto> routeAccessByPath;
  final DateTime? lastSyncedAt;
}
