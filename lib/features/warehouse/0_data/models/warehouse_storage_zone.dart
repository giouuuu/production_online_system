enum WarehouseZoneType { openBin, pickZone, bulkZone }

extension WarehouseZoneTypeX on WarehouseZoneType {
  String get dbValue => switch (this) {
    WarehouseZoneType.openBin => 'open_bin',
    WarehouseZoneType.pickZone => 'pick_zone',
    WarehouseZoneType.bulkZone => 'bulk_zone',
  };

  String get label => switch (this) {
    WarehouseZoneType.openBin => 'Open Bins',
    WarehouseZoneType.pickZone => 'Pick Zone',
    WarehouseZoneType.bulkZone => 'Bulk Zone',
  };

  String get singularLabel => switch (this) {
    WarehouseZoneType.openBin => 'Open Bin',
    WarehouseZoneType.pickZone => 'Pick Zone',
    WarehouseZoneType.bulkZone => 'Bulk Zone',
  };
}

class WarehouseBulkEntryRecord {
  const WarehouseBulkEntryRecord({
    required this.id,
    required this.entryCode,
    required this.quantity,
    required this.status,
    required this.productVariantId,
    required this.productVariantSku,
    required this.productVariantLabel,
    required this.createdAt,
  });

  final String id;
  final String entryCode;
  final int quantity;
  final String status;
  final String productVariantId;
  final String? productVariantSku;
  final String? productVariantLabel;
  final DateTime? createdAt;
}

class WarehouseStorageBinRecord {
  const WarehouseStorageBinRecord({
    required this.id,
    required this.warehouseId,
    required this.groupId,
    required this.rowIndex,
    required this.columnIndex,
    required this.cellLabel,
    required this.binCode,
    required this.isActive,
    required this.isOccupied,
    required this.packedItemCount,
    required this.maxItemCount,
    required this.currentProductVariantId,
    required this.currentProductVariantLabel,
    required this.currentProductionOrderDetailId,
    required this.bulkEntryCount,
    required this.bulkEntries,
    required this.note,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String warehouseId;
  final String groupId;
  final int rowIndex;
  final int columnIndex;
  final String cellLabel;
  final String binCode;
  final bool isActive;
  final bool isOccupied;
  final int packedItemCount;
  final int maxItemCount;
  final String? currentProductVariantId;
  final String? currentProductVariantLabel;
  final String? currentProductionOrderDetailId;
  final int bulkEntryCount;
  final List<WarehouseBulkEntryRecord> bulkEntries;
  final String? note;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isFull => packedItemCount >= maxItemCount;
  int get remainingCapacity => maxItemCount - packedItemCount;
}

class WarehouseStorageZoneGroupRecord {
  const WarehouseStorageZoneGroupRecord({
    required this.id,
    required this.warehouseId,
    required this.zoneType,
    required this.name,
    required this.labelPrefix,
    required this.rowsCount,
    required this.columnsCount,
    required this.createdAt,
    required this.updatedAt,
    required this.createdBy,
    required this.totalBins,
    required this.occupiedBins,
    required this.activeBins,
    required this.bins,
  });

  final String id;
  final String warehouseId;
  final WarehouseZoneType zoneType;
  final String name;
  final String labelPrefix;
  final int rowsCount;
  final int columnsCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? createdBy;
  final int totalBins;
  final int occupiedBins;
  final int activeBins;
  final List<WarehouseStorageBinRecord> bins;

  int get availableBins => activeBins - occupiedBins;
}

class WarehouseBinEventLogRecord {
  const WarehouseBinEventLogRecord({
    required this.id,
    required this.eventType,
    required this.quantity,
    required this.fromZoneType,
    required this.fromLabel,
    required this.toZoneType,
    required this.toLabel,
    required this.productVariantLabel,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final String eventType;
  final int quantity;
  final String? fromZoneType;
  final String? fromLabel;
  final String? toZoneType;
  final String? toLabel;
  final String? productVariantLabel;
  final String? note;
  final DateTime? createdAt;
}
