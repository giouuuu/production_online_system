class ProductionRejectedItem {
  const ProductionRejectedItem({
    required this.id,
    required this.productionOrderId,
    required this.productionOrderDetailId,
    required this.productId,
    required this.productVariantId,
    required this.poNumber,
    required this.customerName,
    required this.dueDate,
    required this.lineNumber,
    required this.unitNumber,
    required this.sku,
    required this.productName,
    required this.productCode,
    required this.sizeId,
    required this.sizePrefix,
    required this.sizeName,
    required this.variantLabel,
    required this.sourceStageCode,
    required this.sourceStageName,
    required this.status,
    required this.rejectReason,
    required this.rejectionStatus,
    required this.rejectionResolutionNote,
    required this.rejectedPanels,
    required this.consumedDonorPanelKeys,
    required this.rejectedAt,
    this.isSynced = true,
  });

  final String id;
  final String? productionOrderId;
  final String? productionOrderDetailId;
  final String? productId;
  final String? productVariantId;
  final String poNumber;
  final String customerName;
  final DateTime? dueDate;
  final int? lineNumber;
  final int? unitNumber;
  final String sku;
  final String productName;
  final String productCode;
  final String? sizeId;
  final String? sizePrefix;
  final String? sizeName;
  final String variantLabel;
  final String? sourceStageCode;
  final String? sourceStageName;
  final String status;
  final String? rejectReason;
  final String rejectionStatus;
  final String? rejectionResolutionNote;
  final List<String> rejectedPanels;
  final List<String> consumedDonorPanelKeys;
  final DateTime? rejectedAt;
  final bool isSynced;

  String get normalizedStatus => status.trim().toLowerCase();

  String get normalizedRejectionStatus => rejectionStatus.trim().toLowerCase();

  bool get isPendingReview => normalizedRejectionStatus == 'pending_review';

  bool get isOpenRejectedReview =>
      normalizedRejectionStatus.isEmpty || isPendingReview;

  bool get isResolvedRejectedReview =>
      normalizedRejectionStatus == 'mutated' ||
      normalizedRejectionStatus == 'scrapped' ||
      normalizedRejectionStatus == 'returned_to_production';

  bool get isVisibleOnRejectedPage =>
      normalizedStatus == 'rejected' && !isResolvedRejectedReview;

  factory ProductionRejectedItem.fromMap(Map<String, dynamic> map) {
    return ProductionRejectedItem(
      id: _stringValue(map, 'id'),
      productionOrderId: _nullableStringValue(
        map,
        'productionOrderId',
        'production_order_id',
      ),
      productionOrderDetailId: _nullableStringValue(
        map,
        'productionOrderDetailId',
        'production_order_detail_id',
      ),
      productId: _nullableStringValue(map, 'productId', 'product_id'),
      productVariantId: _nullableStringValue(
        map,
        'productVariantId',
        'product_variant_id',
      ),
      poNumber: _stringValue(map, 'poNumber', 'po_number'),
      customerName: _stringValue(map, 'customerName', 'customer_name'),
      dueDate: _dateTimeValue(_value(map, 'dueDate', 'due_date')),
      lineNumber: _nullableIntValue(_value(map, 'lineNumber', 'line_number')),
      unitNumber: _nullableIntValue(_value(map, 'unitNumber', 'unit_number')),
      sku: _stringValue(map, 'sku'),
      productName: _stringValue(map, 'productName', 'product_name'),
      productCode: _stringValue(map, 'productCode', 'product_code'),
      sizeId: _nullableStringValue(map, 'sizeId', 'size_id'),
      sizePrefix: _nullableStringValue(map, 'sizePrefix', 'size_prefix'),
      sizeName: _nullableStringValue(map, 'sizeName', 'size_name'),
      variantLabel: _stringValue(map, 'variantLabel', 'variant_label'),
      sourceStageCode: _nullableStringValue(
        map,
        'sourceStageCode',
        'source_stage_code',
      ),
      sourceStageName: _nullableStringValue(
        map,
        'sourceStageName',
        'source_stage_name',
      ),
      status: _stringValue(map, 'status'),
      rejectReason: _nullableStringValue(map, 'rejectReason', 'reject_reason'),
      rejectionStatus: _stringValue(map, 'rejectionStatus', 'rejection_status'),
      rejectionResolutionNote: _nullableStringValue(
        map,
        'rejectionResolutionNote',
        'rejection_resolution_note',
      ),
      rejectedPanels: _stringListValue(
        _value(map, 'rejectedPanels', 'rejected_panels'),
      ),
      consumedDonorPanelKeys: _stringListValue(
        _value(map, 'consumedDonorPanelKeys', 'consumed_donor_panel_keys'),
      ),
      rejectedAt: _dateTimeValue(_value(map, 'rejectedAt', 'rejected_at')),
      isSynced: _boolValue(
        _value(map, 'isSynced', 'is_synced'),
        fallback: true,
      ),
    );
  }
}

dynamic _value(Map<String, dynamic> map, String camelKey, [String? snakeKey]) {
  if (map.containsKey(camelKey)) {
    return map[camelKey];
  }
  if (snakeKey != null && map.containsKey(snakeKey)) {
    return map[snakeKey];
  }
  return null;
}

String _stringValue(
  Map<String, dynamic> map,
  String camelKey, [
  String? snakeKey,
]) {
  return _value(map, camelKey, snakeKey)?.toString() ?? '';
}

String? _nullableStringValue(
  Map<String, dynamic> map,
  String camelKey, [
  String? snakeKey,
]) {
  final String value = _stringValue(map, camelKey, snakeKey).trim();
  return value.isEmpty ? null : value;
}

List<String> _stringListValue(dynamic value) {
  if (value is List<dynamic>) {
    return value
        .map(_listItemDisplayValue)
        .where((String item) => item.trim().isNotEmpty)
        .toList();
  }
  return const <String>[];
}

String _listItemDisplayValue(dynamic item) {
  if (item is Map<String, dynamic>) {
    return _displayValueFromMap(item);
  }
  if (item is Map) {
    return _displayValueFromMap(
      item.map(
        (dynamic key, dynamic value) =>
            MapEntry<String, dynamic>(key.toString(), value),
      ),
    );
  }
  return item?.toString() ?? '';
}

String _displayValueFromMap(Map<String, dynamic> item) {
  const List<String> preferredKeys = <String>[
    'panel_name',
    'panelName',
    'name',
    'panel_code',
    'panelCode',
    'code',
    'id',
  ];
  for (final String key in preferredKeys) {
    final String value = item[key]?.toString().trim() ?? '';
    if (value.isNotEmpty) {
      return value;
    }
  }
  return item.toString();
}

int? _nullableIntValue(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '');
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

bool _boolValue(dynamic value, {required bool fallback}) {
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  final String normalized = value?.toString().trim().toLowerCase() ?? '';
  if (normalized == 'true' || normalized == '1') {
    return true;
  }
  if (normalized == 'false' || normalized == '0') {
    return false;
  }
  return fallback;
}
