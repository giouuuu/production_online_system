import 'package:production_inventory_system/core/rbac/admin_route_access_dto.dart';
import 'package:production_inventory_system/core/rbac/route_access.dart';
import 'package:production_inventory_system/core/rbac/sidebar_route_catalog.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef RpcInvoker =
    Future<dynamic> Function(String fn, {Map<String, dynamic>? params});

class RouteAccessService {
  RouteAccessService({
    SupabaseClient? supabaseClient,
    RpcInvoker? rpcInvoker,
    User? Function()? currentUserProvider,
    AppSessionController? sessionController,
  }) : assert(
         supabaseClient != null ||
             (rpcInvoker != null && currentUserProvider != null),
         'Provide either supabaseClient or both rpcInvoker and currentUserProvider.',
       ),
       _rpcInvoker = rpcInvoker ?? supabaseClient!.rpc,
       _currentUserProvider =
           currentUserProvider ?? (() => supabaseClient!.auth.currentUser),
       _sessionController = sessionController;

  final RpcInvoker _rpcInvoker;
  final User? Function() _currentUserProvider;
  final AppSessionController? _sessionController;
  final Map<String, Map<String, AdminRouteAccessDto>> _routeAccessCache =
      <String, Map<String, AdminRouteAccessDto>>{};

  static const String productionOrdersRoute = '/production/orders';
  static const String _adminGetRouteAccessRpc = 'admin_get_route_access';

  Future<RouteAccess> getAccess({
    required String route,
    required String? warehouseId,
  }) async {
    final AdminRouteAccessDto access = await getRouteAccess(
      routeLocation: route,
      warehouseId: warehouseId,
    );

    return RouteAccess(
      canView: access.canView,
      canCreate: access.canCreate,
      canUpdate: access.canUpdate,
      canDelete: access.canDelete,
    );
  }

  Future<AdminRouteAccessDto> getRouteAccess({
    required String routeLocation,
    String? warehouseId,
    String? requiredActionPermissionKey,
  }) async {
    final User? user = _currentUserProvider();
    final String normalizedRouteLocation = routeLocation.trim();
    final String effectiveRouteLocation = _legacyCompatibleRouteLocation(
      normalizedRouteLocation,
    );
    final AdminRouteAccessDto? sessionAccess = _cachedSessionAccess(
      routeLocation: effectiveRouteLocation,
    );
    if (normalizedRouteLocation.isEmpty) {
      return const AdminRouteAccessDto.none();
    }

    final String normalizedWarehouseId = (warehouseId ?? '').trim();
    final String normalizedPermissionKey = (requiredActionPermissionKey ?? '')
        .trim();

    if (user == null) {
      return sessionAccess ?? const AdminRouteAccessDto.none();
    }

    final AppSessionController? session = _sessionController;
    if (session?.isOfflineMode == true && sessionAccess != null) {
      return sessionAccess;
    }

    final String cacheKey = _cacheKeyFor(
      userId: user.id,
      warehouseId: normalizedWarehouseId,
    );
    final String routeCacheKey = _routeCacheKey(
      route: effectiveRouteLocation,
      permissionKey: normalizedPermissionKey,
    );
    final Map<String, AdminRouteAccessDto> scopedCache = _routeAccessCache
        .putIfAbsent(cacheKey, () => <String, AdminRouteAccessDto>{});
    final AdminRouteAccessDto? cached = scopedCache[routeCacheKey];
    if (cached != null) {
      return cached;
    }

    try {
      final dynamic payload = await _rpcInvoker(
        _adminGetRouteAccessRpc,
        params: <String, dynamic>{
          'p_route_location': effectiveRouteLocation,
          'p_warehouse_id': normalizedWarehouseId.isEmpty
              ? null
              : normalizedWarehouseId,
          'p_required_action_permission_key': normalizedPermissionKey.isEmpty
              ? null
              : normalizedPermissionKey,
        },
      );

      if (payload is! Map<String, dynamic>) {
        debugPrint(
          '[RouteAccessService] admin_get_route_access returned invalid payload type for route=$normalizedRouteLocation warehouseId=$warehouseId userId=${user.id}: ${payload.runtimeType}',
        );
        return const AdminRouteAccessDto.none();
      }

      final AdminRouteAccessDto access = _normalizeLegacyActionAccess(
        AdminRouteAccessDto.fromJson(payload),
      );
      scopedCache[routeCacheKey] = access;
      return access;
    } catch (error, stackTrace) {
      debugPrint(
        '[RouteAccessService] admin_get_route_access failed for route=$normalizedRouteLocation warehouseId=$warehouseId permissionKey=$requiredActionPermissionKey userId=${user.id}: $error',
      );
      debugPrint('[RouteAccessService] Stack trace:\n$stackTrace');
      _markSessionOfflineIfNetworkFailure(error);
      return sessionAccess ??
          _cachedSessionAccess(routeLocation: effectiveRouteLocation) ??
          const AdminRouteAccessDto.none();
    }
  }

