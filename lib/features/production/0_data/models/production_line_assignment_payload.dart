class ProductionLineAssignmentPayload {
  const ProductionLineAssignmentPayload({
    required this.productionOrderDetailId,
    required this.warehouseLineId,
    required this.stageCode,
    required this.queueType,
    required this.stageStatus,
    required this.contextWarehouseId,
  });

  final String productionOrderDetailId;
  final String warehouseLineId;
  final String stageCode;
  final String queueType;
  final String stageStatus;
  final String contextWarehouseId;
}

