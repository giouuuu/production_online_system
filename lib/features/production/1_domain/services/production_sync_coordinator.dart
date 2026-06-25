import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_order_service.dart';

class ProductionSyncCoordinator {
  ProductionSyncCoordinator({
    required Connectivity connectivity,
    required AppSessionController sessionController,
    required ProductionOrderService productionOrderService,
  }) : _connectivity = connectivity,
       _sessionController = sessionController,
       _productionOrderService = productionOrderService;

  final Connectivity _connectivity;
  final AppSessionController _sessionController;
  final ProductionOrderService _productionOrderService;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isStarted = false;

  void start() {
    if (_isStarted) {
      return;
    }
    _isStarted = true;
    _sessionController.addListener(_handleSessionChanged);
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((
      List<ConnectivityResult> results,
    ) {
      _handleConnectivityChanged(results);
    });
    unawaited(_refreshQueueState());
    unawaited(_refreshConnectivityState());
  }

  void dispose() {
    _sessionController.removeListener(_handleSessionChanged);
    unawaited(_connectivitySubscription?.cancel());
  }

  void _handleSessionChanged() {
    unawaited(_refreshQueueState());
  }

  void _handleConnectivityChanged(List<ConnectivityResult> results) {
    if (!_sessionController.isAuthenticated) {
      return;
    }
    _sessionController.setOfflineMode(!_hasUsableConnectivity(results));
  }

  Future<void> _refreshQueueState() async {
    final String? warehouseId = _sessionController.selectedWarehouse?.id;
    if (warehouseId == null || warehouseId.isEmpty) {
      _sessionController.setProductionSyncState(
        pendingCount: 0,
        failedCount: 0,
        clearMessage: true,
      );
      return;
    }

    final int dirtyRowCount = await _productionOrderService
        .countPendingProductionSyncRows(warehouseId: warehouseId);
    _sessionController.setProductionSyncState(
      pendingCount: dirtyRowCount,
      failedCount: 0,
      message: null,
    );
  }

  Future<void> _refreshConnectivityState() async {
    final List<ConnectivityResult> results = await _connectivity
        .checkConnectivity();
    _handleConnectivityChanged(results);
  }

  bool _hasUsableConnectivity(List<ConnectivityResult> results) {
    return results.any((ConnectivityResult result) {
      return result != ConnectivityResult.none;
    });
  }
}
