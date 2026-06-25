import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_local_data_source.dart';
import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_storage_zone.dart';

class WarehouseStorageService {
  const WarehouseStorageService({
    required WarehouseLocalDataSource localDataSource,
    required WarehouseRemoteDataSource remoteDataSource,
  }) : _localDataSource = localDataSource,
       _remoteDataSource = remoteDataSource;

  final WarehouseLocalDataSource _localDataSource;
  final WarehouseRemoteDataSource _remoteDataSource;

  Future<List<WarehouseStorageZoneGroupRecord>> fetchStorageZoneGroups({
    required String warehouseId,
    List<WarehouseZoneType>? zoneTypes,
  }) async {
    final List<WarehouseZoneType> requestedZoneTypes =
        (zoneTypes == null || zoneTypes.isEmpty)
        ? const <WarehouseZoneType>[
            WarehouseZoneType.openBin,
            WarehouseZoneType.pickZone,
            WarehouseZoneType.bulkZone,
          ]
        : zoneTypes;

    return _localDataSource.fetchStorageZoneGroups(
      warehouseId: warehouseId,
      zoneTypes: requestedZoneTypes,
    );
  }

  Future<List<WarehouseBinEventLogRecord>> fetchBinEventLog({
    required String binId,
    int limit = 50,
  }) {
    return _localDataSource.fetchBinEventLog(binId: binId, limit: limit);
  }

  Future<List<WarehouseBulkEntryRecord>> fetchBulkEntriesForBin({
    required String binId,
  }) {
    return _localDataSource.fetchBulkEntriesForBin(binId: binId);
  }

  Future<void> createStorageZoneGroup({
    required String accountId,
    required String warehouseId,
    required WarehouseZoneType zoneType,
    required String name,
    required int rowsCount,
    required int columnsCount,
    required String? labelPrefix,
  }) {
    return _localDataSource.createStorageZoneGroup(
      accountId: accountId,
      warehouseId: warehouseId,
      zoneType: zoneType,
      name: name,
      rowsCount: rowsCount,
      columnsCount: columnsCount,
      labelPrefix: labelPrefix,
    );
  }

  Future<void> updateStorageZoneGroup({
    required String groupId,
    required String warehouseId,
    required WarehouseZoneType zoneType,
    required String name,
    required int rowsCount,
    required int columnsCount,
    required String? labelPrefix,
  }) {
    return _localDataSource.updateStorageZoneGroup(
      groupId: groupId,
      warehouseId: warehouseId,
      zoneType: zoneType,
      name: name,
      rowsCount: rowsCount,
      columnsCount: columnsCount,
      labelPrefix: labelPrefix,
    );
  }

  Future<void> updateStorageBin({
    required String accountId,
    required String warehouseId,
    required String binId,
    required int maxItemCount,
    required String? note,
  }) async {
    await _localDataSource.queueUpdateStorageBin(
      accountId: accountId,
      warehouseId: warehouseId,
      binId: binId,
      maxItemCount: maxItemCount,
      note: note,
    );
  }

  Future<void> assignPickZoneVariant({
    required String accountId,
    required String warehouseId,
    required String binId,
    required String productVariantId,
  }) async {
    await _localDataSource.queueAssignPickZoneVariant(
      accountId: accountId,
      warehouseId: warehouseId,
      binId: binId,
      productVariantId: productVariantId,
    );
  }

  Future<void> moveOpenBinToBulkZone({
    required String accountId,
    required String warehouseId,
    required String sourceBinId,
    required String targetBinId,
  }) async {
    await _localDataSource.queueMoveOpenBinToBulkZone(
      accountId: accountId,
      warehouseId: warehouseId,
      sourceBinId: sourceBinId,
      targetBinId: targetBinId,
    );
  }

  Future<void> replenishPickZoneFromBulk({
    required String accountId,
    required String warehouseId,
    required String pickBinId,
    required String bulkEntryId,
  }) async {
    await _localDataSource.queueReplenishPickZoneFromBulk(
      accountId: accountId,
      warehouseId: warehouseId,
      pickBinId: pickBinId,
      bulkEntryId: bulkEntryId,
    );
  }

  Future<String> manualAddProductionItems({
    required String accountId,
    required String warehouseId,
    required String binId,
    required String productVariantId,
    required int quantity,
    required String? note,
  }) async {
    await _localDataSource.queueManualAddProductionItems(
      accountId: accountId,
      warehouseId: warehouseId,
      binId: binId,
      productVariantId: productVariantId,
      quantity: quantity,
      note: note,
    );
    return 'Saved locally. This manual add will only sync when device sync is triggered.';
  }

  Future<String> manualAddBulkEntries({
    required String accountId,
    required String warehouseId,
    required String binId,
    required List<Map<String, dynamic>> entries,
  }) async {
    await _localDataSource.queueManualAddBulkEntries(
      accountId: accountId,
      warehouseId: warehouseId,
      binId: binId,
      entries: entries,
    );
    return 'Saved locally. This bulk add will only sync when device sync is triggered.';
  }

  Future<void> syncPendingActions({required String warehouseId}) {
    return _localDataSource.syncPendingActions(
      warehouseId: warehouseId,
      remoteDataSource: _remoteDataSource,
    );
  }

  Future<int> countPendingActions({required String warehouseId}) {
    return _localDataSource.countPendingActionsForWarehouse(warehouseId);
  }
}
