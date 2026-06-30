import 'package:flutter/foundation.dart';
import 'package:production_system_online/app/state/app_session_controller.dart';
import 'package:production_system_online/features/production/0_data/models/production_product_stage_flow_option.dart';
import 'package:production_system_online/features/production/0_data/models/warehouse_line.dart';
import 'package:production_system_online/core/rbac/route_access.dart';
import 'package:production_system_online/core/rbac/route_access_service.dart';
import 'package:production_system_online/features/production/0_data/data_sources/production_order_remote_data_source.dart';
import 'package:production_system_online/features/production/0_data/models/production_cutting_job.dart';
import 'package:production_system_online/features/production/0_data/models/production_item_timeline_event.dart';
import 'package:production_system_online/features/production/0_data/models/production_item_stage_summary.dart';
import 'package:production_system_online/features/production/0_data/models/production_order_detail.dart';
import 'package:production_system_online/features/production/0_data/models/production_order_summary.dart';
import 'package:production_system_online/features/production/0_data/models/production_order_upsert_input.dart';
import 'package:production_system_online/features/production/0_data/models/production_packing_temp_bin.dart';
import 'package:production_system_online/features/production/0_data/models/production_rejected_item.dart';
import 'package:production_system_online/features/production/0_data/models/production_stage_rejection_panel.dart';
import 'package:production_system_online/features/production/0_data/models/production_sync_queue_entry.dart';
import 'package:production_system_online/features/production/0_data/models/production_unit_item.dart';
import 'package:production_system_online/features/production/0_data/models/production_line_assignment_payload.dart';
import 'package:production_system_online/features/production/0_data/models/production_stage_queue_item.dart';
import 'package:production_system_online/features/production/0_data/models/warehouse_line_record.dart';
import 'package:production_system_online/features/production/1_domain/entities/production_stage_board_snapshot.dart';
import 'package:production_system_online/features/production/1_domain/helpers/production_stage_assignment_helpers.dart';
import 'package:production_system_online/features/production/1_domain/repositories/production_order_repository.dart';

class ProductionOrderRepositoryImpl implements ProductionOrderRepository {
  const ProductionOrderRepositoryImpl({
    required ProductionOrderRemoteDataSource remoteDataSource,
    required RouteAccessService routeAccessService,
    required AppSessionController sessionController,
  }) : _remoteDataSource = remoteDataSource,
       _routeAccessService = routeAccessService,
       _sessionController = sessionController;

  final ProductionOrderRemoteDataSource _remoteDataSource;
  final RouteAccessService _routeAccessService;
  final AppSessionController _sessionController;

  @override
  Future<ProductionStageBoardSnapshot> fetchProductionStageBoardSummary({
    required String warehouseId,
    required String stage,
  }) async {
    final bool canUpdate =
        _sessionController
            .routeAccessByPath[RouteAccessService.productionOrdersRoute]
            ?.canUpdate ??
        false;
    final bool canView =
        _sessionController
            .routeAccessByPath[RouteAccessService.productionOrdersRoute]
            ?.canView ??
        false;
    final ProductionStageBoardSnapshot snapshot = await _remoteDataSource
        .fetchProductionStageBoardSummary(
          warehouseId: warehouseId,
          stage: stage,
        );
    return ProductionStageBoardSnapshot(
      orders: snapshot.orders,
      itemsByDetailId: snapshot.itemsByDetailId,
      stageSummariesByDetailId: snapshot.stageSummariesByDetailId,
      warehouseLines: snapshot.warehouseLines,
      warehouseLineRecords: snapshot.warehouseLineRecords,
      canViewProductionOrders: canView,
      canUpdateProductionOrders: canUpdate,
    );
  }

  @override
  Future<List<ProductionOrderSummary>> fetchProductionOrders({
    required String warehouseId,
  }) {
    return _remoteDataSource.fetchProductionOrders(warehouseId: warehouseId);
  }

  @override
  Future<ProductionOrderDetail> fetchProductionOrderById({
    required String orderId,
  }) {
    return _remoteDataSource.fetchProductionOrderById(orderId: orderId);
  }

  @override
  Future<List<ProductionOrderDetail>> fetchProductionOrdersWithDetails({
    required String warehouseId,
  }) {
    return _remoteDataSource.fetchProductionOrdersWithDetails(
      warehouseId: warehouseId,
    );
  }

  @override
  Future<List<ProductionUnitItem>> fetchProductionItemsForDetails({
    required List<String> detailIds,
  }) {
    return _remoteDataSource.fetchProductionItemsForDetails(detailIds: detailIds);
  }

