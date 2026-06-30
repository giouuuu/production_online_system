import 'package:production_system_online/features/production/0_data/models/production_order_detail.dart';
import 'package:production_system_online/features/production/0_data/models/production_order_summary.dart';
import 'package:production_system_online/features/production/0_data/models/production_order_upsert_input.dart';
import 'package:production_system_online/features/production/0_data/models/production_cutting_job.dart';
import 'package:production_system_online/features/production/0_data/models/production_item_timeline_event.dart';
import 'package:production_system_online/features/production/0_data/models/production_item_stage_summary.dart';
import 'package:production_system_online/features/production/0_data/models/production_line_assignment_payload.dart';
import 'package:production_system_online/features/production/0_data/models/production_packing_temp_bin.dart';
import 'package:production_system_online/features/production/0_data/models/production_rejected_item.dart';
import 'package:production_system_online/features/production/0_data/models/production_stage_queue_item.dart';
import 'package:production_system_online/features/production/0_data/models/production_stage_rejection_panel.dart';
import 'package:production_system_online/features/production/0_data/models/production_sync_queue_entry.dart';
import 'package:production_system_online/features/production/0_data/models/production_unit_item.dart';
import 'package:production_system_online/features/production/0_data/models/warehouse_line_record.dart';
import 'package:production_system_online/features/production/0_data/models/production_product_stage_flow_option.dart';
import 'package:production_system_online/features/production/0_data/models/warehouse_line.dart';
import 'package:production_system_online/features/production/1_domain/entities/production_stage_board_snapshot.dart';
import 'package:production_system_online/features/production/1_domain/repositories/production_order_repository.dart';

class ProductionOrderService {
  const ProductionOrderService({required ProductionOrderRepository repository})
    : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<ProductionStageBoardSnapshot> fetchProductionStageBoardSummary({
    required String warehouseId,
    required String stage,
  }) {
    return _repository.fetchProductionStageBoardSummary(
      warehouseId: warehouseId,
      stage: stage,
    );
  }

  Future<List<ProductionOrderSummary>> fetchProductionOrders({
    required String warehouseId,
  }) {
    return _repository.fetchProductionOrders(warehouseId: warehouseId);
  }

  Future<ProductionOrderDetail> fetchProductionOrderById({
    required String orderId,
  }) {
    return _repository.fetchProductionOrderById(orderId: orderId);
  }

  Future<List<ProductionOrderDetail>> fetchProductionOrdersWithDetails({
    required String warehouseId,
  }) {
    return _repository.fetchProductionOrdersWithDetails(
      warehouseId: warehouseId,
    );
  }

  Future<List<ProductionUnitItem>> fetchProductionItemsForDetails({
    required List<String> detailIds,
  }) {
    return _repository.fetchProductionItemsForDetails(detailIds: detailIds);
  }

  Future<List<ProductionUnitItem>> fetchProductionItemsForDetail({
    required String detailId,
  }) {
    return _repository.fetchProductionItemsForDetail(detailId: detailId);
  }

  Future<List<ProductionItemStageSummary>> fetchProductionItemStageSummaries({
    required String warehouseId,
  }) {
    return _repository.fetchProductionItemStageSummaries(
      warehouseId: warehouseId,
    );
  }

  Future<List<ProductionStageRejectionPanel>> fetchStageRejectionPanels({
    required String productVariantId,
  }) {
    return _repository.fetchStageRejectionPanels(
      productVariantId: productVariantId,
    );
  }

  Future<List<ProductionProductStageFlowOption>> fetchProductStageFlowOptions({
    required String productId,
  }) {
    return _repository.fetchProductStageFlowOptions(productId: productId);
  }

  Future<List<ProductionResizeVariantOption>> fetchActiveProductVariants({
    required String productId,
  }) {
    return _repository.fetchActiveProductVariants(productId: productId);
  }

  Future<List<WarehouseLine>> fetchWarehouseLinesForStage({
    required String warehouseId,
    required String stage,
  }) {
    return _repository.fetchWarehouseLinesForStage(
      warehouseId: warehouseId,
      stage: stage,
    );
  }

  Future<List<WarehouseLineRecord>> getWarehouseLines({
    required List<String> warehouseIds,
  }) {
    return _repository.getWarehouseLines(warehouseIds: warehouseIds);
  }

  Future<List<ProductionStageQueueItem>> getStageQueue({
    required String warehouseId,
    required String stageCode,
  }) {
    return _repository.getStageQueue(
      warehouseId: warehouseId,
      stageCode: stageCode,
    );
  }

  Future<void> assignProductionOrderDetailLine({
    required ProductionLineAssignmentPayload payload,
  }) {
    return _repository.assignProductionOrderDetailLine(payload: payload);
  }

