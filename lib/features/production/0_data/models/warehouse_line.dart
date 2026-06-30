class WarehouseLine {
  const WarehouseLine({
    required this.isDeleted,
    required this.isSynced,
    this.syncAction,
    required this.localUpdatedAt,
    this.lastSyncedAt,
    required this.id,
    required this.warehouseId,
    required this.name,
    this.productionStageId,
    this.createdAt,
    this.updatedAt,
    this.createdBy,
  });

  final bool isDeleted;
  final bool isSynced;
  final String? syncAction;
  final DateTime localUpdatedAt;
  final DateTime? lastSyncedAt;
  final String id;
  final String warehouseId;
  final String name;
  final String? productionStageId;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? createdBy;
}
