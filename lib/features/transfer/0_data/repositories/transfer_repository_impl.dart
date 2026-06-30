import 'package:production_system_online/features/transfer/0_data/data_sources/transfer_remote_data_source.dart';
import 'package:production_system_online/features/transfer/0_data/models/transfer_models.dart';
import 'package:production_system_online/features/transfer/1_domain/repositories/transfer_repository.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_summary.dart';

class TransferRepositoryImpl implements TransferRepository {
  const TransferRepositoryImpl({
    required TransferRemoteDataSource remoteDataSource,
  }) : _remoteDataSource = remoteDataSource;

  final TransferRemoteDataSource _remoteDataSource;

  @override
  Future<void> approveTransfer({
    required String transferId,
    required Map<String, int> approvedByItemId,
  }) {
    return _remoteDataSource.approveTransfer(
      transferId: transferId,
      approvedByItemId: approvedByItemId,
    );
  }

  @override
  Future<void> deleteTransfer({required String transferId}) {
    return _remoteDataSource.deleteTransfer(transferId: transferId);
  }

  @override
  Future<TransferRequestDetailSnapshot> fetchTransferDetail({
    required String transferId,
  }) async {
    final TransferRequestDetail detail = await _remoteDataSource
        .fetchTransferDetail(transferId: transferId);
    return TransferRequestDetailSnapshot(
      detail: detail,
      hasCachedSnapshot: false,
    );
  }

  @override
  Future<TransferRequestListSnapshot> fetchTransfers({
    required String warehouseId,
    String? status,
    String? search,
    String? fromWarehouseId,
    String? toWarehouseId,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    final List<TransferRequestSummary> records = await _remoteDataSource
        .fetchTransfers(
          warehouseId: warehouseId,
          status: status,
          search: search,
          fromWarehouseId: fromWarehouseId,
          toWarehouseId: toWarehouseId,
          dateFrom: dateFrom,
          dateTo: dateTo,
        );
    return TransferRequestListSnapshot(
      records: records,
      hasCachedSnapshot: false,
    );
  }

  @override
  Future<List<WarehouseSummary>> fetchWarehouses() {
    return _remoteDataSource.fetchWarehouses();
  }

  @override
  Future<List<TransferSourceItem>> fetchTransferSourceItems({
    required String warehouseId,
    String? search,
  }) {
    return _remoteDataSource.fetchTransferSourceItems(
      warehouseId: warehouseId,
      search: search,
    );
  }

  @override
  Future<String> saveTransfer({
    required String fromWarehouseId,
    required String toWarehouseId,
    required String? transferId,
    required String? notes,
    required List<TransferRequestItem> items,
  }) {
    return _remoteDataSource.saveTransfer(
      fromWarehouseId: fromWarehouseId,
      toWarehouseId: toWarehouseId,
      transferId: transferId,
      notes: notes,
      items: items,
    );
  }

  @override
  Future<void> transitionTransfer({
    required String transferId,
    required String toStatus,
    String? cancellationNote,
  }) {
    return _remoteDataSource.transitionTransfer(
      transferId: transferId,
      toStatus: toStatus,
      cancellationNote: cancellationNote,
    );
  }

  @override
  Future<InventoryTransferMovementSnapshot> fetchTransferMovements({
    required String warehouseId,
    String? movementType,
  }) async {
    final List<InventoryTransferMovementRecord> records = await _remoteDataSource
        .fetchTransferMovements(
          warehouseId: warehouseId,
          movementType: movementType,
        );
    return InventoryTransferMovementSnapshot(
      records: records,
      hasCachedSnapshot: false,
    );
  }

  @override
  Future<TransferSyncResult> syncPendingTransferActions({
    required String accountId,
    required String warehouseId,
  }) async {
    return const TransferSyncResult(
      processedCount: 0,
      syncedCount: 0,
      failedCount: 0,
    );
  }

  @override
  Future<int> countPendingTransferActions({required String warehouseId}) async {
    return 0;
  }
}
