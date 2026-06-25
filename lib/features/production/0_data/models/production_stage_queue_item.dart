class ProductionStageQueueItem {
  const ProductionStageQueueItem({
    required this.warehouseId,
    required this.stageId,
    required this.warehouseLineId,
    required this.productionOrderDetailId,
    required this.queueType,
    required this.stageCode,
  });

  final String warehouseId;
  final String? stageId;
  final String? warehouseLineId;
  final String productionOrderDetailId;
  final String queueType;
  final String stageCode;
}