  @override
  Future<List<ProductionUnitItem>> fetchProductionItemsForDetail({
    required String detailId,
  }) {
    return _remoteDataSource.fetchProductionItemsForDetail(detailId: detailId);
  }

  @override
  Future<List<ProductionItemStageSummary>> fetchProductionItemStageSummaries({
    required String warehouseId,
  }) {
    return _remoteDataSource.fetchProductionItemStageSummaries(
      warehouseId: warehouseId,
    );
  }

  @override
  Future<List<ProductionStageRejectionPanel>> fetchStageRejectionPanels({
    required String productVariantId,
  }) {
    return _remoteDataSource.fetchStageRejectionPanels(
      productVariantId: productVariantId,
    );
  }

  @override
  Future<List<ProductionProductStageFlowOption>> fetchProductStageFlowOptions({
    required String productId,
  }) {
    return _remoteDataSource.fetchProductStageFlowOptions(productId: productId);
  }

  @override
  Future<List<ProductionResizeVariantOption>> fetchActiveProductVariants({
    required String productId,
  }) {
    return _remoteDataSource.fetchActiveProductVariants(productId: productId);
  }

  @override
  Future<List<WarehouseLine>> fetchWarehouseLinesForStage({
    required String warehouseId,
    required String stage,
  }) {
    return _remoteDataSource.fetchWarehouseLinesForStage(
      warehouseId: warehouseId,
      stage: stage,
    );
  }

  @override
  Future<List<WarehouseLineRecord>> getWarehouseLines({
    required List<String> warehouseIds,
  }) {
    return _remoteDataSource.getWarehouseLines(warehouseIds: warehouseIds);
  }

  @override
  Future<List<ProductionStageQueueItem>> getStageQueue({
    required String warehouseId,
    required String stageCode,
  }) {
    return _remoteDataSource.getStageQueue(
      warehouseId: warehouseId,
      stageCode: stageCode,
    );
  }

