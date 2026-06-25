class WarehouseLineJobRecord {
  const WarehouseLineJobRecord({
    required this.id,
    required this.warehouseId,
    required this.warehouseLineId,
    required this.productionOrderId,
    required this.productionOrderDetailId,
    required this.poNumber,
    required this.customerName,
    required this.dueDate,
    required this.lineNumber,
    required this.quantity,
    required this.sku,
    required this.productName,
    required this.productCode,
    required this.variantLabel,
    required this.stageCode,
    required this.stageName,
    required this.stageStatus,
    required this.startedAt,
    required this.completedAt,
    required this.status,
  });

  final String id;
  final String warehouseId;
  final String warehouseLineId;
  final String productionOrderId;
  final String productionOrderDetailId;
  final String poNumber;
  final String customerName;
  final DateTime? dueDate;
  final int lineNumber;
  final int quantity;
  final String? sku;
  final String? productName;
  final String? productCode;
  final String variantLabel;
  final String? stageCode;
  final String? stageName;
  final String? stageStatus;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String status;
}

class WarehouseLineJobsResult {
  const WarehouseLineJobsResult({
    required this.records,
    required this.isAvailable,
  });

  final List<WarehouseLineJobRecord> records;
  final bool isAvailable;
}
