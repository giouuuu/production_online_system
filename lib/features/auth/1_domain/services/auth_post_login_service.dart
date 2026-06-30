import 'package:production_system_online/app/config/app_router.dart';
import 'package:production_system_online/app/state/app_session_controller.dart';
import 'package:production_system_online/core/rbac/admin_route_access_dto.dart';
import 'package:production_system_online/core/rbac/route_access_service.dart';
import 'package:flutter/foundation.dart';
import 'package:production_system_online/features/auth/0_data/data_sources/auth_local_data_source.dart';
import 'package:production_system_online/features/auth/0_data/data_sources/auth_remote_data_source.dart';
import 'package:production_system_online/features/auth/0_data/models/app_notification_summary.dart';
import 'package:production_system_online/features/auth/0_data/models/auth_user_profile.dart';
import 'package:production_system_online/features/auth/0_data/models/remembered_auth_credentials.dart';
import 'package:production_system_online/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart';
import 'package:production_system_online/features/warehouse/0_data/models/app_menu_summary.dart';
import 'package:production_system_online/features/warehouse/0_data/models/invitable_user_summary.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_role_assignment_summary.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_role_menu_access.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_role_summary.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_summary.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_user_summary.dart';
class AuthPostLoginService {
  const AuthPostLoginService({
    required AuthLocalDataSource authLocalDataSource,
    required AuthRemoteDataSource authRemoteDataSource,
    required WarehouseRemoteDataSource warehouseRemoteDataSource,
    required AppSessionController sessionController,
    required RouteAccessService routeAccessService,
  }) : _authLocalDataSource = authLocalDataSource,
       _authRemoteDataSource = authRemoteDataSource,
       _warehouseRemoteDataSource = warehouseRemoteDataSource,
       _sessionController = sessionController,
       _routeAccessService = routeAccessService;

  final AuthLocalDataSource _authLocalDataSource;
  final AuthRemoteDataSource _authRemoteDataSource;
  final WarehouseRemoteDataSource _warehouseRemoteDataSource;
  final AppSessionController _sessionController;
  final RouteAccessService _routeAccessService;

  bool get hasActiveSession => _authRemoteDataSource.hasActiveSession;
  String? get currentAuthenticatedAccountId =>
      _authRemoteDataSource.currentUserId;

  Future<String> resolveNextRouteAfterAuth() async {
    final AuthUserProfile profile = await _authRemoteDataSource
        .getOrCreateCurrentUserProfile();
    _sessionController.setUserProfile(profile);
    _sessionController.setSessionStatus(
      accountId: profile.id,
      isOfflineMode: false,
      lastSyncAt: DateTime.now(),
    );
    _sessionController.clearSelectedWarehouse();

    if (!profile.hasRequiredName) {
      _sessionController.setInitialLocation(AppRoutePaths.authCompleteProfile);
      return AppRoutePaths.authCompleteProfile;
    }

    _sessionController.setInitialLocation(AppRoutePaths.authWarehouseSelection);
    return AppRoutePaths.authWarehouseSelection;
  }

  Future<void> restoreSession() async {
    if (!_authRemoteDataSource.hasActiveSession) {
      final bool restored = await _tryRestoreRememberedSession();
      if (!restored) {
        _sessionController.clear();
      }
      return;
    }

    try {
      final AuthUserProfile profile = await _authRemoteDataSource
          .getOrCreateCurrentUserProfile();
      _sessionController.setUserProfile(profile);
      _sessionController.setSessionStatus(
        accountId: profile.id,
        isOfflineMode: false,
        lastSyncAt: DateTime.now(),
      );

      if (!profile.hasRequiredName) {
        _sessionController.setInitialLocation(
          AppRoutePaths.authCompleteProfile,
        );
        return;
      }

      await fetchWarehouses();
      _sessionController.setInitialLocation(
        AppRoutePaths.authWarehouseSelection,
      );
    } catch (_) {
      _sessionController.clear();
    }
  }

