import 'package:flutter_test/flutter_test.dart';
import 'package:production_inventory_system/app/services/device_sync_service.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/core/sync/production_inventory_sync_local_data_source.dart';
import 'package:production_inventory_system/core/sync/production_inventory_sync_remote_data_source.dart';
import 'package:production_inventory_system/core/sync/production_inventory_sync_snapshot.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_order_service.dart';
import 'package:production_inventory_system/features/transfer/0_data/models/transfer_models.dart';
import 'package:production_inventory_system/features/transfer/1_domain/services/transfer_service.dart';
import 'package:production_inventory_system/features/warehouse/1_domain/services/warehouse_storage_service.dart';

void main() {
  test(
    'sync is blocked when the session has no device-assigned warehouse',
    () async {
      final AppSessionController sessionController = AppSessionController();
      final DeviceSyncService service = _buildService(
        sessionController: sessionController,
      );

      expect(
        service.syncWarehouse(accountId: 'user-1', warehouseId: 'selected-wh'),
        throwsA(
          isA<DeviceSyncAssignmentException>().having(
            (DeviceSyncAssignmentException error) => error.message,
            'message',
            deviceAssignmentRequiredSyncMessage,
          ),
        ),
      );
    },
  );

  test('sync rejects a warehouse that is not assigned to the device', () async {
    final AppSessionController sessionController = AppSessionController()
      ..setDeviceAssignedWarehouseId('assigned-wh');
    final DeviceSyncService service = _buildService(
      sessionController: sessionController,
    );

    expect(
      service.syncWarehouse(accountId: 'user-1', warehouseId: 'selected-wh'),
      throwsA(
        isA<DeviceSyncAssignmentException>().having(
          (DeviceSyncAssignmentException error) => error.message,
          'message',
          'Device sync can only run for the warehouse assigned to this device.',
        ),
      ),
    );
  });

  test('sync uses the device-assigned warehouse for push and pull', () async {
    final AppSessionController sessionController = AppSessionController()
      ..setDeviceAssignedWarehouseId('assigned-wh');
    final _RecordingProductionOrderService productionOrderService =
        _RecordingProductionOrderService();
    final _RecordingTransferService transferService =
        _RecordingTransferService();
    final _RecordingWarehouseStorageService warehouseStorageService =
        _RecordingWarehouseStorageService();
    final _RecordingRemoteDataSource remoteDataSource =
        _RecordingRemoteDataSource();
    final _RecordingLocalDataSource localDataSource =
        _RecordingLocalDataSource();
    final DeviceSyncService service = _buildService(
      productionOrderService: productionOrderService,
      transferService: transferService,
      warehouseStorageService: warehouseStorageService,
      remoteDataSource: remoteDataSource,
      localDataSource: localDataSource,
      sessionController: sessionController,
    );

    await service.syncWarehouse(
      accountId: 'user-1',
      warehouseId: 'assigned-wh',
    );

    expect(productionOrderService.syncedWarehouseId, 'assigned-wh');
    expect(productionOrderService.countedWarehouseId, 'assigned-wh');
    expect(transferService.syncedWarehouseId, 'assigned-wh');
    expect(transferService.countedWarehouseId, 'assigned-wh');
    expect(warehouseStorageService.syncedWarehouseId, 'assigned-wh');
    expect(warehouseStorageService.countedWarehouseId, 'assigned-wh');
    expect(remoteDataSource.fetchedWarehouseId, 'assigned-wh');
    expect(localDataSource.replacedWarehouseId, 'assigned-wh');
    expect(remoteDataSource.changedWarehouseId, isNull);
    expect(localDataSource.mergedWarehouseId, isNull);
  });

  test('sync uses incremental pull when a checkpoint exists', () async {
    final DateTime checkpoint = DateTime.utc(2026, 1, 2, 3, 4, 5);
    final AppSessionController sessionController = AppSessionController()
      ..setDeviceAssignedWarehouseId('assigned-wh');
    final _RecordingRemoteDataSource remoteDataSource =
        _RecordingRemoteDataSource();
    final _RecordingLocalDataSource localDataSource =
        _RecordingLocalDataSource()..checkpoint = checkpoint;
    final DeviceSyncService service = _buildService(
      remoteDataSource: remoteDataSource,
      localDataSource: localDataSource,
      sessionController: sessionController,
    );

    await service.syncWarehouse(
      accountId: 'user-1',
      warehouseId: 'assigned-wh',
    );

    expect(localDataSource.loadedCheckpointAccountId, 'user-1');
    expect(localDataSource.loadedCheckpointWarehouseId, 'assigned-wh');
    expect(remoteDataSource.fetchedWarehouseId, isNull);
    expect(remoteDataSource.changedWarehouseId, 'assigned-wh');
    expect(remoteDataSource.changedSince, checkpoint);
    expect(localDataSource.replacedWarehouseId, isNull);
    expect(localDataSource.mergedWarehouseId, 'assigned-wh');
  });

  test('empty incremental delta still completes cleanly', () async {
    final AppSessionController sessionController = AppSessionController()
      ..setDeviceAssignedWarehouseId('assigned-wh');
    final _RecordingRemoteDataSource remoteDataSource =
        _RecordingRemoteDataSource()..changesSnapshot = _emptySnapshot();
    final _RecordingLocalDataSource localDataSource =
        _RecordingLocalDataSource()
          ..checkpoint = DateTime.utc(2026, 1, 2, 3, 4, 5);
    final DeviceSyncService service = _buildService(
      remoteDataSource: remoteDataSource,
      localDataSource: localDataSource,
      sessionController: sessionController,
    );

    await service.syncWarehouse(
      accountId: 'user-1',
      warehouseId: 'assigned-wh',
    );

    expect(
      localDataSource.mergedSnapshot,
      same(remoteDataSource.changesSnapshot),
    );
  });
}

