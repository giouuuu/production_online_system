import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_storage_zone.dart';

class WarehouseDashboardSnapshot {
  const WarehouseDashboardSnapshot({
    required this.id,
    required this.code,
    required this.name,
    required this.isActive,
    required this.createdAt,
    required this.xCoordinate,
    required this.yCoordinate,
    required this.productCount,
    required this.warehouseLineCount,
    required this.openBinCount,
    required this.productionOrderCount,
    required this.notificationCount,
    required this.deviceCount,
  });

  final String id;
  final String code;
  final String name;
  final bool isActive;
  final DateTime? createdAt;
  final double? xCoordinate;
  final double? yCoordinate;
  final int productCount;
  final int warehouseLineCount;
  final int openBinCount;
  final int productionOrderCount;
  final int notificationCount;
  final int deviceCount;
}

class WarehouseDashboardLineRecord {
  const WarehouseDashboardLineRecord({
    required this.id,
    required this.warehouseId,
    required this.name,
    required this.reference,
    required this.stageCode,
    required this.stageName,
    required this.createdAt,
    required this.updatedAt,
    required this.isWorking,
  });

  final String id;
  final String warehouseId;
  final String name;
  final String reference;
  final String? stageCode;
  final String? stageName;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool isWorking;

  String get statusLabel => isWorking ? 'Working' : 'Available';

  String get shortBadge {
    final List<String> tokens = name
        .split(RegExp(r'\s+'))
        .where((String token) => token.isNotEmpty)
        .toList();
    if (tokens.isEmpty) {
      return reference.substring(0, reference.length.clamp(0, 2));
    }

    if (tokens.length == 1) {
      return tokens.first
          .substring(0, tokens.first.length.clamp(0, 2))
          .toUpperCase();
    }

    return '${tokens.first[0]}${tokens[1][0]}'.toUpperCase();
  }
}

class WarehouseZoneTabSnapshot {
  const WarehouseZoneTabSnapshot({
    required this.zoneType,
    required this.groups,
  });

  final WarehouseZoneType zoneType;
  final List<WarehouseStorageZoneGroupRecord> groups;
}
