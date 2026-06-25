import 'package:production_inventory_system/app/config/app_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart';
import 'package:production_inventory_system/core/rbac/admin_route_access_dto.dart';
import 'package:production_inventory_system/core/rbac/route_access_service.dart';
import 'package:flutter/foundation.dart';
import 'package:production_inventory_system/features/auth/0_data/data_sources/auth_local_data_source.dart';
import 'package:production_inventory_system/features/auth/0_data/data_sources/auth_remote_data_source.dart';
import 'package:production_inventory_system/features/auth/0_data/models/app_notification_summary.dart';
import 'package:production_inventory_system/features/auth/0_data/models/auth_user_profile.dart';
import 'package:production_inventory_system/features/auth/0_data/models/offline_cached_account_summary.dart';
import 'package:production_inventory_system/features/auth/0_data/models/offline_session_snapshot.dart';
import 'package:production_inventory_system/features/auth/0_data/models/remembered_auth_credentials.dart';
import 'package:production_inventory_system/features/inventory/1_domain/services/inventory_enrollment_service.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_order_service.dart';
import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/app_menu_summary.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/invitable_user_summary.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_role_assignment_summary.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_role_menu_access.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_role_summary.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_user_summary.dart';
import 'package:production_inventory_system/features/warehouse/1_domain/services/warehouse_storage_service.dart';

class AuthPostLoginService {
  const AuthPostLoginService({
    required AuthLocalDataSource authLocalDataSource,
    required AuthRemoteDataSource authRemoteDataSource,
    required WarehouseRemoteDataSource warehouseRemoteDataSource,
    required AppSessionController sessionController,
    required RouteAccessService routeAccessService,
    required ProductionOrderService productionOrderService,
    required InventoryEnrollmentService inventoryEnrollmentService,
    required WarehouseStorageService warehouseStorageService,
  }) : _authLocalDataSource = authLocalDataSource,
       _authRemoteDataSource = authRemoteDataSource,
       _warehouseRemoteDataSource = warehouseRemoteDataSource,
       _sessionController = sessionController,
       _routeAccessService = routeAccessService,
       _productionOrderService = productionOrderService,
       _inventoryEnrollmentService = inventoryEnrollmentService,
       _warehouseStorageService = warehouseStorageService;

