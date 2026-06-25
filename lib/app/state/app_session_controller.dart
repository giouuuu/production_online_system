import 'package:flutter/widgets.dart';
import 'package:production_inventory_system/core/rbac/admin_route_access_dto.dart';
import 'package:production_inventory_system/features/auth/0_data/models/auth_user_profile.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

class AppSessionController extends ChangeNotifier {
  AuthUserProfile? _userProfile;
  WarehouseSummary? _selectedWarehouse;
  String? _deviceAssignedWarehouseId;
  String? _activeAccountId;
  List<WarehouseSummary> _availableWarehouses = const <WarehouseSummary>[];
  Set<String> _allowedRouteLocations = <String>{};
  Map<String, AdminRouteAccessDto> _routeAccessByPath =
      const <String, AdminRouteAccessDto>{};
  bool _isSwitchingWarehouse = false;
  String _switchingWarehouseLabel = 'Switching warehouse...';
  bool _isOfflineMode = false;
  String _initialLocation = '/';
  DateTime? _lastSyncAt;
  int _productionRefreshToken = 0;
  int _inventoryRefreshToken = 0;
  bool _isProductionSyncInProgress = false;
  int _pendingProductionSyncCount = 0;
  int _failedProductionSyncCount = 0;
  String? _productionSyncMessage;

  AuthUserProfile? get userProfile => _userProfile;
  WarehouseSummary? get selectedWarehouse => _selectedWarehouse;
  String? get deviceAssignedWarehouseId => _deviceAssignedWarehouseId;
  String? get activeAccountId => _activeAccountId;
  List<WarehouseSummary> get availableWarehouses => _availableWarehouses;
  Set<String> get allowedRouteLocations => _allowedRouteLocations;
  Map<String, AdminRouteAccessDto> get routeAccessByPath => _routeAccessByPath;
  bool get isSwitchingWarehouse => _isSwitchingWarehouse;
  String get switchingWarehouseLabel => _switchingWarehouseLabel;
  bool get isOfflineMode => _isOfflineMode;
  String get initialLocation => _initialLocation;
  DateTime? get lastSyncAt => _lastSyncAt;
  int get productionRefreshToken => _productionRefreshToken;
  int get inventoryRefreshToken => _inventoryRefreshToken;
  bool get isProductionSyncInProgress => _isProductionSyncInProgress;
  int get pendingProductionSyncCount => _pendingProductionSyncCount;
  int get failedProductionSyncCount => _failedProductionSyncCount;
  String? get productionSyncMessage => _productionSyncMessage;

  bool get hasCompletedRequiredProfile =>
      _userProfile?.hasRequiredName ?? false;
  bool get isAuthenticated => _userProfile != null;

  void setInitialLocation(String location) {
    _initialLocation = location;
  }

  void setUserProfile(AuthUserProfile profile) {
    _userProfile = profile;
    _activeAccountId = profile.id;
    notifyListeners();
  }

  void setSessionStatus({
    required String accountId,
    required bool isOfflineMode,
    DateTime? lastSyncAt,
  }) {
    _activeAccountId = accountId;
    _isOfflineMode = isOfflineMode;
    _lastSyncAt = lastSyncAt;
    notifyListeners();
  }

  void setOfflineMode(bool value) {
    if (_isOfflineMode == value) {
      return;
    }
    _isOfflineMode = value;
    notifyListeners();
  }

  void setSelectedWarehouse(WarehouseSummary warehouse) {
    _selectedWarehouse = warehouse;
    if (!_availableWarehouses.any(
      (WarehouseSummary item) => item.id == warehouse.id,
    )) {
      _availableWarehouses = <WarehouseSummary>[
        ..._availableWarehouses,
        warehouse,
      ];
    }
    notifyListeners();
  }

  void setDeviceAssignedWarehouseId(String? warehouseId) {
    final String normalized = warehouseId?.trim() ?? '';
    _deviceAssignedWarehouseId = normalized.isEmpty ? null : normalized;
    notifyListeners();
  }

  void setAvailableWarehouses(List<WarehouseSummary> warehouses) {
    _availableWarehouses = List<WarehouseSummary>.unmodifiable(warehouses);

    if (_selectedWarehouse != null) {
      final WarehouseSummary? selectedMatch = _availableWarehouses
          .cast<WarehouseSummary?>()
          .firstWhere(
            (WarehouseSummary? warehouse) =>
                warehouse?.id == _selectedWarehouse!.id,
            orElse: () => _selectedWarehouse,
          );
      _selectedWarehouse = selectedMatch;
    }
    notifyListeners();
  }

