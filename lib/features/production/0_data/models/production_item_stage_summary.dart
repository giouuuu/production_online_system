class ProductionItemStageSummary {
  const ProductionItemStageSummary({
    required this.productionOrderDetailId,
    required this.productionOrderId,
    required this.warehouseId,
    required this.totalItems,
    required this.holdCount,
    required this.redoCount,
    required this.stainCount,
    required this.completedCount,
    required this.inCutting,
    required this.inEmbroidery,
    required this.inSewing,
    required this.inQc,
    required this.inPacking,
    required this.inPrinting,
    required this.heldInCutting,
    required this.heldInEmbroidery,
    required this.heldInSewing,
    required this.heldInQc,
    required this.heldInPacking,
    required this.heldInPrinting,
    required this.activeInCutting,
    required this.activeInEmbroidery,
    required this.activeInSewing,
    required this.activeInQc,
    required this.activeInPacking,
    required this.activeInPrinting,
    required this.activeCuttingWarehouseLineId,
    required this.activeEmbroideryWarehouseLineId,
    required this.activeSewingWarehouseLineId,
    required this.activeQcWarehouseLineId,
    required this.activePackingWarehouseLineId,
    required this.activePrintingWarehouseLineId,
  });

  final String productionOrderDetailId;
  final String productionOrderId;
  final String warehouseId;
  final int totalItems;
  final int holdCount;
  final int redoCount;
  final int stainCount;
  final int completedCount;
  final int inCutting;
  final int inEmbroidery;
  final int inSewing;
  final int inQc;
  final int inPacking;
  final int inPrinting;
  final int heldInCutting;
  final int heldInEmbroidery;
  final int heldInSewing;
  final int heldInQc;
  final int heldInPacking;
  final int heldInPrinting;
  final int activeInCutting;
  final int activeInEmbroidery;
  final int activeInSewing;
  final int activeInQc;
  final int activeInPacking;
  final int activeInPrinting;
  final String? activeCuttingWarehouseLineId;
  final String? activeEmbroideryWarehouseLineId;
  final String? activeSewingWarehouseLineId;
  final String? activeQcWarehouseLineId;
  final String? activePackingWarehouseLineId;
  final String? activePrintingWarehouseLineId;

  factory ProductionItemStageSummary.fromMap(Map<String, dynamic> map) {
    return ProductionItemStageSummary(
      productionOrderDetailId:
          map['production_order_detail_id'] as String? ?? '',
      productionOrderId: map['production_order_id'] as String? ?? '',
      warehouseId: map['warehouse_id'] as String? ?? '',
      totalItems: _intValue(map['total_items']),
      holdCount: _intValue(map['hold_count']),
      redoCount: _intValue(map['redo_count']),
      stainCount: _intValue(map['stain_count']),
      completedCount: _intValue(map['completed_count']),
      inCutting: _intValue(map['in_cutting']),
      inEmbroidery: _intValue(map['in_embroidery']),
      inSewing: _intValue(map['in_sewing']),
      inQc: _intValue(map['in_qc']),
      inPacking: _intValue(map['in_packing']),
      inPrinting: _intValue(map['in_printing']),
      heldInCutting: _intValue(map['held_in_cutting']),
      heldInEmbroidery: _intValue(map['held_in_embroidery']),
      heldInSewing: _intValue(map['held_in_sewing']),
      heldInQc: _intValue(map['held_in_qc']),
      heldInPacking: _intValue(map['held_in_packing']),
      heldInPrinting: _intValue(map['held_in_printing']),
      activeInCutting: _intValue(map['active_in_cutting']),
      activeInEmbroidery: _intValue(map['active_in_embroidery']),
      activeInSewing: _intValue(map['active_in_sewing']),
      activeInQc: _intValue(map['active_in_qc']),
      activeInPacking: _intValue(map['active_in_packing']),
      activeInPrinting: _intValue(map['active_in_printing']),
      activeCuttingWarehouseLineId:
          map['active_cutting_warehouse_line_id'] as String?,
      activeEmbroideryWarehouseLineId:
          map['active_embroidery_warehouse_line_id'] as String?,
      activeSewingWarehouseLineId:
          map['active_sewing_warehouse_line_id'] as String?,
      activeQcWarehouseLineId: map['active_qc_warehouse_line_id'] as String?,
      activePackingWarehouseLineId:
          map['active_packing_warehouse_line_id'] as String?,
      activePrintingWarehouseLineId:
          map['active_printing_warehouse_line_id'] as String?,
    );
  }
}

int _intValue(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