  Future<bool> productionOrderNumberExists({
    required String warehouseId,
    required String poNumber,
    String? excludeOrderId,
  }) {
    return _repository.productionOrderNumberExists(
      warehouseId: warehouseId,
      poNumber: poNumber,
      excludeOrderId: excludeOrderId,
    );
  }

  Future<String> createProductionOrder({
    required ProductionOrderUpsertInput input,
  }) {
    return _repository.createProductionOrder(input: input);
  }

  Future<void> updateProductionOrder({
    required String orderId,
    required ProductionOrderUpsertInput input,
  }) {
    return _repository.updateProductionOrder(orderId: orderId, input: input);
  }

  Future<void> deleteProductionOrder({
    required String orderId,
    required String contextWarehouseId,
  }) {
    return _repository.deleteProductionOrder(
      orderId: orderId,
      contextWarehouseId: contextWarehouseId,
    );
  }

  Future<void> assignOrderToStage({
    required String orderId,
    required String stage,
    required String contextWarehouseId,
  }) {
    return _repository.assignOrderToStage(
      orderId: orderId,
      stage: stage,
      contextWarehouseId: contextWarehouseId,
    );
  }

  Future<void> assignOrderLinesToStage({
    required String orderId,
    required String stage,
    required List<String> lineIds,
    required String contextWarehouseId,
  }) {
    return _repository.assignOrderLinesToStage(
      orderId: orderId,
      stage: stage,
      lineIds: lineIds,
      contextWarehouseId: contextWarehouseId,
    );
  }

  Future<void> completeOrderStage({
    required String orderId,
    required String stage,
  }) {
    return _repository.completeOrderStage(orderId: orderId, stage: stage);
  }

  Future<void> completeOrderLinesStage({
    required String orderId,
    required String stage,
    required List<String> lineIds,
    int? completedQuantity,
    List<String>? productionItemIds,
    String? nextWarehouseLineId,
    String queueType = 'normal',
  }) {
    return _repository.completeOrderLinesStage(
      orderId: orderId,
      stage: stage,
      lineIds: lineIds,
      completedQuantity: completedQuantity,
      productionItemIds: productionItemIds,
      nextWarehouseLineId: nextWarehouseLineId,
      queueType: queueType,
    );
  }

  Future<void> assignWarehouseLineToDetail({
    required String detailId,
    required String warehouseLineId,
    required String stageCode,
    required String queueType,
    required String stageStatus,
    required String contextWarehouseId,
  }) {
    return _repository.assignWarehouseLineToDetail(
      detailId: detailId,
      warehouseLineId: warehouseLineId,
      stageCode: stageCode,
      queueType: queueType,
      stageStatus: stageStatus,
      contextWarehouseId: contextWarehouseId,
    );
  }

  Future<void> releaseWarehouseLineFromDetail({
    required String detailId,
    required String warehouseLineId,
    required String contextWarehouseId,
  }) {
    return _repository.releaseWarehouseLineFromDetail(
      detailId: detailId,
      warehouseLineId: warehouseLineId,
      contextWarehouseId: contextWarehouseId,
    );
  }

  Future<List<ProductionCuttingJob>> fetchCuttingJobs({
    required String warehouseId,
  }) {
    return _repository.fetchCuttingJobs(warehouseId: warehouseId);
  }

  Future<String> completeCuttingItem({
    required String productionOrderDetailId,
    required int completedQuantity,
  }) {
    return _repository.completeCuttingItem(
      productionOrderDetailId: productionOrderDetailId,
      completedQuantity: completedQuantity,
    );
  }

  Future<String> closeCuttingJobShort({
    required String productionOrderDetailId,
  }) {
    return _repository.closeCuttingJobShort(
      productionOrderDetailId: productionOrderDetailId,
    );
  }

  Future<List<ProductionRejectedItem>> fetchRejectedItems({
    required String warehouseId,
  }) {
    return _repository.fetchRejectedItems(warehouseId: warehouseId);
  }

  Future<List<ProductionItemTimelineEvent>> fetchProductionItemTimeline({
    required String productionItemId,
  }) {
    return _repository.fetchProductionItemTimeline(
      productionItemId: productionItemId,
    );
  }