  Future<bool> _tryRestoreRememberedSession() async {
    final RememberedAuthCredentials? rememberedCredentials =
        await _authLocalDataSource.loadRememberedCredentials();

    if (rememberedCredentials == null ||
        rememberedCredentials.email.trim().isEmpty ||
        rememberedCredentials.password.isEmpty) {
      return false;
    }

    try {
      await _authRemoteDataSource.signInWithPassword(
        email: rememberedCredentials.email.trim(),
        password: rememberedCredentials.password,
      );
      return _authRemoteDataSource.hasActiveSession;
    } catch (_) {
      await _authLocalDataSource.clearRememberedCredentials();
      return false;
    }
  }

  Future<AuthUserProfile> completeProfile({
    required String firstName,
    required String? middleName,
    required String lastName,
  }) async {
    final AuthUserProfile profile = await _authRemoteDataSource
        .updateCurrentUserName(
          firstName: firstName,
          middleName: middleName,
          lastName: lastName,
        );
    _sessionController.setUserProfile(profile);
    _sessionController.setSessionStatus(
      accountId: profile.id,
      isOfflineMode: false,
      lastSyncAt: DateTime.now(),
    );
    _sessionController.setInitialLocation(AppRoutePaths.authWarehouseSelection);
    return profile;
  }

  Future<List<WarehouseSummary>> fetchWarehouses() {
    return _warehouseRemoteDataSource.fetchWarehouses().then((
      List<WarehouseSummary> warehouses,
    ) {
      _sessionController.setAvailableWarehouses(warehouses);
      _sessionController.setSessionStatus(
        accountId:
            _sessionController.activeAccountId ??
            _sessionController.userProfile?.id ??
            '',
        isOfflineMode: false,
        lastSyncAt: DateTime.now(),
      );
      return warehouses;
    });
  }

  Future<void> cachePasswordForCurrentSession({
    required String email,
    required String password,
  }) async {
    final AuthUserProfile profile = await _authRemoteDataSource
        .getOrCreateCurrentUserProfile();
    await _authLocalDataSource.saveRememberedCredentials(
      accountId: profile.id,
      email: email,
      password: password,
    );
  }

  Future<String?> tryEnterAssignedWarehouse() async {
    final List<WarehouseSummary> warehouses = await fetchWarehouses();
    final List<WarehouseSummary> activeWarehouses = warehouses
        .where(
          (WarehouseSummary warehouse) =>
              warehouse.isActive && warehouse.canEnter,
        )
        .toList();

    if (activeWarehouses.isEmpty) {
      _sessionController.clearSelectedWarehouse();
      _sessionController.setInitialLocation(
        AppRoutePaths.authWarehouseSelection,
      );
      return null;
    }

    await selectWarehouse(activeWarehouses.first);
    final String nextLocation = AppRouter.resolveAccessibleShellLocation(
      _sessionController.allowedRouteLocations,
    );
    _sessionController.setInitialLocation(nextLocation);
    return nextLocation;
  }

  Future<WarehouseSummary> createWarehouse({
    required String code,
    required String name,
  }) async {
    final WarehouseSummary warehouse = await _warehouseRemoteDataSource
        .createWarehouse(code: code, name: name);
    _sessionController.setAvailableWarehouses(<WarehouseSummary>[
      ..._sessionController.availableWarehouses,
      warehouse,
    ]);
    return warehouse;
  }

  Future<List<WarehouseRoleSummary>> fetchWarehouseRoles({
    required String warehouseId,
  }) {
    return _warehouseRemoteDataSource.fetchWarehouseRoles(
      warehouseId: warehouseId,
    );
  }

  Future<WarehouseRoleSummary> fetchWarehouseRoleById({
    required String roleId,
  }) {
    return _warehouseRemoteDataSource.fetchWarehouseRoleById(roleId: roleId);
  }