  void setAllowedRouteLocations(Set<String> routes) {
    _allowedRouteLocations = Set<String>.unmodifiable(routes);
    notifyListeners();
  }

  void setRouteAccessByPath(Map<String, AdminRouteAccessDto> accessByPath) {
    _routeAccessByPath = Map<String, AdminRouteAccessDto>.unmodifiable(
      accessByPath,
    );
    notifyListeners();
  }

  void setIsSwitchingWarehouse(bool value) {
    if (_isSwitchingWarehouse == value && value == false) {
      return;
    }
    _isSwitchingWarehouse = value;
    if (!value) {
      _switchingWarehouseLabel = 'Switching warehouse...';
    }
    notifyListeners();
  }

  void setSwitchingWarehouseLabel(String label) {
    final String normalizedLabel = label.trim();
    final String nextLabel = normalizedLabel.isEmpty
        ? 'Switching warehouse...'
        : normalizedLabel;
    if (_switchingWarehouseLabel == nextLabel) {
      return;
    }
    _switchingWarehouseLabel = nextLabel;
    if (_isSwitchingWarehouse) {
      notifyListeners();
    }
  }

  void notifyProductionDataChanged() {
    _productionRefreshToken += 1;
    notifyListeners();
  }

  void notifyInventoryDataChanged() {
    _inventoryRefreshToken += 1;
    notifyListeners();
  }

  void setProductionSyncState({
    bool? isInProgress,
    int? pendingCount,
    int? failedCount,
    String? message,
    bool clearMessage = false,
  }) {
    final bool nextInProgress = isInProgress ?? _isProductionSyncInProgress;
    final int nextPending = pendingCount ?? _pendingProductionSyncCount;
    final int nextFailed = failedCount ?? _failedProductionSyncCount;
    final String? nextMessage = clearMessage
        ? null
        : message ?? _productionSyncMessage;

    final bool changed =
        nextInProgress != _isProductionSyncInProgress ||
        nextPending != _pendingProductionSyncCount ||
        nextFailed != _failedProductionSyncCount ||
        nextMessage != _productionSyncMessage;
    if (!changed) {
      return;
    }

    _isProductionSyncInProgress = nextInProgress;
    _pendingProductionSyncCount = nextPending;
    _failedProductionSyncCount = nextFailed;
    _productionSyncMessage = nextMessage;
    notifyListeners();
  }

  void clearSelectedWarehouse() {
    _selectedWarehouse = null;
    _allowedRouteLocations = <String>{};
    _routeAccessByPath = const <String, AdminRouteAccessDto>{};
    _isSwitchingWarehouse = false;
    _switchingWarehouseLabel = 'Switching warehouse...';
    _isProductionSyncInProgress = false;
    _pendingProductionSyncCount = 0;
    _failedProductionSyncCount = 0;
    _productionSyncMessage = null;
    notifyListeners();
  }

  void clear() {
    _userProfile = null;
    _selectedWarehouse = null;
    _deviceAssignedWarehouseId = null;
    _activeAccountId = null;
    _availableWarehouses = const <WarehouseSummary>[];
    _allowedRouteLocations = <String>{};
    _routeAccessByPath = const <String, AdminRouteAccessDto>{};
    _isSwitchingWarehouse = false;
    _switchingWarehouseLabel = 'Switching warehouse...';
    _isOfflineMode = false;
    _initialLocation = '/';
    _lastSyncAt = null;
    _productionRefreshToken = 0;
    _inventoryRefreshToken = 0;
    _isProductionSyncInProgress = false;
    _pendingProductionSyncCount = 0;
    _failedProductionSyncCount = 0;
    _productionSyncMessage = null;
    notifyListeners();
  }
}

class AppSessionScope extends InheritedNotifier<AppSessionController> {
  const AppSessionScope({
    required AppSessionController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static AppSessionController of(BuildContext context) {
    final AppSessionScope? scope = context
        .dependOnInheritedWidgetOfExactType<AppSessionScope>();
    assert(scope != null, 'No AppSessionScope found in context.');
    return scope!.notifier!;
  }
}
