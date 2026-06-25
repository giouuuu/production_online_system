import 'package:production_inventory_system/features/transfer/0_data/models/transfer_models.dart';
import 'package:production_inventory_system/features/transfer/1_domain/repositories/transfer_repository.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

class TransferService {
  const TransferService({required TransferRepository repository})
    : _repository = repository;

  final TransferRepository _repository;

  Future<List<WarehouseSummary>> fetchWarehouses() =>
      _repository.fetchWarehouses();

  Future<List<TransferSourceItem>> fetchTransferSourceItems({
    required String warehouseId,
    String? search,
  }) => _repository.fetchTransferSourceItems(
    warehouseId: warehouseId,
    search: search,
  );

  Future<TransferRequestListSnapshot> fetchTransfers({
    required String warehouseId,
    String? status,
    String? search,
    String? fromWarehouseId,
    String? toWarehouseId,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) => _repository.fetchTransfers(
    warehouseId: warehouseId,
    status: status,
    search: search,
    fromWarehouseId: fromWarehouseId,
    toWarehouseId: toWarehouseId,
    dateFrom: dateFrom,
    dateTo: dateTo,
  );

  Future<TransferRequestDetailSnapshot> fetchTransferDetail({
    required String transferId,
  }) => _repository.fetchTransferDetail(transferId: transferId);

  Future<String> saveTransfer({
    required String fromWarehouseId,
    required String toWarehouseId,
    required String? transferId,
    required String? notes,
    required List<TransferRequestItem> items,
  }) => _repository.saveTransfer(
    fromWarehouseId: fromWarehouseId,
    toWarehouseId: toWarehouseId,
    transferId: transferId,
    notes: notes,
    items: items,
  );

  Future<void> approveTransfer({
    required String transferId,
    required Map<String, int> approvedByItemId,
  }) => _repository.approveTransfer(
    transferId: transferId,
    approvedByItemId: approvedByItemId,
  );

  Future<void> transitionTransfer({
    required String transferId,
    required String toStatus,
    String? cancellationNote,
  }) => _repository.transitionTransfer(
    transferId: transferId,
    toStatus: toStatus,
    cancellationNote: cancellationNote,
  );

  Future<void> deleteTransfer({required String transferId}) =>
      _repository.deleteTransfer(transferId: transferId);

  Future<InventoryTransferMovementSnapshot> fetchTransferMovements({
    required String warehouseId,
    String? movementType,
  }) => _repository.fetchTransferMovements(
    warehouseId: warehouseId,
    movementType: movementType,
  );

  Future<TransferSyncResult> syncPendingTransferActions({
    required String accountId,
    required String warehouseId,
  }) => _repository.syncPendingTransferActions(
    accountId: accountId,
    warehouseId: warehouseId,
  );

  Future<int> countPendingTransferActions({required String warehouseId}) =>
      _repository.countPendingTransferActions(warehouseId: warehouseId);
}
