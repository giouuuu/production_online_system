import 'package:production_system_online/features/production/0_data/models/warehouse_line.dart';
import 'package:production_system_online/features/production/0_data/models/production_cutting_job.dart';
import 'package:production_system_online/features/production/0_data/models/production_item_timeline_event.dart';
import 'package:production_system_online/features/production/0_data/models/production_item_stage_summary.dart';
import 'package:production_system_online/features/production/0_data/models/production_order_detail.dart';
import 'package:production_system_online/features/production/0_data/models/production_order_summary.dart';
import 'package:production_system_online/features/production/0_data/models/production_order_upsert_input.dart';
import 'package:production_system_online/features/production/0_data/models/production_packing_temp_bin.dart';
import 'package:production_system_online/features/production/0_data/models/production_rejected_item.dart';
import 'package:production_system_online/features/production/0_data/models/production_product_stage_flow_option.dart';
import 'package:production_system_online/features/production/0_data/models/production_stage_rejection_panel.dart';
import 'package:production_system_online/features/production/0_data/models/production_sync_queue_entry.dart';
import 'package:production_system_online/features/production/0_data/models/production_unit_item.dart';
import 'package:production_system_online/features/production/0_data/models/production_line_assignment_payload.dart';
import 'package:production_system_online/features/production/0_data/models/production_stage_queue_item.dart';
import 'package:production_system_online/features/production/0_data/models/warehouse_line_record.dart';
import 'package:production_system_online/features/production/1_domain/entities/production_stage_board_snapshot.dart';

abstract class ProductionOrderRepository {
  Future<ProductionStageBoardSnapshot> fetchProductionStageBoardSummary({
    required String warehouseId,
    required String stage,
  });

  Future<List<ProductionOrderSummary>> fetchProductionOrders({
    required String warehouseId,
  });

  Future<ProductionOrderDetail> fetchProductionOrderById({
    required String orderId,
  });

  Future<List<ProductionOrderDetail>> fetchProductionOrdersWithDetails({
    required String warehouseId,
  });

  Future<List<ProductionUnitItem>> fetchProductionItemsForDetails({
    required List<String> detailIds,
  });

  Future<List<ProductionUnitItem>> fetchProductionItemsForDetail({
    required String detailId,
  });

  Future<List<ProductionItemStageSummary>> fetchProductionItemStageSummaries({
    required String warehouseId,
  });

  Future<List<ProductionStageRejectionPanel>> fetchStageRejectionPanels({
    required String productVariantId,
  });

  Future<List<ProductionProductStageFlowOption>> fetchProductStageFlowOptions({
    required String productId,
  });

  Future<List<ProductionResizeVariantOption>> fetchActiveProductVariants({
    required String productId,
  });

  Future<List<WarehouseLine>> fetchWarehouseLinesForStage({
    required String warehouseId,
    required String stage,
  });

  Future<List<WarehouseLineRecord>> getWarehouseLines({
    required List<String> warehouseIds,
  });

  Future<List<ProductionStageQueueItem>> getStageQueue({
    required String warehouseId,
    required String stageCode,
  });

  Future<void> assignProductionOrderDetailLine({
    required ProductionLineAssignmentPayload payload,
  });

  Future<bool> productionOrderNumberExists({
    required String warehouseId,
    required String poNumber,
    String? excludeOrderId,
  });

  Future<String> createProductionOrder({
    required ProductionOrderUpsertInput input,
  });

  Future<void> updateProductionOrder({
    required String orderId,
    required ProductionOrderUpsertInput input,
  });

  Future<void> deleteProductionOrder({
    required String orderId,
    required String contextWarehouseId,
  });

  Future<void> assignOrderToStage({
    required String orderId,
    required String stage,
    required String contextWarehouseId,
  });

  Future<void> assignOrderLinesToStage({
    required String orderId,
    required String stage,
    required List<String> lineIds,
    required String contextWarehouseId,
  });

  Future<void> completeOrderStage({
    required String orderId,
    required String stage,
  });

