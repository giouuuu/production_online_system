class ProductionSyncQueueEntry {
  const ProductionSyncQueueEntry({
    required this.id,
    required this.accountId,
    required this.warehouseId,
    required this.actionType,
    required this.entityId,
    required this.status,
    required this.errorMessage,
    required this.createdAt,
    required this.syncedAt,
    required this.updatedAt,
  });

  final String id;
  final String accountId;
  final String warehouseId;
  final String actionType;
  final String? entityId;
  final String status;
  final String? errorMessage;
  final DateTime? createdAt;
  final DateTime? syncedAt;
  final DateTime? updatedAt;

  bool get isPending => status == 'pending';
  bool get isFailed => status == 'failed';
  bool get isSyncing => status == 'syncing';

  String get actionLabel {
    switch (actionType) {
      case 'complete_order_lines_stage':
        return 'Complete stage';
      case 'assign_warehouse_line':
        return 'Assign line';
      case 'hold_production_item':
        return 'Hold item';
      case 'send_production_item_to_stain':
        return 'Send to stain';
      case 'inspect_production_qc_item':
        return 'Inspect QC item';
      case 'complete_redo_production_item':
        return 'Complete redo';
      case 'reject_production_stage_item':
        return 'Reject item';
      case 'resize_rejected_item':
        return 'Resize rejected item';
      case 'recut_rejected_item':
        return 'Recut rejected item';
      case 'combine_rejected_items':
        return 'Combine rejected items';
      case 'scrap_rejected_item':
        return 'Scrap rejected item';
      case 'pass_remaining_qc_stage':
        return 'Pass remaining QC';
      case 'resolve_held_item':
        return 'Resolve hold';
      case 'pack_production_item_into_open_bin':
        return 'Pack item';
      case 'start_cutting_details':
        return 'Start cutting';
      case 'complete_cutting_item':
        return 'Complete cutting';
      case 'close_cutting_job_short':
        return 'Close cutting short';
      case 'transfer_packing_temp_bin_to_open_bin':
        return 'Transfer temp bin';
      case 'warehouse_update_storage_bin':
        return 'Update storage bin';
      case 'warehouse_assign_pick_zone_variant':
        return 'Assign pick variant';
      case 'warehouse_move_open_bin_to_bulk_zone':
        return 'Move bin to bulk';
      case 'warehouse_replenish_pick_zone_from_bulk':
        return 'Replenish pick zone';
      case 'warehouse_manual_add_production_items':
        return 'Manual add items';
      case 'warehouse_manual_add_bulk_entries':
        return 'Manual add bulk';
      default:
        return actionType;
    }
  }
}