DeviceSyncService _buildService({
  ProductionOrderService? productionOrderService,
  TransferService? transferService,
  WarehouseStorageService? warehouseStorageService,
  ProductionInventorySyncRemoteDataSource? remoteDataSource,
  ProductionInventorySyncLocalDataSource? localDataSource,
  required AppSessionController sessionController,
}) {
  return DeviceSyncService(
    productionOrderService:
        productionOrderService ?? _RecordingProductionOrderService(),
    transferService: transferService ?? _RecordingTransferService(),
    warehouseStorageService:
        warehouseStorageService ?? _RecordingWarehouseStorageService(),
    remoteDataSource: remoteDataSource ?? _RecordingRemoteDataSource(),
    localDataSource: localDataSource ?? _RecordingLocalDataSource(),
    sessionController: sessionController,
  );
}

class _RecordingProductionOrderService implements ProductionOrderService {
  String? syncedWarehouseId;
  String? countedWarehouseId;

  @override
  Future<void> syncPendingProductionActions({
    required String accountId,
    required String warehouseId,
    void Function(String tableName)? onTableSyncing,
  }) async {
    syncedWarehouseId = warehouseId;
  }

  @override
  Future<int> countPendingProductionSyncRows({
    required String warehouseId,
  }) async {
    countedWarehouseId = warehouseId;
    return 0;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingTransferService implements TransferService {
  String? syncedWarehouseId;
  String? countedWarehouseId;

  @override
  Future<TransferSyncResult> syncPendingTransferActions({
    required String accountId,
    required String warehouseId,
  }) async {
    syncedWarehouseId = warehouseId;
    return const TransferSyncResult(
      processedCount: 0,
      syncedCount: 0,
      failedCount: 0,
    );
  }

  @override
  Future<int> countPendingTransferActions({required String warehouseId}) async {
    countedWarehouseId = warehouseId;
    return 0;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingWarehouseStorageService implements WarehouseStorageService {
  String? syncedWarehouseId;
  String? countedWarehouseId;

  @override
  Future<void> syncPendingActions({required String warehouseId}) async {
    syncedWarehouseId = warehouseId;
  }

  @override
  Future<int> countPendingActions({required String warehouseId}) async {
    countedWarehouseId = warehouseId;
    return 0;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingRemoteDataSource
    implements ProductionInventorySyncRemoteDataSource {
  String? fetchedWarehouseId;
  String? changedWarehouseId;
  DateTime? changedSince;
  ProductionInventorySyncSnapshot changesSnapshot = _emptySnapshot();

  @override
  Future<ProductionInventorySyncSnapshot> fetchWarehouseSnapshot({
    required String warehouseId,
    void Function(String tableName)? onTableSyncing,
  }) async {
    fetchedWarehouseId = warehouseId;
    return _emptySnapshot();
  }

  @override
  Future<ProductionInventorySyncSnapshot> fetchWarehouseChanges({
    required String warehouseId,
    required DateTime since,
    void Function(String tableName)? onTableSyncing,
  }) async {
    changedWarehouseId = warehouseId;
    changedSince = since;
    return changesSnapshot;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingLocalDataSource
    implements ProductionInventorySyncLocalDataSource {
  DateTime? checkpoint;
  String? loadedCheckpointAccountId;
  String? loadedCheckpointWarehouseId;
  String? replacedWarehouseId;
  String? mergedWarehouseId;
  ProductionInventorySyncSnapshot? mergedSnapshot;

  @override
  Future<DateTime?> loadWarehousePullCheckpoint({
    required String accountId,
    required String warehouseId,
  }) async {
    loadedCheckpointAccountId = accountId;
    loadedCheckpointWarehouseId = warehouseId;
    return checkpoint;
  }

  @override
  Future<void> replaceWarehouseSnapshot({
    required String accountId,
    required String warehouseId,
    required ProductionInventorySyncSnapshot snapshot,
    required DateTime syncedAt,
    void Function(String tableName)? onTableSaving,
    bool replaceExisting = true,
  }) async {
    replacedWarehouseId = warehouseId;
  }

  @override
  Future<void> mergeWarehouseChanges({
    required String accountId,
    required String warehouseId,
    required ProductionInventorySyncSnapshot snapshot,
    required DateTime syncedAt,
    void Function(String tableName)? onTableSaving,
  }) async {
    mergedWarehouseId = warehouseId;
    mergedSnapshot = snapshot;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ProductionInventorySyncSnapshot _emptySnapshot() {
  return const ProductionInventorySyncSnapshot(
    productCategories: <Map<String, dynamic>>[],
    products: <Map<String, dynamic>>[],
    productVariants: <Map<String, dynamic>>[],
    productCategoryPanels: <Map<String, dynamic>>[],
    sizes: <Map<String, dynamic>>[],
    colors: <Map<String, dynamic>>[],
    fabrics: <Map<String, dynamic>>[],
    fabricTypes: <Map<String, dynamic>>[],
    inventoryStockEntries: <Map<String, dynamic>>[],
    productionStages: <Map<String, dynamic>>[],
    productProductionStages: <Map<String, dynamic>>[],
    productionOrders: <Map<String, dynamic>>[],
    productionOrderDetails: <Map<String, dynamic>>[],
    productionItems: <Map<String, dynamic>>[],
    productionPackingTempBins: <Map<String, dynamic>>[],
    warehouseLines: <Map<String, dynamic>>[],
    warehouseLineJobs: <Map<String, dynamic>>[],
    productionItemStageEvents: <Map<String, dynamic>>[],
    productionItemRejectedPanels: <Map<String, dynamic>>[],
    productionItemPanelRepairs: <Map<String, dynamic>>[],
    warehouseStorageZoneGroups: <Map<String, dynamic>>[],
    warehouseStorageBins: <Map<String, dynamic>>[],
    warehouseBulkEntries: <Map<String, dynamic>>[],
    warehouseInventoryEvents: <Map<String, dynamic>>[],
  );
}