  Future<void> completeOrderLinesStage({
    required String orderId,
    required String stage,
    required List<String> lineIds,
    int? completedQuantity,
    List<String>? productionItemIds,
    String? nextWarehouseLineId,
    String queueType = 'normal',
  });

  Future<void> assignWarehouseLineToDetail({
    required String detailId,
    required String warehouseLineId,
    required String stageCode,
    required String queueType,
    required String stageStatus,
    required String contextWarehouseId,
  });

  Future<void> releaseWarehouseLineFromDetail({
    required String detailId,
    required String warehouseLineId,
    required String contextWarehouseId,
  });

  Future<String> startCuttingDetails({
    required List<String> productionOrderDetailIds,
    required String warehouseLineId,
    required String stageCode,
    required num cpiNumber,
  });

  Future<List<ProductionCuttingJob>> fetchCuttingJobs({
    required String warehouseId,
  });

  Future<String> completeCuttingItem({
    required String productionOrderDetailId,
    required int completedQuantity,
  });

  Future<String> closeCuttingJobShort({
    required String productionOrderDetailId,
  });

  Future<List<ProductionRejectedItem>> fetchRejectedItems({
    required String warehouseId,
  });

  Future<List<ProductionItemTimelineEvent>> fetchProductionItemTimeline({
    required String productionItemId,
  });

  Future<String> resizeRejectedItem({
    required String productionItemId,
    required String targetProductVariantId,
    required String returnStageId,
    required List<String> requiredStageIds,
  });

  Future<String> recutRejectedItem({
    required String productionItemId,
    required String returnStageId,
    required List<String> requiredStageIds,
  });

  Future<String> combineRejectedItems({
    required String primaryProductionItemId,
    required String donorProductionItemId,
    required List<String> donorPanelKeys,
    required String returnStageId,
    required List<String> requiredStageIds,
  });

  Future<String> scrapRejectedItem({
    required String productionItemId,
    required String reason,
  });

  Future<void> holdProductionItem({
    required ProductionUnitItem item,
    required String reason,
  });

  Future<void> sendProductionItemToStain({
    required ProductionUnitItem item,
    required String reason,
  });

  Future<void> returnProductionItemFromStain({
    required String productionItemId,
  });

  Future<void> rejectProductionItemFromStain({
    required String productionItemId,
    String? reason,
  });

  Future<void> inspectProductionQcItem({
    required ProductionUnitItem item,
    required String resolution,
    String? returnStageId,
  });

  Future<void> completeRedoProductionItem({required ProductionUnitItem item});

  Future<String> rejectProductionStageItem({
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String reason,
    required List<RejectedPanelDraft> rejectedPanels,
  });

  Future<void> passRemainingQcStage({required String productionOrderDetailId});

  Future<void> resolveHeldItem({
    required String productionItemId,
    required String resolution,
    String? reason,
  });

  Future<void> packProductionItemIntoOpenBin({
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String openBinId,
  });

  Future<ProductionPackingTempBinSummary> stagePackingItemInTempBin({
    required String productionOrderDetailId,
    required String itemIdentifier,
  });

  Future<ProductionPackingTempBinSummary?> getActivePackingTempBin({
    required String productionOrderDetailId,
  });

  Future<List<ProductionPackingTempBinItemRecord>> getPackingTempBinItems({
    required String warehouseId,
  });

  Future<String> transferPackingTempBinToOpenBin({
    required String tempBinId,
    required String openBinId,
  });

  Future<void> syncOfflineSnapshot({
    required String accountId,
    required String warehouseId,
  });

  Future<void> syncPendingProductionActions({
    required String accountId,
    required String warehouseId,
    void Function(String tableName)? onTableSyncing,
  });

  Future<int> countPendingProductionActions({required String warehouseId});

  Future<int> countPendingProductionSyncRows({required String warehouseId});

  Future<List<ProductionSyncQueueEntry>> loadPendingProductionActions({
    required String warehouseId,
  });
}
