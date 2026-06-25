import 'package:production_inventory_system/core/local/app_local_database.dart'
    show WarehouseLine;
import 'package:production_inventory_system/features/production/0_data/models/production_item_stage_summary.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_order_detail.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_unit_item.dart';
import 'package:production_inventory_system/features/production/0_data/models/warehouse_line_record.dart';

class ProductionStageBoardSnapshot {
  const ProductionStageBoardSnapshot({
    required this.orders,
    required this.itemsByDetailId,
    required this.warehouseLines,
    this.stageSummariesByDetailId =
        const <String, ProductionItemStageSummary>{},
    this.warehouseLineRecords = const <WarehouseLineRecord>[],
    this.canViewProductionOrders = true,
    this.canUpdateProductionOrders = false,
  });

  final List<ProductionOrderDetail> orders;
  final Map<String, List<ProductionUnitItem>> itemsByDetailId;
  final List<WarehouseLine> warehouseLines;
  final Map<String, ProductionItemStageSummary> stageSummariesByDetailId;
  final List<WarehouseLineRecord> warehouseLineRecords;
  final bool canViewProductionOrders;
  final bool canUpdateProductionOrders;
}
