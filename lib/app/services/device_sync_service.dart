import 'package:flutter/foundation.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/core/sync/production_inventory_sync_local_data_source.dart';
import 'package:production_inventory_system/core/sync/production_inventory_sync_remote_data_source.dart';
import 'package:production_inventory_system/core/sync/production_inventory_sync_snapshot.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_order_service.dart';
import 'package:production_inventory_system/features/transfer/1_domain/services/transfer_service.dart';
import 'package:production_inventory_system/features/warehouse/1_domain/services/warehouse_storage_service.dart';

const String deviceAssignmentRequiredSyncMessage =
    'This device is not assigned to a warehouse yet. Sync is unavailable until an active warehouse assignment exists.';

class DeviceSyncAssignmentException implements Exception {
  const DeviceSyncAssignmentException(this.message);

  final String message;

  @override
  String toString() => message;
}

class DeviceSyncService {
  const DeviceSyncService({
    required ProductionOrderService productionOrderService,
    required TransferService transferService,
    required WarehouseStorageService warehouseStorageService,
    required ProductionInventorySyncRemoteDataSource remoteDataSource,
    required ProductionInventorySyncLocalDataSource localDataSource,
    required AppSessionController sessionController,
  }) : _productionOrderService = productionOrderService,
       _transferService = transferService,
       _warehouseStorageService = warehouseStorageService,
       _remoteDataSource = remoteDataSource,
       _localDataSource = localDataSource,
       _sessionController = sessionController;

  final ProductionOrderService _productionOrderService;
  final TransferService _transferService;
  final WarehouseStorageService _warehouseStorageService;
  final ProductionInventorySyncRemoteDataSource _remoteDataSource;
  final ProductionInventorySyncLocalDataSource _localDataSource;
  final AppSessionController _sessionController;

  Future<void> syncWarehouse({
    required String accountId,
    required String warehouseId,
  }) async {
    String currentStep = 'validating device assignment';
    try {
      final String? assignedWarehouseId =
          _sessionController.deviceAssignedWarehouseId;
      if (assignedWarehouseId == null || assignedWarehouseId.isEmpty) {
        throw const DeviceSyncAssignmentException(
          deviceAssignmentRequiredSyncMessage,
        );
      }
      if (warehouseId != assignedWarehouseId) {
        throw const DeviceSyncAssignmentException(
          'Device sync can only run for the warehouse assigned to this device.',
        );
      }

      currentStep = 'uploading local changes';
      _sessionController.setProductionSyncState(
        isInProgress: true,
        failedCount: 0,
        message: 'Uploading local changes...',
      );

      await _productionOrderService.syncPendingProductionActions(
        accountId: accountId,
        warehouseId: warehouseId,
        onTableSyncing: (String tableName) {
          currentStep = 'uploading $tableName';
          _sessionController.setProductionSyncState(
            isInProgress: true,
            message: 'Uploading $tableName...',
          );
        },
      );
      await _transferService.syncPendingTransferActions(
        accountId: accountId,
        warehouseId: warehouseId,
      );
      await _warehouseStorageService.syncPendingActions(
        warehouseId: warehouseId,
      );

      final int remainingProductionRows = await _productionOrderService
          .countPendingProductionSyncRows(warehouseId: warehouseId);
      final int remainingWarehouseActions = await _warehouseStorageService
          .countPendingActions(warehouseId: warehouseId);
      final int remainingTransferActions = await _transferService
          .countPendingTransferActions(warehouseId: warehouseId);
      if (remainingProductionRows > 0 ||
          remainingTransferActions > 0 ||
          remainingWarehouseActions > 0) {
        throw StateError(
          'Push incomplete. Remaining production rows: $remainingProductionRows. '
          'Remaining transfer actions: $remainingTransferActions. '
          'Remaining warehouse actions: $remainingWarehouseActions.',
        );
      }

      currentStep = 'checking last pull checkpoint';
      final DateTime? lastPullCheckpoint = await _localDataSource
          .loadWarehousePullCheckpoint(
            accountId: accountId,
            warehouseId: warehouseId,
          );

      currentStep = 'pulling latest warehouse data';
      final bool useIncrementalPull = lastPullCheckpoint != null;
      _sessionController.setProductionSyncState(
        isInProgress: true,
        message: useIncrementalPull
            ? 'Pulling warehouse changes...'
            : 'Pulling latest warehouse data...',
      );
      final ProductionInventorySyncSnapshot snapshot = useIncrementalPull
          ? await _remoteDataSource.fetchWarehouseChanges(
              warehouseId: warehouseId,
              since: lastPullCheckpoint,
              onTableSyncing: (String tableName) {
                currentStep = 'pulling changed $tableName';
                _sessionController.setProductionSyncState(
                  isInProgress: true,
                  message: 'Pulling changed $tableName...',
                );
              },
            )
          : await _remoteDataSource.fetchWarehouseSnapshot(
              warehouseId: warehouseId,
              onTableSyncing: (String tableName) {
                currentStep = 'pulling $tableName';
                _sessionController.setProductionSyncState(
                  isInProgress: true,
                  message: 'Pulling $tableName...',
                );
              },
            );

      currentStep = 'saving pulled rows locally';
      _sessionController.setProductionSyncState(
        isInProgress: true,
        message: useIncrementalPull
            ? 'Saving pulled changes locally...'
            : 'Saving pulled rows locally...',
      );
      final DateTime syncedAt = DateTime.now();
      if (useIncrementalPull) {
        await _localDataSource.mergeWarehouseChanges(
          accountId: accountId,
          warehouseId: warehouseId,
          snapshot: snapshot,
          syncedAt: syncedAt,
          onTableSaving: (String tableName) {
            currentStep = 'saving changed $tableName';
            _sessionController.setProductionSyncState(
              isInProgress: true,
              message: 'Saving changed $tableName...',
            );
          },
        );
      } else {
        await _localDataSource.replaceWarehouseSnapshot(
          accountId: accountId,
          warehouseId: warehouseId,
          snapshot: snapshot,
          syncedAt: syncedAt,
          onTableSaving: (String tableName) {
            currentStep = 'saving $tableName';
            _sessionController.setProductionSyncState(
              isInProgress: true,
              message: 'Saving $tableName...',
            );
          },
        );
      }

      _sessionController.notifyProductionDataChanged();
      _sessionController.notifyInventoryDataChanged();
      _sessionController.setProductionSyncState(
        isInProgress: false,
        pendingCount: 0,
        failedCount: 0,
        message: 'Device sync completed.',
      );
    } catch (error, stackTrace) {
      if (error is! DeviceSyncAssignmentException) {
        debugPrint(
          '[DeviceSyncService] Device sync failed '
          'warehouseId=$warehouseId step=$currentStep error=$error\n$stackTrace',
        );
      }
      _sessionController.setProductionSyncState(
        isInProgress: false,
        failedCount: 1,
        message: 'Device sync failed: $error',
      );
      rethrow;
    }
  }
}