  @override
  Future<void> assignProductionOrderDetailLine({
    required ProductionLineAssignmentPayload payload,
  }) async {
    await _requireProductionOrdersAccess(
      warehouseId: payload.contextWarehouseId,
      allows: (RouteAccess access) => access.canUpdate,
      deniedMessage: 'You do not have permission to assign warehouse lines.',
    );
    await _validateWarehouseLineAssignment(
      detailId: payload.productionOrderDetailId,
      warehouseLineId: payload.warehouseLineId,
      contextWarehouseId: payload.contextWarehouseId,
    );
    await _remoteDataSource.assignProductionOrderDetailLine(payload: payload);
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<bool> productionOrderNumberExists({
    required String warehouseId,
    required String poNumber,
    String? excludeOrderId,
  }) {
    return _remoteDataSource.productionOrderNumberExists(
      warehouseId: warehouseId,
      poNumber: poNumber,
      excludeOrderId: excludeOrderId,
    );
  }

  @override
  Future<String> createProductionOrder({
    required ProductionOrderUpsertInput input,
  }) async {
    debugPrint(
      '[ProductionOrderCreate][Repository] create requested route=remote '
      'warehouse=${input.warehouseId} po=${input.poNumber} '
      'lines=${input.lines.length}',
    );
    await _requireProductionOrdersAccess(
      warehouseId: input.warehouseId,
      allows: (RouteAccess access) => access.canCreate,
      deniedMessage: 'You do not have permission to create production orders.',
    );
    final String orderId = await _remoteDataSource.createProductionOrder(
      input: input,
    );
    _sessionController.notifyProductionDataChanged();
    return orderId;
  }

  @override
  Future<void> updateProductionOrder({
    required String orderId,
    required ProductionOrderUpsertInput input,
  }) async {
    await _requireProductionOrdersAccess(
      warehouseId: input.warehouseId,
      allows: (RouteAccess access) => access.canUpdate,
      deniedMessage: 'You do not have permission to update production orders.',
    );
    await _remoteDataSource.updateProductionOrder(orderId: orderId, input: input);
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> deleteProductionOrder({
    required String orderId,
    required String contextWarehouseId,
  }) async {
    await _requireProductionOrdersAccess(
      warehouseId: contextWarehouseId,
      allows: (RouteAccess access) => access.canDelete,
      deniedMessage: 'You do not have permission to delete production orders.',
    );
    await _remoteDataSource.deleteProductionOrder(
      orderId: orderId,
      contextWarehouseId: contextWarehouseId,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> assignOrderToStage({
    required String orderId,
    required String stage,
    required String contextWarehouseId,
  }) async {
    await _requireProductionOrdersAccess(
      warehouseId: contextWarehouseId,
      allows: (RouteAccess access) => access.canUpdate,
      deniedMessage: 'You do not have permission to update production orders.',
    );
    await _remoteDataSource.assignOrderToStage(
      orderId: orderId,
      stage: stage,
      contextWarehouseId: contextWarehouseId,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> assignOrderLinesToStage({
    required String orderId,
    required String stage,
    required List<String> lineIds,
    required String contextWarehouseId,
  }) async {
    await _requireProductionOrdersAccess(
      warehouseId: contextWarehouseId,
      allows: (RouteAccess access) => access.canUpdate,
      deniedMessage: 'You do not have permission to update production orders.',
    );
    await _remoteDataSource.assignOrderLinesToStage(
      orderId: orderId,
      stage: stage,
      lineIds: lineIds,
      contextWarehouseId: contextWarehouseId,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> completeOrderStage({
    required String orderId,
    required String stage,
  }) async {
    await _remoteDataSource.completeOrderStage(orderId: orderId, stage: stage);
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> completeOrderLinesStage({
    required String orderId,
    required String stage,
    required List<String> lineIds,
    int? completedQuantity,
    List<String>? productionItemIds,
    String? nextWarehouseLineId,
    String queueType = 'normal',
  }) async {
    await _requireUpdateAccess();
    await _remoteDataSource.completeOrderLinesStage(
      orderId: orderId,
      stage: stage,
      lineIds: lineIds,
      completedQuantity: completedQuantity,
      productionItemIds: productionItemIds,
      nextWarehouseLineId: nextWarehouseLineId,
      queueType: queueType,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> assignWarehouseLineToDetail({
    required String detailId,
    required String warehouseLineId,
    required String stageCode,
    required String queueType,
    required String stageStatus,
    required String contextWarehouseId,
  }) async {
    await _requireProductionOrdersAccess(
      warehouseId: contextWarehouseId,
      allows: (RouteAccess access) => access.canUpdate,
      deniedMessage: 'You do not have permission to assign warehouse lines.',
    );
    await _validateWarehouseLineAssignment(
      detailId: detailId,
      warehouseLineId: warehouseLineId,
      contextWarehouseId: contextWarehouseId,
    );
    await _remoteDataSource.assignWarehouseLineToDetail(
      detailId: detailId,
      warehouseLineId: warehouseLineId,
      stageCode: stageCode,
      queueType: queueType,
      stageStatus: stageStatus,
      contextWarehouseId: contextWarehouseId,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> releaseWarehouseLineFromDetail({
    required String detailId,
    required String warehouseLineId,
    required String contextWarehouseId,
  }) async {
    await _requireProductionOrdersAccess(
      warehouseId: contextWarehouseId,
      allows: (RouteAccess access) => access.canUpdate,
      deniedMessage: 'You do not have permission to release warehouse lines.',
    );
    await _remoteDataSource.releaseWarehouseLineFromDetail(
      detailId: detailId,
      warehouseLineId: warehouseLineId,
      contextWarehouseId: contextWarehouseId,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<String> startCuttingDetails({
    required List<String> productionOrderDetailIds,
    required String warehouseLineId,
    required String stageCode,
    required num cpiNumber,
  }) async {
    await _requireUpdateAccess();
    final String message = await _remoteDataSource.startCuttingDetails(
      productionOrderDetailIds: productionOrderDetailIds,
      warehouseLineId: warehouseLineId,
      stageCode: stageCode,
      cpiNumber: cpiNumber,
    );
    _sessionController.notifyProductionDataChanged();
    return message;
  }

  @override
  Future<List<ProductionCuttingJob>> fetchCuttingJobs({
    required String warehouseId,
  }) {
    return _remoteDataSource.fetchCuttingJobs(warehouseId: warehouseId);
  }

  @override
  Future<String> completeCuttingItem({
    required String productionOrderDetailId,
    required int completedQuantity,
  }) async {
    await _requireUpdateAccess();
    final String message = await _remoteDataSource.completeCuttingItem(
      productionOrderDetailId: productionOrderDetailId,
      completedQuantity: completedQuantity,
    );
    _sessionController.notifyProductionDataChanged();
    return message;
  }

  @override
  Future<String> closeCuttingJobShort({
    required String productionOrderDetailId,
  }) async {
    await _requireUpdateAccess();
    final String message = await _remoteDataSource.closeCuttingJobShort(
      productionOrderDetailId: productionOrderDetailId,
    );
    _sessionController.notifyProductionDataChanged();
    return message;
  }

  @override
  Future<List<ProductionRejectedItem>> fetchRejectedItems({
    required String warehouseId,
  }) {
    return _remoteDataSource.fetchRejectedItems(warehouseId: warehouseId);
  }

  @override
  Future<List<ProductionItemTimelineEvent>> fetchProductionItemTimeline({
    required String productionItemId,
  }) {
    return _remoteDataSource.fetchProductionItemTimeline(
      productionItemId: productionItemId,
    );
  }

  @override
  Future<String> resizeRejectedItem({
    required String productionItemId,
    required String targetProductVariantId,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) async {
    await _requireUpdateAccess();
    final String message = await _remoteDataSource.resizeRejectedItem(
      productionItemId: productionItemId,
      targetProductVariantId: targetProductVariantId,
      returnStageId: returnStageId,
      requiredStageIds: requiredStageIds,
    );
    _sessionController.notifyProductionDataChanged();
    return message;
  }

  @override
  Future<String> recutRejectedItem({
    required String productionItemId,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) async {
    await _requireUpdateAccess();
    final String message = await _remoteDataSource.recutRejectedItem(
      productionItemId: productionItemId,
      returnStageId: returnStageId,
      requiredStageIds: requiredStageIds,
    );
    _sessionController.notifyProductionDataChanged();
    return message;
  }

  @override
  Future<String> combineRejectedItems({
    required String primaryProductionItemId,
    required String donorProductionItemId,
    required List<String> donorPanelKeys,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) async {
    await _requireUpdateAccess();
    final String message = await _remoteDataSource.combineRejectedItems(
      primaryProductionItemId: primaryProductionItemId,
      donorProductionItemId: donorProductionItemId,
      donorPanelKeys: donorPanelKeys,
      returnStageId: returnStageId,
      requiredStageIds: requiredStageIds,
    );
    _sessionController.notifyProductionDataChanged();
    return message;
  }

  @override
  Future<String> scrapRejectedItem({
    required String productionItemId,
    required String reason,
  }) async {
    await _requireUpdateAccess();
    final String message = await _remoteDataSource.scrapRejectedItem(
      productionItemId: productionItemId,
      reason: reason,
    );
    _sessionController.notifyProductionDataChanged();
    return message;
  }

  @override
  Future<void> holdProductionItem({
    required ProductionUnitItem item,
    required String reason,
  }) async {
    await _requireUpdateAccess();
    await _remoteDataSource.holdProductionItem(item: item, reason: reason);
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> sendProductionItemToStain({
    required ProductionUnitItem item,
    required String reason,
  }) async {
    await _requireUpdateAccess();
    await _remoteDataSource.sendProductionItemToStain(item: item, reason: reason);
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> returnProductionItemFromStain({
    required String productionItemId,
  }) async {
    await _requireUpdateAccess();
    await _remoteDataSource.returnProductionItemFromStain(
      productionItemId: productionItemId,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> rejectProductionItemFromStain({
    required String productionItemId,
    String? reason,
  }) async {
    await _requireUpdateAccess();
    await _remoteDataSource.rejectProductionItemFromStain(
      productionItemId: productionItemId,
      reason: reason,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> inspectProductionQcItem({
    required ProductionUnitItem item,
    required String resolution,
    String? returnStageId,
  }) async {
    await _requireUpdateAccess();
    await _remoteDataSource.inspectProductionQcItem(
      item: item,
      resolution: resolution,
      returnStageId: returnStageId,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> completeRedoProductionItem({
    required ProductionUnitItem item,
  }) async {
    await _requireUpdateAccess();
    await _remoteDataSource.completeRedoProductionItem(item: item);
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<String> rejectProductionStageItem({
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String reason,
    required List<RejectedPanelDraft> rejectedPanels,
  }) async {
    await _requireUpdateAccess();
    final String message = await _remoteDataSource.rejectProductionStageItem(
      productionOrderDetailId: productionOrderDetailId,
      itemIdentifier: itemIdentifier,
      reason: reason,
      rejectedPanels: rejectedPanels,
    );
    _sessionController.notifyProductionDataChanged();
    return message;
  }

  @override
  Future<void> passRemainingQcStage({
    required String productionOrderDetailId,
  }) async {
    await _requireUpdateAccess();
    await _remoteDataSource.passRemainingQcStage(
      productionOrderDetailId: productionOrderDetailId,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> resolveHeldItem({
    required String productionItemId,
    required String resolution,
    String? reason,
  }) async {
    await _requireUpdateAccess();
    await _remoteDataSource.resolveHeldItem(
      productionItemId: productionItemId,
      resolution: resolution,
      reason: reason,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> packProductionItemIntoOpenBin({
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String openBinId,
  }) async {
    await _requireUpdateAccess();
    await _remoteDataSource.packProductionItemIntoOpenBin(
      productionOrderDetailId: productionOrderDetailId,
      itemIdentifier: itemIdentifier,
      openBinId: openBinId,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<ProductionPackingTempBinSummary> stagePackingItemInTempBin({
    required String productionOrderDetailId,
    required String itemIdentifier,
  }) async {
    await _requireUpdateAccess();
    final ProductionPackingTempBinSummary summary = await _remoteDataSource
        .stagePackingItemInTempBin(
          productionOrderDetailId: productionOrderDetailId,
          itemIdentifier: itemIdentifier,
        );
    _sessionController.notifyProductionDataChanged();
    return summary;
  }

  @override
  Future<ProductionPackingTempBinSummary?> getActivePackingTempBin({
    required String productionOrderDetailId,
  }) {
    return _remoteDataSource.getActivePackingTempBin(
      productionOrderDetailId: productionOrderDetailId,
    );
  }

  @override
  Future<List<ProductionPackingTempBinItemRecord>> getPackingTempBinItems({
    required String warehouseId,
  }) {
    return _remoteDataSource.getPackingTempBinItems(warehouseId: warehouseId);
  }

  @override
  Future<String> transferPackingTempBinToOpenBin({
    required String tempBinId,
    required String openBinId,
  }) async {
    await _requireUpdateAccess();
    final String message = await _remoteDataSource.transferPackingTempBinToOpenBin(
      tempBinId: tempBinId,
      openBinId: openBinId,
    );
    _sessionController.notifyProductionDataChanged();
    return message;
  }

  @override
  Future<void> syncOfflineSnapshot({
    required String accountId,
    required String warehouseId,
  }) async {
    // Online-only: no local snapshot sync.
  }

  @override
  Future<void> syncPendingProductionActions({
    required String accountId,
    required String warehouseId,
    void Function(String tableName)? onTableSyncing,
  }) async {
    // Online-only: mutations are applied immediately via RPCs.
  }

  @override
  Future<int> countPendingProductionActions({required String warehouseId}) async {
    return 0;
  }

  @override
  Future<int> countPendingProductionSyncRows({required String warehouseId}) async {
    return 0;
  }

  @override
  Future<List<ProductionSyncQueueEntry>> loadPendingProductionActions({
    required String warehouseId,
  }) async {
    return const <ProductionSyncQueueEntry>[];
  }

  Future<void> _validateWarehouseLineAssignment({
    required String detailId,
    required String warehouseLineId,
    required String contextWarehouseId,
  }) async {
    final String normalizedWarehouseLineId = warehouseLineId.trim();
    if (normalizedWarehouseLineId.isEmpty) {
      throw StateError('Select a warehouse line before assigning.');
    }

    final List<WarehouseLineRecord> lineRecords = await _remoteDataSource
        .getWarehouseLines(warehouseIds: <String>[contextWarehouseId]);

    WarehouseLineRecord? selectedLine;
    for (final WarehouseLineRecord line in lineRecords) {
      if (line.id == normalizedWarehouseLineId) {
        selectedLine = line;
        break;
      }
    }
    if (selectedLine == null) {
      return;
    }

    final String? currentlyAssignedLineId = await _remoteDataSource
        .fetchAssignedWarehouseLineIdForDetail(detailId: detailId);
    validateWarehouseLineAvailabilityForAssignment(
      line: selectedLine,
      currentlyAssignedLineId: currentlyAssignedLineId,
    );
  }

  Future<void> _requireUpdateAccess() async {
    final String? warehouseId = _sessionController.selectedWarehouse?.id;
    await _requireProductionOrdersAccess(
      warehouseId: warehouseId ?? '',
      allows: (RouteAccess access) => access.canUpdate,
      deniedMessage: 'You do not have permission to update production orders.',
    );
    if (warehouseId == null || warehouseId.isEmpty) {
      throw StateError('Select a warehouse before updating production.');
    }
  }

  Future<void> _requireProductionOrdersAccess({
    required String warehouseId,
    required bool Function(RouteAccess access) allows,
    required String deniedMessage,
  }) {
    return _routeAccessService.requireAccess(
      route: RouteAccessService.productionOrdersRoute,
      warehouseId: warehouseId,
      allows: allows,
      deniedMessage: deniedMessage,
    );
  }
}
