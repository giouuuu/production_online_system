import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/features/transfer/1_domain/services/transfer_service.dart';

class TransferSyncCoordinator {
  TransferSyncCoordinator({
    required Connectivity connectivity,
    required AppSessionController sessionController,
    required TransferService transferService,
  }) : _connectivity = connectivity,
       _sessionController = sessionController,
       _transferService = transferService;

  final Connectivity _connectivity;
  final AppSessionController _sessionController;
  final TransferService _transferService;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isStarted = false;
  bool _isSyncing = false;

  void start() {
    if (_isStarted) {
      return;
    }
    _isStarted = true;
    _sessionController.addListener(_handleSessionChanged);
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((
      List<ConnectivityResult> results,
    ) {
      if (_hasUsableConnectivity(results)) {
        unawaited(_syncIfPossible());
      }
    });
    unawaited(_syncIfPossible());
  }

  void dispose() {
    _sessionController.removeListener(_handleSessionChanged);
    unawaited(_connectivitySubscription?.cancel());
  }

  void _handleSessionChanged() {
    unawaited(_syncIfPossible());
  }

  Future<void> _syncIfPossible() async {
    if (_isSyncing ||
        _sessionController.isOfflineMode ||
        !_sessionController.isAuthenticated) {
      return;
    }
    final String? accountId = _sessionController.activeAccountId;
    final String? warehouseId = _sessionController.selectedWarehouse?.id;
    if (accountId == null ||
        accountId.isEmpty ||
        warehouseId == null ||
        warehouseId.isEmpty) {
      return;
    }

    _isSyncing = true;
    try {
      final int pendingCount = await _transferService
          .countPendingTransferActions(warehouseId: warehouseId);
      if (pendingCount == 0) {
        return;
      }
      await _transferService.syncPendingTransferActions(
        accountId: accountId,
        warehouseId: warehouseId,
      );
      _sessionController.notifyInventoryDataChanged();
    } catch (error, stackTrace) {
      debugPrint(
        '[TransferSyncCoordinator] replay failed '
        'warehouseId=$warehouseId error=$error\n$stackTrace',
      );
    } finally {
      _isSyncing = false;
    }
  }

  bool _hasUsableConnectivity(List<ConnectivityResult> results) {
    return results.any((ConnectivityResult result) {
      return result != ConnectivityResult.none;
    });
  }
}
