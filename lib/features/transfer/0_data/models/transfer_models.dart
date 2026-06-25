class TransferRequestSummary {
  const TransferRequestSummary({
    required this.id,
    required this.requestCode,
    required this.fromWarehouseId,
    required this.toWarehouseId,
    required this.fromWarehouseName,
    required this.toWarehouseName,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory TransferRequestSummary.fromMap(Map<String, dynamic> map) {
    return TransferRequestSummary(
      id: map['id'] as String,
      requestCode: map['request_code'] as String? ?? '',
      fromWarehouseId: map['from_warehouse_id'] as String? ?? '',
      toWarehouseId: map['to_warehouse_id'] as String? ?? '',
      fromWarehouseName: map['from_warehouse_name'] as String? ?? '',
      toWarehouseName: map['to_warehouse_name'] as String? ?? '',
      status: map['status'] as String? ?? 'open',
      createdAt:
          DateTime.tryParse(map['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt:
          DateTime.tryParse(map['updated_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  final String id;
  final String requestCode;
  final String fromWarehouseId;
  final String toWarehouseId;
  final String fromWarehouseName;
  final String toWarehouseName;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;
}

enum TransferSyncAction {
  create('create'),
  update('update'),
  approve('approve'),
  dispatch('dispatch'),
  deliver('deliver'),
  receive('receive'),
  cancel('cancel');

  const TransferSyncAction(this.value);

  final String value;

  static TransferSyncAction fromValue(String value) {
    return TransferSyncAction.values.firstWhere(
      (TransferSyncAction item) => item.value == value,
      orElse: () => TransferSyncAction.update,
    );
  }
}

class TransferIdMapping {
  const TransferIdMapping({
    required this.localTransferId,
    required this.serverTransferId,
    required this.requestCode,
    required this.syncedAt,
  });

  final String localTransferId;
  final String serverTransferId;
  final String requestCode;
  final DateTime syncedAt;
}

class TransferSyncQueueEntry {
  const TransferSyncQueueEntry({
    required this.opId,
    required this.accountId,
    required this.warehouseId,
    required this.transferLocalId,
    required this.action,
    required this.payloadJson,
    required this.status,
    required this.retryCount,
    required this.createdAt,
    required this.updatedAt,
    this.errorMessage,
    this.syncedAt,
  });

  final String opId;
  final String accountId;
  final String warehouseId;
  final String transferLocalId;
  final TransferSyncAction action;
  final String payloadJson;
  final String status;
  final int retryCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? errorMessage;
  final DateTime? syncedAt;
}

class TransferSyncResult {
  const TransferSyncResult({
    required this.processedCount,
    required this.syncedCount,
    required this.failedCount,
  });

  final int processedCount;
  final int syncedCount;
  final int failedCount;
}

class TransferRequestListSnapshot {
  const TransferRequestListSnapshot({
    required this.records,
    required this.hasCachedSnapshot,
  });

  final List<TransferRequestSummary> records;
  final bool hasCachedSnapshot;
}

class TransferRequestItem {
  const TransferRequestItem({
    required this.id,
    required this.productVariantId,
    required this.sku,
    required this.itemName,
    required this.uom,
    required this.qtyRequested,
    required this.qtyApproved,
    required this.qtyDispatched,
    required this.qtyReceived,
    required this.onHandInBulkAndPick,
    required this.reservedForTransfer,
  });

  factory TransferRequestItem.fromMap(Map<String, dynamic> map) {
    return TransferRequestItem(
      id: map['id'] as String,
      productVariantId: map['product_variant_id'] as String,
      sku: map['sku'] as String? ?? '',
      itemName: map['item_name'] as String? ?? '',
      uom: map['uom'] as String?,
      qtyRequested: (map['qty_requested'] as num?)?.toInt() ?? 0,
      qtyApproved: (map['qty_approved'] as num?)?.toInt() ?? 0,
      qtyDispatched: (map['qty_dispatched'] as num?)?.toInt() ?? 0,
      qtyReceived: (map['qty_received'] as num?)?.toInt() ?? 0,
      onHandInBulkAndPick:
          (map['on_hand_in_bulk_and_pick'] as num?)?.toInt() ?? 0,
      reservedForTransfer: (map['reserved_for_transfer'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String productVariantId;
  final String sku;
  final String itemName;
  final String? uom;
  final int qtyRequested;
  final int qtyApproved;
  final int qtyDispatched;
  final int qtyReceived;
  final int onHandInBulkAndPick;
  final int reservedForTransfer;

  int get availableToTransfer => (onHandInBulkAndPick - reservedForTransfer) < 0
      ? 0
      : (onHandInBulkAndPick - reservedForTransfer);

  Map<String, dynamic> toSaveMap() {
    return <String, dynamic>{
      'product_variant_id': productVariantId,
      'sku': sku,
      'item_name': itemName,
      'uom': uom,
      'qty_requested': qtyRequested,
    };
  }
}

class TransferSourceItem {
  const TransferSourceItem({
    required this.productVariantId,
    required this.sku,
    required this.itemName,
    required this.uom,
    required this.availableToTransfer,
    required this.onHandInBulkAndPick,
    required this.reservedForTransfer,
  });

  final String productVariantId;
  final String sku;
  final String itemName;
  final String? uom;
  final int availableToTransfer;
  final int onHandInBulkAndPick;
  final int reservedForTransfer;
}

class TransferRequestEvent {
  const TransferRequestEvent({
    required this.id,
    required this.eventType,
    required this.eventTitle,
    required this.eventDetail,
    required this.actorName,
    required this.createdAt,
  });

  factory TransferRequestEvent.fromMap(Map<String, dynamic> map) {
    return TransferRequestEvent(
      id: map['id'] as String,
      eventType: map['event_type'] as String? ?? '',
      eventTitle: map['event_title'] as String? ?? '',
      eventDetail: map['event_detail'] as String?,
      actorName: map['actor_name'] as String?,
      createdAt:
          DateTime.tryParse(map['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  final String id;
  final String eventType;
  final String eventTitle;
  final String? eventDetail;
  final String? actorName;
  final DateTime createdAt;
}

class TransferRequestDetail {
  const TransferRequestDetail({
    required this.id,
    required this.requestCode,
    required this.fromWarehouseId,
    required this.toWarehouseId,
    required this.fromWarehouseName,
    required this.toWarehouseName,
    required this.status,
    required this.notes,
    required this.items,
    required this.events,
  });

  final String id;
  final String requestCode;
  final String fromWarehouseId;
  final String toWarehouseId;
  final String fromWarehouseName;
  final String toWarehouseName;
  final String status;
  final String? notes;
  final List<TransferRequestItem> items;
  final List<TransferRequestEvent> events;
}

class TransferRequestDetailSnapshot {
  const TransferRequestDetailSnapshot({
    required this.detail,
    required this.hasCachedSnapshot,
  });

  final TransferRequestDetail? detail;
  final bool hasCachedSnapshot;
}

class InventoryTransferMovementRecord {
  const InventoryTransferMovementRecord({
    required this.id,
    required this.transferRequestId,
    required this.movementType,
    required this.warehouseName,
    required this.sku,
    required this.itemName,
    required this.quantity,
    required this.movedAt,
  });

  factory InventoryTransferMovementRecord.fromMap(Map<String, dynamic> map) {
    return InventoryTransferMovementRecord(
      id: map['id'] as String,
      transferRequestId: map['transfer_request_id'] as String,
      movementType: map['movement_type'] as String? ?? '',
      warehouseName: map['warehouse_name'] as String? ?? '',
      sku: map['sku'] as String? ?? '',
      itemName: map['item_name'] as String? ?? '',
      quantity: (map['quantity'] as num?)?.toInt() ?? 0,
      movedAt:
          DateTime.tryParse(map['moved_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  final String id;
  final String transferRequestId;
  final String movementType;
  final String warehouseName;
  final String sku;
  final String itemName;
  final int quantity;
  final DateTime movedAt;
}

class InventoryTransferMovementSnapshot {
  const InventoryTransferMovementSnapshot({
    required this.records,
    required this.hasCachedSnapshot,
  });

  final List<InventoryTransferMovementRecord> records;
  final bool hasCachedSnapshot;
}
