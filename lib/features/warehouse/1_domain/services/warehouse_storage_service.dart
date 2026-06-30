import 'package:production_system_online/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_storage_zone.dart';

class WarehouseStorageService {
  const WarehouseStorageService({
    required WarehouseRemoteDataSource remoteDataSource,
  }) : _remoteDataSource = remoteDataSource;

  final WarehouseRemoteDataSource _remoteDataSource;

  Future<List<WarehouseStorageZoneGroupRecord>> fetchStorageZoneGroups({
    required String warehouseId,
    List<WarehouseZoneType>? zoneTypes,
  }) {
    return _remoteDataSource.fetchStorageZoneGroups(
      warehouseId: warehouseId,
      zoneTypes: zoneTypes,
    );
  }

  Future<List<WarehouseBinEventLogRecord>> fetchBinEventLog({
    required String binId,
    int limit = 50,
  }) {
    return _remoteDataSource.fetchBinEventLog(binId: binId, limit: limit);
  }

  Future<List<WarehouseBulkEntryRecord>> fetchBulkEntriesForBin({
    required String binId,
  }) {
    return _remoteDataSource.fetchBulkEntriesForBin(binId: binId);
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
    return _remoteDataSource.createStorageZoneGroup(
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
    return _remoteDataSource.updateStorageZoneGroup(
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
  }) {
    return _remoteDataSource.updateStorageBin(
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
  }) {
    return _remoteDataSource.assignPickZoneVariant(
      binId: binId,
      productVariantId: productVariantId,
    );
  }

  Future<void> moveOpenBinToBulkZone({
    required String accountId,
    required String warehouseId,
    required String sourceBinId,
    required String targetBinId,
  }) {
    return _remoteDataSource.moveOpenBinToBulkZone(
      sourceBinId: sourceBinId,
      targetBinId: targetBinId,
    );
  }

  Future<void> replenishPickZoneFromBulk({
    required String accountId,
    required String warehouseId,
    required String pickBinId,
    required String bulkEntryId,
  }) {
    return _remoteDataSource.replenishPickZoneFromBulk(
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
  }) {
    return _remoteDataSource.manualAddProductionItems(
      binId: binId,
      productVariantId: productVariantId,
      quantity: quantity,
      note: note,
    );
  }

  Future<String> manualAddBulkEntries({
    required String accountId,
    required String warehouseId,
    required String binId,
    required List<Map<String, dynamic>> entries,
  }) {
    return _remoteDataSource.manualAddBulkEntries(
      binId: binId,
      entries: entries,
    );
  }

  Future<void> syncPendingActions({required String warehouseId}) async {}

  Future<int> countPendingActions({required String warehouseId}) async => 0;
}
