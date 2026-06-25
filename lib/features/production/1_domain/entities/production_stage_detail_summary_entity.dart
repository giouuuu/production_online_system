class ProductionStageDetailSummaryEntity {
  const ProductionStageDetailSummaryEntity({
    required this.detailId,
    required this.stageItemCount,
    required this.queueCount,
    required this.redoCount,
    required this.heldCount,
    required this.activeCount,
    required this.activeWarehouseLineId,
  });

  final String detailId;
  final int stageItemCount;
  final int queueCount;
  final int redoCount;
  final int heldCount;
  final int activeCount;
  final String? activeWarehouseLineId;
}