  final AuthLocalDataSource _authLocalDataSource;
  final AuthRemoteDataSource _authRemoteDataSource;
  final WarehouseRemoteDataSource _warehouseRemoteDataSource;
  final AppSessionController _sessionController;
  final RouteAccessService _routeAccessService;
  final ProductionOrderService _productionOrderService;
  final InventoryEnrollmentService _inventoryEnrollmentService;
  final WarehouseStorageService _warehouseStorageService;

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
    await _cacheCurrentSessionSnapshot();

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
        final bool restoredOffline = await _tryRestoreOfflineSession();
        if (!restoredOffline) {
          _sessionController.clear();
        }
        return;
      }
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
        await _cacheCurrentSessionSnapshot();
        return;
      }

      await fetchWarehouses();
      _sessionController.setInitialLocation(
        AppRoutePaths.authWarehouseSelection,
      );
      await _cacheCurrentSessionSnapshot();
    } catch (_) {
      final bool restoredOffline = await _tryRestoreOfflineSession();
      if (!restoredOffline) {
        _sessionController.clear();
      }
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
    await _cacheCurrentSessionSnapshot();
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
      _cacheCurrentSessionSnapshot();
      return warehouses;
    });
  }

  Future<List<OfflineCachedAccountSummary>> loadCachedAccounts() {
    return _authLocalDataSource.loadCachedAccounts();
  }

  Future<bool> tryRestoreOfflineSessionForCredentials({
    required String email,
    required String password,
  }) async {
    final CachedAccount? account = await _authLocalDataSource
        .loadCachedAccountByEmail(email);
    if (account == null) {
      return false;
    }

    final String? storedPassword = await _authLocalDataSource
        .loadStoredPasswordForAccount(account.accountId);
    if (storedPassword == null || storedPassword != password) {
      return false;
    }

    final OfflineSessionSnapshot? snapshot = await _authLocalDataSource
        .loadOfflineSessionSnapshot(account.accountId);
    if (snapshot == null) {
      return false;
    }

    _routeAccessService.clearRouteAccessCache();
    _applyOfflineSnapshot(snapshot);
    return true;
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

  Future<bool> hasPinForAccount(String accountId) {
    return _authLocalDataSource.hasPinForAccount(accountId);
  }

  Future<void> savePinForAccount({
    required String accountId,
    required String pin,
  }) {
    return _authLocalDataSource.saveAccountPin(accountId: accountId, pin: pin);
  }

  Future<bool> signInWithCachedAccountPin({
    required String accountId,
    required String pin,
  }) async {
    final bool isPinValid = await _authLocalDataSource.verifyAccountPin(
      accountId: accountId,
      pin: pin,
    );
    if (!isPinValid) {
      throw StateError('Invalid PIN for the selected account.');
    }

    final OfflineSessionSnapshot? snapshot = await _authLocalDataSource
        .loadOfflineSessionSnapshot(accountId);
    if (snapshot == null) {
      throw StateError('No offline snapshot is available for this account.');
    }

    final String? email = snapshot.userProfile.email?.trim();
    final String? password = await _authLocalDataSource
        .loadStoredPasswordForAccount(accountId);

    if (email != null &&
        email.isNotEmpty &&
        password != null &&
        password.isNotEmpty) {
      try {
        await _authRemoteDataSource.signInWithPassword(
          email: email,
          password: password,
        );
        await resolveNextRouteAfterAuth();
        return false;
      } catch (_) {
        // Fall through to offline restore when internet or auth is unavailable.
      }
    }

    _routeAccessService.clearRouteAccessCache();
    _applyOfflineSnapshot(snapshot);
    return true;
  }

  Future<void> restoreOfflineAccount({required String accountId}) async {
    final OfflineSessionSnapshot? snapshot = await _authLocalDataSource
        .loadOfflineSessionSnapshot(accountId);
    if (snapshot == null) {
      throw StateError('No offline snapshot is available for this account.');
    }
    _routeAccessService.clearRouteAccessCache();
    _applyOfflineSnapshot(snapshot);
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
      await _cacheCurrentSessionSnapshot();
      debugPrint(
        '[AuthPostLoginService] Auto sync disabled for warehouse selection '
        'warehouseId=${warehouse.id}. Using local cache until manual sync.',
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
    if (_sessionController.isOfflineMode) {
      return _sessionController.allowedRouteLocations;
    }

    Map<String, AdminRouteAccessDto> accessByRoute;
    try {
      accessByRoute = await _routeAccessService.resolveAllowedRouteAccess(
        warehouseId: effectiveWarehouseId,
        force: force,
      );
    } catch (error) {
      if (_looksLikeOfflineFailure(error)) {
        _sessionController.setSessionStatus(
          accountId:
              _sessionController.activeAccountId ??
              _sessionController.userProfile?.id ??
              '',
          isOfflineMode: true,
          lastSyncAt: _sessionController.lastSyncAt,
        );
        return _sessionController.allowedRouteLocations;
      }
      rethrow;
    }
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
    await _cacheCurrentSessionSnapshot();
    return allowedRoutes;
  }

  bool _looksLikeOfflineFailure(Object error) {
    final String message = error.toString().toLowerCase();
    return message.contains('failed host lookup') ||
        message.contains('socketexception') ||
        message.contains('authretryablefetchexception') ||
        message.contains('network') ||
        message.contains('connection');
  }

  Future<bool> _tryRestoreOfflineSession() async {
    final OfflineSessionSnapshot? snapshot = await _authLocalDataSource
        .loadLatestOfflineSessionSnapshot();
    if (snapshot == null) {
      return false;
    }
    _routeAccessService.clearRouteAccessCache();
    _applyOfflineSnapshot(snapshot);
    return true;
  }

  void _applyOfflineSnapshot(OfflineSessionSnapshot snapshot) {
    _sessionController.setUserProfile(snapshot.userProfile);
    _sessionController.setAvailableWarehouses(snapshot.availableWarehouses);
    _sessionController.setRouteAccessByPath(snapshot.routeAccessByPath);
    _sessionController.setAllowedRouteLocations(snapshot.allowedRouteLocations);
    _sessionController.setSessionStatus(
      accountId: snapshot.accountId,
      isOfflineMode: true,
      lastSyncAt: snapshot.lastSyncedAt,
    );
    if (snapshot.selectedWarehouse != null) {
      _sessionController.setSelectedWarehouse(snapshot.selectedWarehouse!);
      _sessionController.setInitialLocation(
        AppRouter.resolveAccessibleShellLocation(
          snapshot.allowedRouteLocations,
          fallback: AppRoutePaths.authWarehouseSelection,
        ),
      );
    } else {
      _sessionController.clearSelectedWarehouse();
      _sessionController.setInitialLocation(
        AppRoutePaths.authWarehouseSelection,
      );
    }
    if (!snapshot.userProfile.hasRequiredName) {
      _sessionController.setInitialLocation(AppRoutePaths.authCompleteProfile);
    }
  }

  Future<void> _cacheCurrentSessionSnapshot({DateTime? lastSyncedAt}) async {
    final AuthUserProfile? userProfile = _sessionController.userProfile;
    if (userProfile == null) {
      return;
    }

    await _authLocalDataSource.cacheOfflineSessionSnapshot(
      userProfile: userProfile,
      availableWarehouses: _sessionController.availableWarehouses,
      selectedWarehouse: _sessionController.selectedWarehouse,
      routeAccessByPath: _sessionController.routeAccessByPath,
      lastSyncedAt: lastSyncedAt ?? _sessionController.lastSyncAt,
    );
  }
}
