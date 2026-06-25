class ProductionOrderDetail {
  const ProductionOrderDetail({
    required this.id,
    required this.poNumber,
    required this.customerReference,
    required this.customerName,
    required this.priority,
    required this.status,
    required this.dueDate,
    required this.notes,
    required this.totalQuantity,
    required this.lines,
  });

  final String id;
  final String poNumber;
  final String? customerReference;
  final String customerName;
  final String priority;
  final String status;
  final DateTime dueDate;
  final String? notes;
  final int totalQuantity;
  final List<ProductionOrderLineDetail> lines;

  factory ProductionOrderDetail.fromMap(
    Map<String, dynamic> map, {
    required List<ProductionOrderLineDetail> lines,
  }) {
    return ProductionOrderDetail(
      id: map['id'] as String,
      poNumber: map['po_number'] as String? ?? '',
      customerReference: map['customer_reference'] as String?,
      customerName: map['customer_name'] as String? ?? '',
      priority: map['priority'] as String? ?? 'Normal',
      status: map['status'] as String? ?? 'draft',
      dueDate: DateTime.parse(map['due_date'] as String),
      notes: map['notes'] as String?,
      totalQuantity: map['total_quantity'] as int? ?? 0,
      lines: lines,
    );
  }
}

class ProductionOrderLineDetail {
  const ProductionOrderLineDetail({
    required this.id,
    required this.lineNumber,
    required this.productVariantId,
    required this.warehouseId,
    required this.productionStageId,
    required this.fabricId,
    required this.fabricName,
    required this.warehouseLineId,
    required this.assignedStage,
    required this.stageStatus,
    required this.nextStageAssignedLineId,
    required this.nextStageAssignedLineName,
    required this.nextStageAssignedQuantity,
    required this.nextStageName,
    required this.requestedQuantity,
    required this.actualQuantity,
    required this.packedQuantity,
    required this.generatedItemCount,
    required this.heldQuantity,
    required this.totalQuantity,
    required this.productName,
    required this.productCode,
    required this.sku,
    required this.color,
    required this.size,
    required this.unit,
    required this.quantity,
    required this.notes,
  });

  final String id;
  final int lineNumber;
  final String productVariantId;
  final String? warehouseId;
  final String? productionStageId;
  final String? fabricId;
  final String? fabricName;
  final String? warehouseLineId;
  final String? assignedStage;
  final String? stageStatus;
  final String? nextStageAssignedLineId;
  final String? nextStageAssignedLineName;
  final int nextStageAssignedQuantity;
  final String? nextStageName;
  final int requestedQuantity;
  final int actualQuantity;
  final int packedQuantity;
  final int generatedItemCount;
  final int heldQuantity;
  final int totalQuantity;
  final String productName;
  final String productCode;
  final String sku;
  final String color;
  final String size;
  final String unit;
  final int quantity;
  final String? notes;

  factory ProductionOrderLineDetail.fromMap(Map<String, dynamic> map) {
    final Map<String, dynamic> variant =
        map['product_variants'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final Map<String, dynamic> product =
        variant['products'] as Map<String, dynamic>? ?? <String, dynamic>{};

    return ProductionOrderLineDetail(
      id: map['id'] as String,
      lineNumber: map['line_number'] as int? ?? 0,
      productVariantId: map['product_variant_id'] as String,
      warehouseId: map['warehouse_id'] as String?,
      productionStageId: map['production_stage_id'] as String?,
      fabricId: map['fabric_id'] as String?,
      fabricName: map['fabric_name'] as String?,
      warehouseLineId: map['warehouse_line_id'] as String?,
      assignedStage: map['assigned_stage'] as String?,
      stageStatus: map['stage_status'] as String?,
      nextStageAssignedLineId: map['next_stage_assigned_line_id'] as String?,
      nextStageAssignedLineName:
          map['next_stage_assigned_line_name'] as String?,
      nextStageAssignedQuantity: _intValue(map['next_stage_assigned_quantity']),
      nextStageName: map['next_stage_name'] as String?,
      requestedQuantity: _intValue(
        map['requested_quantity'] ?? map['quantity'],
      ),
      actualQuantity: _intValue(map['actual_quantity']),
      packedQuantity: _intValue(
        map['packed_quantity'] ?? map['actual_quantity'],
      ),
      generatedItemCount: _intValue(map['generated_item_count']),
      heldQuantity: _intValue(map['held_quantity']),
      totalQuantity: _intValue(map['total_quantity'] ?? map['quantity']),
      productName: product['product_name'] as String? ?? 'Unnamed Product',
      productCode: product['product_code'] as String? ?? '',
      sku: variant['sku'] as String? ?? '',
      color: variant['color'] as String? ?? '',
      size: variant['size'] as String? ?? '',
      unit: variant['unit'] as String? ?? 'pcs',
      quantity: map['quantity'] as int? ?? 0,
      notes: map['notes'] as String?,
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