  Future<List<WarehouseRoleAssignmentSummary>> fetchWarehouseRoleAssignments({
    required String roleId,
  }) {
    return _warehouseRemoteDataSource.fetchWarehouseRoleAssignments(
      roleId: roleId,
    );
  }

  Future<List<WarehouseRoleMenuAccess>> fetchWarehouseRoleMenuAccess({
    required String roleId,
  }) {
    return _warehouseRemoteDataSource.fetchWarehouseRoleMenuAccess(
      roleId: roleId,
    );
  }

  Future<List<AppMenuSummary>> fetchAppMenus() {
    return _warehouseRemoteDataSource.fetchAppMenus();
  }

  Future<void> setWarehouseRoleMenuAccess({
    required String roleId,
    required String routeLocation,
    required bool canAccess,
  }) {
    return _warehouseRemoteDataSource.setWarehouseRoleMenuAccess(
      roleId: roleId,
      routeLocation: routeLocation,
      canAccess: canAccess,
    );
  }

  Future<WarehouseRoleSummary> createWarehouseRole({
    required String warehouseId,
    required String name,
    required String? description,
  }) {
    return _warehouseRemoteDataSource.createWarehouseRole(
      warehouseId: warehouseId,
      name: name,
      description: description,
    );
  }

  Future<List<WarehouseUserSummary>> fetchWarehouseUsers({
    required String warehouseId,
  }) {
    return _warehouseRemoteDataSource.fetchWarehouseUsers(
      warehouseId: warehouseId,
    );
  }

  Future<List<AppNotificationSummary>> fetchNotifications() {
    return _warehouseRemoteDataSource.fetchNotifications();
  }

  Future<void> acceptWarehouseInvite({required String notificationId}) async {
    await _warehouseRemoteDataSource.acceptWarehouseInvite(
      notificationId: notificationId,
    );
    await fetchWarehouses();
  }

  Future<void> declineWarehouseInvite({required String notificationId}) async {
    await _warehouseRemoteDataSource.declineWarehouseInvite(
      notificationId: notificationId,
    );
    await fetchWarehouses();
    if (_sessionController.selectedWarehouse?.isInvited ?? false) {
      _sessionController.clearSelectedWarehouse();
      _sessionController.setInitialLocation(
        AppRoutePaths.authWarehouseSelection,
      );
    }
  }

  Future<List<InvitableUserSummary>> findInvitableUsersByEmail({
    required String warehouseId,
    required String query,
  }) {
    return _warehouseRemoteDataSource.findInvitableUsersByEmail(
      warehouseId: warehouseId,
      query: query,
    );
  }

  Future<void> inviteUserToWarehouse({
    required String warehouseId,
    required String targetUserId,
    required String warehouseRoleId,
    required String message,
  }) {
    return _warehouseRemoteDataSource.inviteUserToWarehouse(
      warehouseId: warehouseId,
      targetUserId: targetUserId,
      warehouseRoleId: warehouseRoleId,
      message: message,
    );
  }

  Future<void> setWarehouseUserRoles({
    required String warehouseId,
    required String targetUserId,
    required List<String> warehouseRoleIds,
  }) {
    return _warehouseRemoteDataSource.setWarehouseUserRoles(
      warehouseId: warehouseId,
      targetUserId: targetUserId,
      warehouseRoleIds: warehouseRoleIds,
    );
  }