  Future<Map<String, AdminRouteAccessDto>> resolveAllowedRouteAccess({
    required String? warehouseId,
    bool force = false,
  }) async {
    final User? user = _currentUserProvider();
    if (user == null) {
      return const <String, AdminRouteAccessDto>{};
    }

    final String normalizedWarehouseId = (warehouseId ?? '').trim();
    final String cacheKey = _cacheKeyFor(
      userId: user.id,
      warehouseId: normalizedWarehouseId,
    );
    if (force) {
      _routeAccessCache.remove(cacheKey);
    }

    final List<SidebarRouteAccessItem> sortedCatalog = <SidebarRouteAccessItem>[
      ...sidebarRouteCatalog,
    ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    const int batchSize = 8;
    final Map<String, AdminRouteAccessDto> result =
        <String, AdminRouteAccessDto>{};

    for (int start = 0; start < sortedCatalog.length; start += batchSize) {
      final int end = (start + batchSize > sortedCatalog.length)
          ? sortedCatalog.length
          : start + batchSize;
      final List<SidebarRouteAccessItem> batch = sortedCatalog.sublist(
        start,
        end,
      );

      final List<AdminRouteAccessDto> accessBatch = await Future.wait(
        batch.map(
          (SidebarRouteAccessItem item) => getRouteAccess(
            routeLocation: item.route,
            warehouseId: normalizedWarehouseId.isEmpty
                ? null
                : normalizedWarehouseId,
            requiredActionPermissionKey: item.requiredActionPermissionKey,
          ),
        ),
      );

      for (int i = 0; i < batch.length; i++) {
        result[batch[i].route] = accessBatch[i];
      }
    }

    return result;
  }

  void clearRouteAccessCache() {
    _routeAccessCache.clear();
  }

  Future<void> requireAccess({
    required String route,
    required String? warehouseId,
    required bool Function(RouteAccess access) allows,
    required String deniedMessage,
    String? requiredActionPermissionKey,
  }) async {
    final AdminRouteAccessDto rpcAccess = await getRouteAccess(
      routeLocation: route,
      warehouseId: warehouseId,
      requiredActionPermissionKey: requiredActionPermissionKey,
    );
    final RouteAccess access = RouteAccess(
      canView: rpcAccess.canView,
      canCreate: rpcAccess.canCreate,
      canUpdate: rpcAccess.canUpdate,
      canDelete: rpcAccess.canDelete,
    );
    if (!allows(access)) {
      throw RouteAccessDeniedException(deniedMessage);
    }
  }

  String _cacheKeyFor({required String userId, required String warehouseId}) =>
      '$userId|$warehouseId';

  String _routeCacheKey({
    required String route,
    required String permissionKey,
  }) => '$route|$permissionKey';

  String _legacyCompatibleRouteLocation(String routeLocation) {
    return switch (routeLocation) {
      '/production/dashboard' => '/production',
      '/warehouse/dashboard' => '/warehouse',
      '/warehouse/open-bins' => '/open-bins',
      '/warehouse/pick-zone' => '/pick-zone',
      '/warehouse/bulk-zone' => '/bulk-zone',
      '/warehouse/dispatch-zones' => '/dispatch-zones',
      _ => routeLocation,
    };
  }

  AdminRouteAccessDto? _cachedSessionAccess({required String routeLocation}) {
    final AppSessionController? session = _sessionController;
    if (session == null) {
      return null;
    }
    final AdminRouteAccessDto? cached =
        session.routeAccessByPath[routeLocation] ??
        session.routeAccessByPath[_legacyCompatibleRouteLocation(
          routeLocation,
        )];
    if (cached == null) {
      return null;
    }
    return _normalizeLegacyActionAccess(cached);
  }

  AdminRouteAccessDto _normalizeLegacyActionAccess(AdminRouteAccessDto access) {
    if (!access.canView) {
      return access;
    }

    // Temporary bridge: while action-specific permissions are being rolled out,
    // treat visible routes as action-enabled so old CRUD booleans do not block
    // users who already have route access.
    return AdminRouteAccessDto(
      canView: true,
      canCreate: true,
      canUpdate: true,
      canDelete: true,
    );
  }

  void _markSessionOfflineIfNetworkFailure(Object error) {
    final AppSessionController? session = _sessionController;
    if (session == null || session.isOfflineMode) {
      return;
    }
    final String message = error.toString().toLowerCase();
    final bool looksOffline =
        message.contains('failed host lookup') ||
        message.contains('socketexception') ||
        message.contains('authretryablefetchexception') ||
        message.contains('network') ||
        message.contains('connection');
    if (!looksOffline) {
      return;
    }
    session.setSessionStatus(
      accountId: session.activeAccountId ?? session.userProfile?.id ?? '',
      isOfflineMode: true,
      lastSyncAt: session.lastSyncAt,
    );
  }
}
