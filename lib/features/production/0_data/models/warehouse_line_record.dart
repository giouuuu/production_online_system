class WarehouseLineRecord {
  const WarehouseLineRecord({
    required this.id,
    required this.warehouseId,
    required this.name,
    required this.productionStageId,
    required this.stageCode,
    required this.stageName,
    required this.createdAt,
    required this.updatedAt,
    required this.createdBy,
    required this.isWorking,
  });

  final String id;
  final String warehouseId;
  final String name;
  final String? productionStageId;
  final String? stageCode;
  final String? stageName;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? createdBy;
  final bool isWorking;

  factory WarehouseLineRecord.fromRpcMap(Map<String, dynamic> map) {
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
      final String value = readString(keys);
      return value.isEmpty ? null : value;
    }

    DateTime readDateTime(List<String> keys) {
      for (final String key in keys) {
        final dynamic value = map[key];
        if (value is DateTime) {
          return value;
        }
        if (value is String && value.trim().isNotEmpty) {
          final DateTime? parsed = DateTime.tryParse(value);
          if (parsed != null) {
            return parsed;
          }
        }
      }
      return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }

    bool readBool(List<String> keys) {
      for (final String key in keys) {
        final dynamic value = map[key];
        if (value is bool) {
          return value;
        }
        if (value is num) {
          return value != 0;
        }
        if (value is String) {
          final String normalized = value.trim().toLowerCase();
          if (normalized == 'true' || normalized == 't' || normalized == '1') {
            return true;
          }
          if (normalized == 'false' ||
              normalized == 'f' ||
              normalized == '0') {
            return false;
          }
        }
      }
      return false;
    }

    return WarehouseLineRecord(
      id: readString(<String>['id']),
      warehouseId: readString(<String>['warehouse_id', 'warehouseId']),
      name: readString(<String>['name'], fallback: 'Unnamed Line'),
      productionStageId: readNullableString(
        <String>['production_stage_id', 'productionStageId'],
      ),
      stageCode: readNullableString(<String>['stage_code', 'stageCode']),
      stageName: readNullableString(<String>['stage_name', 'stageName']),
      createdAt: readDateTime(<String>['created_at', 'createdAt']),
      updatedAt: readDateTime(<String>['updated_at', 'updatedAt']),
      createdBy: readNullableString(<String>['created_by', 'createdBy']),
      isWorking: readBool(<String>['is_working', 'isWorking']),
    );
  }
}