  Future<void> selectWarehouse(WarehouseSummary warehouse) async {
    final bool wasShowingOverlay = _sessionController.isSwitchingWarehouse;
    final String previousOverlayLabel =
        _sessionController.switchingWarehouseLabel;
    if (!wasShowingOverlay) {
      _sessionController.setSwitchingWarehouseLabel(
        'Preparing warehouse access...',
      );
      _sessionController.setIsSwitchingWarehouse(true);
    }

    final String? deviceAssignedWarehouseId =
        _sessionController.deviceAssignedWarehouseId;
    try {
      if (deviceAssignedWarehouseId != null &&
          deviceAssignedWarehouseId != warehouse.id) {
        throw StateError(
          'This device is assigned to a different warehouse. Switch is not allowed.',
        );
      }

      if (!warehouse.canEnter) {
        throw StateError(
          'Accept the warehouse invitation first before entering ${warehouse.name}.',
        );
      }

      _sessionController.setSwitchingWarehouseLabel(
        'Loading warehouse access...',
      );
      final Set<String> allowedRoutes = await refreshAllowedRoutes(
        warehouseId: warehouse.id,
        force: true,
      );

      _sessionController.setSelectedWarehouse(warehouse);
      _sessionController.setAllowedRouteLocations(allowedRoutes);
      _sessionController.setInitialLocation(
        AppRouter.resolveAccessibleShellLocation(allowedRoutes),
      );
      _sessionController.setSessionStatus(
        accountId:
            _sessionController.activeAccountId ??
            _sessionController.userProfile?.id ??
            '',
        isOfflineMode: false,
        lastSyncAt: DateTime.now(),
      );
    } finally {
      if (!wasShowingOverlay) {
        _sessionController.setIsSwitchingWarehouse(false);
      } else {
        _sessionController.setSwitchingWarehouseLabel(previousOverlayLabel);
      }
    }
  }

  Future<void> signOut() async {
    try {
      await _authRemoteDataSource.signOut();
    } catch (_) {
      debugPrint(
        '[AuthPostLoginService] Remote sign out failed. Clearing local session anyway.',
      );
    }
    _routeAccessService.clearRouteAccessCache();
    _sessionController.clear();
  }

  Future<Set<String>> refreshAllowedRoutes({
    String? warehouseId,
    bool force = false,
  }) async {
    final String effectiveWarehouseId =
        warehouseId ?? _sessionController.selectedWarehouse?.id ?? '';
    if (effectiveWarehouseId.trim().isEmpty) {
      _sessionController.setAllowedRouteLocations(<String>{});
      return <String>{};
    }

    final Map<String, AdminRouteAccessDto> accessByRoute =
        await _routeAccessService.resolveAllowedRouteAccess(
          warehouseId: effectiveWarehouseId,
          force: force,
        );
    if (kDebugMode) {
      final List<MapEntry<String, AdminRouteAccessDto>> sortedEntries =
          accessByRoute.entries.toList()..sort(
            (
              MapEntry<String, AdminRouteAccessDto> left,
              MapEntry<String, AdminRouteAccessDto> right,
            ) => left.key.compareTo(right.key),
          );
      for (final MapEntry<String, AdminRouteAccessDto> entry in sortedEntries) {
        final AdminRouteAccessDto access = entry.value;
        debugPrint(
          '[RouteAccess] ${entry.key} => view=${access.canView}, create=${access.canCreate}, update=${access.canUpdate}, delete=${access.canDelete}',
        );
      }
    }
    _sessionController.setRouteAccessByPath(accessByRoute);
    final Set<String> allowedRoutes = accessByRoute.entries
        .where(
          (MapEntry<String, AdminRouteAccessDto> entry) => entry.value.canView,
        )
        .map((MapEntry<String, AdminRouteAccessDto> entry) => entry.key)
        .toSet();
    if (kDebugMode) {
      final List<String> sortedAllowedRoutes = allowedRoutes.toList()..sort();
      debugPrint(
        '[RouteAccess] Allowed routes (${sortedAllowedRoutes.length}) for warehouse=$effectiveWarehouseId:',
      );
      for (final String route in sortedAllowedRoutes) {
        debugPrint('[RouteAccess]   $route');
      }
    }
    _sessionController.setAllowedRouteLocations(allowedRoutes);
    _sessionController.setSessionStatus(
      accountId:
          _sessionController.activeAccountId ??
          _sessionController.userProfile?.id ??
          '',
      isOfflineMode: false,
      lastSyncAt: DateTime.now(),
    );
    return allowedRoutes;
  }
}
