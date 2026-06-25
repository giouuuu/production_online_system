import 'package:production_inventory_system/features/transfer/0_data/models/transfer_models.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

abstract interface class TransferRepository {
  Future<List<WarehouseSummary>> fetchWarehouses();
  Future<List<TransferSourceItem>> fetchTransferSourceItems({
    required String warehouseId,
    String? search,
  });
  Future<TransferRequestListSnapshot> fetchTransfers({
    required String warehouseId,
    String? status,
    String? search,
    String? fromWarehouseId,
    String? toWarehouseId,
    DateTime? dateFrom,
    DateTime? dateTo,
  });
  Future<TransferRequestDetailSnapshot> fetchTransferDetail({
    required String transferId,
  });
  Future<String> saveTransfer({
    required String fromWarehouseId,
    required String toWarehouseId,
    required String? transferId,
    required String? notes,
    required List<TransferRequestItem> items,
  });
  Future<void> approveTransfer({
    required String transferId,
    required Map<String, int> approvedByItemId,
  });
  Future<void> transitionTransfer({
    required String transferId,
    required String toStatus,
    String? cancellationNote,
  });
  Future<void> deleteTransfer({required String transferId});
  Future<InventoryTransferMovementSnapshot> fetchTransferMovements({
    required String warehouseId,
    String? movementType,
  });
  Future<TransferSyncResult> syncPendingTransferActions({
    required String accountId,
    required String warehouseId,
  });
  Future<int> countPendingTransferActions({required String warehouseId});
}
