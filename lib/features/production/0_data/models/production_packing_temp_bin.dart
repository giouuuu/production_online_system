class ProductionPackingTempBinSummary {
  const ProductionPackingTempBinSummary({
    required this.warehouseId,
    required this.tempBinId,
    required this.tempBinCode,
    required this.quantity,
  });

  final String? warehouseId;
  final String? tempBinId;
  final String? tempBinCode;
  final int quantity;

  factory ProductionPackingTempBinSummary.fromMap(Map<String, dynamic> map) {
    return ProductionPackingTempBinSummary(
      warehouseId:
          map['warehouseId'] as String? ?? map['warehouse_id'] as String?,
      tempBinId: map['tempBinId'] as String? ?? map['temp_bin_id'] as String?,
      tempBinCode:
          map['tempBinCode'] as String? ?? map['temp_bin_code'] as String?,
      quantity: _packingTempBinInt(
        map['quantity'] ?? map['stagedCount'] ?? map['staged_count'] ?? 0,
      ),
    );
  }
}

class ProductionPackingTempBinItemRecord {
  const ProductionPackingTempBinItemRecord({
    required this.tempBinId,
    required this.tempBinCode,
    required this.warehouseId,
    required this.productionOrderId,
    required this.productionOrderDetailId,
    required this.productVariantId,
    required this.tempBinCreatedAt,
    required this.quantity,
    required this.lastScannedAt,
    required this.lastScannedBy,
    required this.currentStageCode,
    required this.currentStageName,
    required this.poNumber,
    required this.customerName,
    required this.lineNumber,
    required this.requestedQuantity,
    required this.sku,
    required this.productName,
    required this.productCode,
    required this.variantLabel,
  });

  final String tempBinId;
  final String tempBinCode;
  final String warehouseId;
  final String? productionOrderId;
  final String productionOrderDetailId;
  final String productVariantId;
  final DateTime? tempBinCreatedAt;
  final int quantity;
  final DateTime? lastScannedAt;
  final String? lastScannedBy;
  final String? currentStageCode;
  final String? currentStageName;
  final String poNumber;
  final String? customerName;
  final int lineNumber;
  final int requestedQuantity;
  final String sku;
  final String productName;
  final String productCode;
  final String variantLabel;

  factory ProductionPackingTempBinItemRecord.fromMap(Map<String, dynamic> map) {
    return ProductionPackingTempBinItemRecord(
      tempBinId:
          map['tempBinId'] as String? ?? map['temp_bin_id'] as String? ?? '',
      tempBinCode:
          map['tempBinCode'] as String? ??
          map['temp_bin_code'] as String? ??
          '',
      warehouseId:
          map['warehouseId'] as String? ?? map['warehouse_id'] as String? ?? '',
      productionOrderId:
          map['productionOrderId'] as String? ??
          map['production_order_id'] as String?,
      productionOrderDetailId:
          map['productionOrderDetailId'] as String? ??
          map['production_order_detail_id'] as String? ??
          '',
      productVariantId:
          map['productVariantId'] as String? ??
          map['product_variant_id'] as String? ??
          '',
      tempBinCreatedAt: _packingTempBinDateTime(
        map['tempBinCreatedAt'] ?? map['temp_bin_created_at'],
      ),
      quantity: _packingTempBinInt(
        map['quantity'] ??
            map['tempBinItemCount'] ??
            map['temp_bin_item_count'] ??
            0,
      ),
      lastScannedAt: _packingTempBinDateTime(
        map['lastScannedAt'] ??
            map['last_scanned_at'] ??
            map['scannedAt'] ??
            map['scanned_at'],
      ),
      lastScannedBy:
          map['lastScannedBy'] as String? ??
          map['last_scanned_by'] as String? ??
          map['scannedBy'] as String? ??
          map['scanned_by'] as String?,
      currentStageCode:
          map['currentStageCode'] as String? ??
          map['current_stage_code'] as String?,
      currentStageName:
          map['currentStageName'] as String? ??
          map['current_stage_name'] as String?,
      poNumber: map['poNumber'] as String? ?? map['po_number'] as String? ?? '',
      customerName:
          map['customerName'] as String? ?? map['customer_name'] as String?,
      lineNumber: _packingTempBinInt(map['lineNumber'] ?? map['line_number']),
      requestedQuantity: _packingTempBinInt(
        map['requestedQuantity'] ?? map['requested_quantity'] ?? 0,
      ),
      sku: map['sku'] as String? ?? '',
      productName:
          map['productName'] as String? ?? map['product_name'] as String? ?? '',
      productCode:
          map['productCode'] as String? ?? map['product_code'] as String? ?? '',
      variantLabel:
          map['variantLabel'] as String? ??
          map['variant_label'] as String? ??
          '',
    );
  }
}

int _packingTempBinInt(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

DateTime? _packingTempBinDateTime(dynamic value) {
  if (value is DateTime) {
    return value;
  }
  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value);
  }
  return null;
}
