class ProductionCuttingJob {
  const ProductionCuttingJob({
    required this.id,
    required this.warehouseId,
    required this.warehouseLineId,
    required this.productionOrderId,
    required this.productionOrderDetailId,
    required this.stageCode,
    required this.stageName,
    required this.stageStatus,
    required this.quantity,
    required this.requestedQuantity,
    required this.generatedItemCount,
    required this.rollCount,
    required this.lineName,
    required this.poNumber,
    required this.customerName,
    required this.dueDate,
    required this.lineNumber,
    required this.productName,
    required this.productCode,
    required this.sku,
    required this.variantLabel,
    required this.unit,
    required this.cpiNumber,
    required this.startedAt,
    required this.completedAt,
    required this.status,
    required this.isClosedShort,
  });

  final String id;
  final String warehouseId;
  final String? warehouseLineId;
  final String? productionOrderId;
  final String productionOrderDetailId;
  final String? stageCode;
  final String? stageName;
  final String? stageStatus;
  final int quantity;
  final int requestedQuantity;
  final int generatedItemCount;
  final int rollCount;
  final String lineName;
  final String poNumber;
  final String customerName;
  final DateTime? dueDate;
  final int? lineNumber;
  final String productName;
  final String productCode;
  final String sku;
  final String variantLabel;
  final String unit;
  final num? cpiNumber;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String status;
  final bool isClosedShort;

  int get remainingCount =>
      (requestedQuantity - generatedItemCount).clamp(0, requestedQuantity);

  bool get isActive =>
      completedAt == null && status.trim().toLowerCase() == 'active';

  bool get hasRemainingRequestedWork => generatedItemCount < requestedQuantity;

  bool get shouldShowInCuttingJobs {
    return isActive &&
        !isClosedShort &&
        hasRemainingRequestedWork &&
        isCuttingJob;
  }

  bool get isCuttingJob {
    final String stageCode = stageCodeValue;
    final String stageName = stageNameValue;
    final String stageStatus = stageStatusValue;

    return stageCode == 'cutting' ||
        stageCode.contains('cut') ||
        stageName.contains('cut') ||
        stageStatus == 'cutting' ||
        stageStatus == 'cutted';
  }

  bool get canCloseShort {
    return status.trim().toLowerCase() == 'active' &&
        completedAt == null &&
        !isClosedShort &&
        generatedItemCount < requestedQuantity &&
        isCuttingJob;
  }

  String get stageCodeValue => stageCode?.trim().toLowerCase() ?? '';
  String get stageNameValue => stageName?.trim().toLowerCase() ?? '';
  String get stageStatusValue => stageStatus?.trim().toLowerCase() ?? '';

  ProductionCuttingJob copyWith({
    int? generatedItemCount,
    int? rollCount,
    num? cpiNumber,
  }) {
    return ProductionCuttingJob(
      id: id,
      warehouseId: warehouseId,
      warehouseLineId: warehouseLineId,
      productionOrderId: productionOrderId,
      productionOrderDetailId: productionOrderDetailId,
      stageCode: stageCode,
      stageName: stageName,
      stageStatus: stageStatus,
      quantity: quantity,
      requestedQuantity: requestedQuantity,
      generatedItemCount: generatedItemCount ?? this.generatedItemCount,
      rollCount: rollCount ?? this.rollCount,
      lineName: lineName,
      poNumber: poNumber,
      customerName: customerName,
      dueDate: dueDate,
      lineNumber: lineNumber,
      productName: productName,
      productCode: productCode,
      sku: sku,
      variantLabel: variantLabel,
      unit: unit,
      cpiNumber: cpiNumber ?? this.cpiNumber,
      startedAt: startedAt,
      completedAt: completedAt,
      status: status,
      isClosedShort: isClosedShort,
    );
  }

  factory ProductionCuttingJob.fromMap(
    Map<String, dynamic> map, {
    int generatedItemCount = 0,
    int rollCount = 0,
    num? cpiNumber,
  }) {
    final Map<String, dynamic> line = _relationMap(map['warehouse_lines']);
    final Map<String, dynamic> order = _relationMap(map['production_orders']);
    final Map<String, dynamic> detail = _relationMap(
      map['production_order_details'],
    );
    final Map<String, dynamic> variant = _relationMap(
      detail['product_variants'],
    );
    final Map<String, dynamic> product = _relationMap(variant['products']);
    final Map<String, dynamic> size = _relationMap(variant['sizes']);
    final Map<String, dynamic> fabricType = _relationMap(
      variant['fabric_types'],
    );
    final Map<String, dynamic> fabric = _relationMap(fabricType['fabrics']);
    final Map<String, dynamic> color = _relationMap(fabricType['colors']);

    final String colorLabel =
        color['name'] as String? ?? variant['color'] as String? ?? '';
    final String sizeLabel =
        size['prefix'] as String? ?? variant['size'] as String? ?? '';

    return ProductionCuttingJob(
      id: map['id'] as String? ?? '',
      warehouseId: map['warehouse_id'] as String? ?? '',
      warehouseLineId: map['warehouse_line_id'] as String?,
      productionOrderId: map['production_order_id'] as String?,
      productionOrderDetailId:
          map['production_order_detail_id'] as String? ?? '',
      stageCode: map['stage_code'] as String?,
      stageName: map['stage_name'] as String?,
      stageStatus: map['stage_status'] as String?,
      quantity: _intValue(map['quantity']),
      requestedQuantity: _intValue(
        detail['requested_quantity'] ?? map['quantity'],
      ),
      generatedItemCount: generatedItemCount,
      rollCount: rollCount,
      lineName: line['name'] as String? ?? 'Unassigned line',
      poNumber: order['po_number'] as String? ?? '',
      customerName: order['customer_name'] as String? ?? '',
      dueDate: _dateTimeValue(order['due_date']),
      lineNumber: _nullableIntValue(detail['line_number']),
      productName: product['product_name'] as String? ?? 'Unnamed product',
      productCode: product['product_code'] as String? ?? '',
      sku: variant['sku'] as String? ?? '',
      variantLabel: <String>[
        if (fabric['name'] != null) fabric['name'] as String,
        if (colorLabel.isNotEmpty) colorLabel,
        if (sizeLabel.isNotEmpty) sizeLabel,
      ].join(' / '),
      unit: variant['unit'] as String? ?? 'pcs',
      cpiNumber: cpiNumber,
      startedAt: _dateTimeValue(map['started_at']),
      completedAt: _dateTimeValue(map['completed_at']),
      status: map['status'] as String? ?? '',
      isClosedShort: _boolValue(detail['is_closed_short']),
    );
  }
}

Map<String, dynamic> _relationMap(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is List<dynamic> && value.isNotEmpty) {
    final dynamic first = value.first;
    if (first is Map<String, dynamic>) {
      return first;
    }
  }
  return <String, dynamic>{};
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

int? _nullableIntValue(dynamic value) {
  if (value == null) {
    return null;
  }
  return _intValue(value);
}

bool _boolValue(dynamic value) {
  if (value is bool) {
    return value;
  }
  final String normalized = value?.toString().trim().toLowerCase() ?? '';
  return normalized == 'true' || normalized == 't' || normalized == '1';
}

DateTime? _dateTimeValue(dynamic value) {
  if (value is DateTime) {
    return value;
  }
  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value);
  }
  return null;
}
