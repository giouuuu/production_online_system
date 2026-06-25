class ProductionUnitItem {
  const ProductionUnitItem({
    required this.id,
    required this.productionOrderDetailId,
    required this.unitNumber,
    required this.serialCode,
    required this.status,
    required this.isHold,
    required this.holdReason,
    required this.currentStageId,
    required this.currentStageCode,
    required this.currentStageName,
    required this.warehouseLineId,
    required this.isStain,
    required this.isRedo,
  });

  final String id;
  final String productionOrderDetailId;
  final int unitNumber;
  final String? serialCode;
  final String status;
  final bool isHold;
  final String? holdReason;
  final String? currentStageId;
  final String? currentStageCode;
  final String? currentStageName;
  final String? warehouseLineId;
  final bool isStain;
  final bool isRedo;

  String get shortId => id.length <= 8 ? id : id.substring(0, 8);

  factory ProductionUnitItem.fromMap(Map<String, dynamic> map) {
    return ProductionUnitItem(
      id: map['id'] as String,
      productionOrderDetailId: map['production_order_detail_id'] as String,
      unitNumber: map['unit_number'] as int? ?? 0,
      serialCode: map['serial_code'] as String?,
      status: map['status'] as String? ?? 'pending',
      isHold: map['is_hold'] as bool? ?? false,
      holdReason: map['hold_reason'] as String?,
      currentStageId: map['current_stage_id'] as String?,
      currentStageCode: map['current_stage_code'] as String?,
      currentStageName: map['current_stage_name'] as String?,
      warehouseLineId: map['warehouse_line_id'] as String?,
      isStain: map['is_stain'] as bool? ?? false,
      isRedo: map['is_redo'] as bool? ?? false,
    );
  }
}