  Future<String> resizeRejectedItem({
    required String productionItemId,
    required String targetProductVariantId,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) {
    return _repository.resizeRejectedItem(
      productionItemId: productionItemId,
      targetProductVariantId: targetProductVariantId,
      returnStageId: returnStageId,
      requiredStageIds: requiredStageIds,
    );
  }

  Future<String> recutRejectedItem({
    required String productionItemId,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) {
    return _repository.recutRejectedItem(
      productionItemId: productionItemId,
      returnStageId: returnStageId,
      requiredStageIds: requiredStageIds,
    );
  }

  Future<String> combineRejectedItems({
    required String primaryProductionItemId,
    required String donorProductionItemId,
    required List<String> donorPanelKeys,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) {
    return _repository.combineRejectedItems(
      primaryProductionItemId: primaryProductionItemId,
      donorProductionItemId: donorProductionItemId,
      donorPanelKeys: donorPanelKeys,
      returnStageId: returnStageId,
      requiredStageIds: requiredStageIds,
    );
  }

  Future<String> scrapRejectedItem({
    required String productionItemId,
    required String reason,
  }) {
    return _repository.scrapRejectedItem(
      productionItemId: productionItemId,
      reason: reason,
    );
  }

  Future<void> holdProductionItem({
    required ProductionUnitItem item,
    required String reason,
  }) {
    return _repository.holdProductionItem(item: item, reason: reason);
  }

  Future<void> sendProductionItemToStain({
    required ProductionUnitItem item,
    required String reason,
  }) {
    return _repository.sendProductionItemToStain(item: item, reason: reason);
  }

  Future<void> returnProductionItemFromStain({
    required String productionItemId,
  }) {
    return _repository.returnProductionItemFromStain(
      productionItemId: productionItemId,
    );
  }

  Future<void> rejectProductionItemFromStain({
    required String productionItemId,
    String? reason,
  }) {
    return _repository.rejectProductionItemFromStain(
      productionItemId: productionItemId,
      reason: reason,
    );
  }

  Future<void> inspectProductionQcItem({
    required ProductionUnitItem item,
    required String resolution,
    String? returnStageId,
  }) {
    return _repository.inspectProductionQcItem(
      item: item,
      resolution: resolution,
      returnStageId: returnStageId,
    );
  }

  Future<void> completeRedoProductionItem({required ProductionUnitItem item}) {
    return _repository.completeRedoProductionItem(item: item);
  }

  Future<String> rejectProductionStageItem({
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String reason,
    required List<RejectedPanelDraft> rejectedPanels,
  }) {
    return _repository.rejectProductionStageItem(
      productionOrderDetailId: productionOrderDetailId,
      itemIdentifier: itemIdentifier,
      reason: reason,
      rejectedPanels: rejectedPanels,
    );
  }

  Future<void> passRemainingQcStage({required String productionOrderDetailId}) {
    return _repository.passRemainingQcStage(
      productionOrderDetailId: productionOrderDetailId,
    );
  }

  Future<ProductionPackingTempBinSummary> stagePackingItemInTempBin({
    required String productionOrderDetailId,
    required String itemIdentifier,
  }) {
    return _repository.stagePackingItemInTempBin(
      productionOrderDetailId: productionOrderDetailId,
      itemIdentifier: itemIdentifier,
    );
  }

  Future<ProductionPackingTempBinSummary?> getActivePackingTempBin({
    required String productionOrderDetailId,
  }) {
    return _repository.getActivePackingTempBin(
      productionOrderDetailId: productionOrderDetailId,
    );
  }

  Future<List<ProductionPackingTempBinItemRecord>> getPackingTempBinItems({
    required String warehouseId,
  }) {
    return _repository.getPackingTempBinItems(warehouseId: warehouseId);
  }

  Future<String> transferPackingTempBinToOpenBin({
    required String tempBinId,
    required String openBinId,
  }) {
    return _repository.transferPackingTempBinToOpenBin(
      tempBinId: tempBinId,
      openBinId: openBinId,
    );
  }

  Future<void> resolveHeldItem({
    required String productionItemId,
    required String resolution,
    String? reason,
  }) {
    return _repository.resolveHeldItem(
      productionItemId: productionItemId,
      resolution: resolution,
      reason: reason,
    );
  }

  Future<void> packProductionItemIntoOpenBin({
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String openBinId,
  }) {
    return _repository.packProductionItemIntoOpenBin(
      productionOrderDetailId: productionOrderDetailId,
      itemIdentifier: itemIdentifier,
      openBinId: openBinId,
    );
  }

  Future<void> syncOfflineSnapshot({
    required String accountId,
    required String warehouseId,
  }) {
    return _repository.syncOfflineSnapshot(
      accountId: accountId,
      warehouseId: warehouseId,
    );
  }

  Future<void> syncPendingProductionActions({
    required String accountId,
    required String warehouseId,
    void Function(String tableName)? onTableSyncing,
  }) {
    return _repository.syncPendingProductionActions(
      accountId: accountId,
      warehouseId: warehouseId,
      onTableSyncing: onTableSyncing,
    );
  }

  Future<int> countPendingProductionActions({required String warehouseId}) {
    return _repository.countPendingProductionActions(warehouseId: warehouseId);
  }

  Future<int> countPendingProductionSyncRows({required String warehouseId}) {
    return _repository.countPendingProductionSyncRows(warehouseId: warehouseId);
  }

  Future<List<ProductionSyncQueueEntry>> loadPendingProductionActions({
    required String warehouseId,
  }) {
    return _repository.loadPendingProductionActions(warehouseId: warehouseId);
  }
}
