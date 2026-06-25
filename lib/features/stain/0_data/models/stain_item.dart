class StainItem {
  const StainItem({
    required this.id,
    required this.poNumber,
    required this.lineNumber,
    required this.productName,
    required this.sku,
    required this.unitNumber,
    required this.serialCode,
    required this.reason,
    required this.status,
    required this.currentStageName,
    required this.taggedAt,
  });

  final String id;
  final String poNumber;
  final int? lineNumber;
  final String productName;
  final String sku;
  final int? unitNumber;
  final String? serialCode;
  final String? reason;
  final String status;
  final String? currentStageName;
  final DateTime? taggedAt;

  String get displayId => serialCode?.trim().isNotEmpty == true
      ? serialCode!
      : id.length <= 8
      ? id
      : id.substring(0, 8);

  String get lineLabel =>
      lineNumber == null ? 'Unassigned line' : 'Line $lineNumber';

  factory StainItem.fromMap(Map<String, dynamic> map) {
    int? readInt(List<String> keys) {
      for (final String key in keys) {
        final dynamic value = map[key];
        if (value is int) {
          return value;
        }
        if (value is String) {
          return int.tryParse(value);
        }
      }
      return null;
    }

    String readString(List<String> keys, {String fallback = ''}) {
      for (final String key in keys) {
        final dynamic value = map[key];
        if (value is String && value.trim().isNotEmpty) {
          return value.trim();
        }
      }
      return fallback;
    }

    String? readNullableString(List<String> keys) {
      for (final String key in keys) {
        final dynamic value = map[key];
        if (value is String && value.trim().isNotEmpty) {
          return value.trim();
        }
      }
      return null;
    }

    DateTime? readDateTime(List<String> keys) {
      for (final String key in keys) {
        final dynamic value = map[key];
        if (value is String && value.isNotEmpty) {
          return DateTime.tryParse(value);
        }
        if (value is DateTime) {
          return value;
        }
      }
      return null;
    }

    return StainItem(
      id: readString(<String>[
        'id',
        'itemId',
        'productionUnitItemId',
        'production_unit_item_id',
      ]),
      poNumber: readString(<String>[
        'poNumber',
        'po_number',
        'orderNumber',
        'productionOrderNumber',
      ], fallback: 'Unknown PO'),
      lineNumber: readInt(<String>['lineNumber', 'line_number']),
      productName: readString(<String>[
        'productName',
        'product_name',
      ], fallback: 'Unknown product'),
      sku: readString(<String>['sku'], fallback: 'No SKU'),
      unitNumber: readInt(<String>['unitNumber', 'unit_number']),
      serialCode: readNullableString(<String>['serialCode', 'serial_code']),
      reason: readNullableString(<String>[
        'stainReason',
        'stain_reason',
        'reason',
        'holdReason',
      ]),
      status: readString(<String>[
        'status',
        'itemStatus',
        'stageStatus',
        'stage_status',
      ], fallback: 'pending'),
      currentStageName: readNullableString(<String>[
        'currentStageName',
        'current_stage_name',
        'assignedStage',
      ]),
      taggedAt: readDateTime(<String>[
        'stainTaggedAt',
        'stain_tagged_at',
        'createdAt',
        'created_at',
      ]),
    );
  }
}
