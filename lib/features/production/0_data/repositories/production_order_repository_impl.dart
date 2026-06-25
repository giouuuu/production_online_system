import 'package:flutter/foundation.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart'
    show WarehouseLine;
import 'package:production_inventory_system/core/rbac/route_access.dart';
import 'package:production_inventory_system/core/rbac/route_access_service.dart';
import 'package:production_inventory_system/features/production/0_data/data_sources/production_order_local_data_source.dart';
import 'package:production_inventory_system/features/production/0_data/data_sources/production_order_remote_data_source.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_cutting_job.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_item_timeline_event.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_item_stage_summary.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_order_detail.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_order_summary.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_order_upsert_input.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_packing_temp_bin.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_rejected_item.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_stage_rejection_panel.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_sync_queue_entry.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_unit_item.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_line_assignment_payload.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_stage_queue_item.dart';
import 'package:production_inventory_system/features/production/0_data/models/warehouse_line_record.dart';
import 'package:production_inventory_system/features/production/1_domain/entities/production_stage_board_snapshot.dart';
import 'package:production_inventory_system/features/production/1_domain/helpers/production_stage_assignment_helpers.dart';
import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';
import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_line_job_record.dart';

class ProductionOrderRepositoryImpl implements ProductionOrderRepository {
  static const int _offlineSnapshotItemChunkSize = 20;

  const ProductionOrderRepositoryImpl({
    required ProductionOrderLocalDataSource localDataSource,
    required ProductionOrderRemoteDataSource remoteDataSource,
    required WarehouseRemoteDataSource warehouseRemoteDataSource,
    required RouteAccessService routeAccessService,
    required AppSessionController sessionController,
  }) : _localDataSource = localDataSource,
       _remoteDataSource = remoteDataSource,
       _warehouseRemoteDataSource = warehouseRemoteDataSource,
       _routeAccessService = routeAccessService,
       _sessionController = sessionController;

  final ProductionOrderLocalDataSource _localDataSource;
  final ProductionOrderRemoteDataSource _remoteDataSource;
  final WarehouseRemoteDataSource _warehouseRemoteDataSource;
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
    if (await _shouldPreferLocalData(warehouseId)) {
      final ProductionStageBoardSnapshot snapshot = await _localDataSource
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

    try {
      return await _remoteDataSource.fetchProductionStageBoardSummary(
        warehouseId: warehouseId,
        stage: stage,
      );
    } catch (_) {
      final ProductionStageBoardSnapshot snapshot = await _localDataSource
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
  }

  @override
  Future<List<ProductionOrderSummary>> fetchProductionOrders({
    required String warehouseId,
  }) async {
    if (await _shouldPreferLocalData(warehouseId)) {
      return _localDataSource.fetchProductionOrders(warehouseId: warehouseId);
    }

    try {
      return await _remoteDataSource.fetchProductionOrders(
        warehouseId: warehouseId,
      );
    } catch (_) {
      return _localDataSource.fetchProductionOrders(warehouseId: warehouseId);
    }
  }

  @override
  Future<ProductionOrderDetail> fetchProductionOrderById({
    required String orderId,
  }) async {
    return _localDataSource.fetchProductionOrderById(orderId: orderId);
  }

  @override
  Future<List<ProductionOrderDetail>> fetchProductionOrdersWithDetails({
    required String warehouseId,
  }) async {
    if (await _shouldPreferLocalData(warehouseId)) {
      return _localDataSource.fetchProductionOrdersWithDetails(
        warehouseId: warehouseId,
      );
    }

    try {
      return await _remoteDataSource.fetchProductionOrdersWithDetails(
        warehouseId: warehouseId,
      );
    } catch (_) {
      return _localDataSource.fetchProductionOrdersWithDetails(
        warehouseId: warehouseId,
      );
    }
  }

  @override
  Future<List<ProductionUnitItem>> fetchProductionItemsForDetails({
    required List<String> detailIds,
  }) async {
    return _localDataSource.fetchProductionItemsForDetails(
      detailIds: detailIds,
    );
  }

  @override
  Future<List<ProductionUnitItem>> fetchProductionItemsForDetail({
    required String detailId,
  }) async {
    return _localDataSource.fetchProductionItemsForDetail(detailId: detailId);
  }

  @override
  Future<List<ProductionItemStageSummary>> fetchProductionItemStageSummaries({
    required String warehouseId,
  }) async {
    if (await _shouldPreferLocalData(warehouseId)) {
      return _localDataSource.fetchProductionItemStageSummaries(
        warehouseId: warehouseId,
      );
    }

    try {
      return await _remoteDataSource.fetchProductionItemStageSummaries(
        warehouseId: warehouseId,
      );
    } catch (_) {
      return _localDataSource.fetchProductionItemStageSummaries(
        warehouseId: warehouseId,
      );
    }
  }

  @override
  Future<List<ProductionStageRejectionPanel>> fetchStageRejectionPanels({
    required String productVariantId,
  }) async {
    final String? warehouseId = _sessionController.selectedWarehouse?.id;
    if (warehouseId != null && await _shouldPreferLocalData(warehouseId)) {
      return _localDataSource.fetchStageRejectionPanels(
        productVariantId: productVariantId,
      );
    }

    try {
      return await _remoteDataSource.fetchStageRejectionPanels(
        productVariantId: productVariantId,
      );
    } catch (_) {
      return _localDataSource.fetchStageRejectionPanels(
        productVariantId: productVariantId,
      );
    }
  }

  @override
  Future<List<WarehouseLine>> fetchWarehouseLinesForStage({
    required String warehouseId,
    required String stage,
  }) async {
    if (await _shouldPreferLocalData(warehouseId)) {
      return _localDataSource.fetchWarehouseLinesForStage(
        warehouseId: warehouseId,
        stage: stage,
      );
    }

    try {
      return await _remoteDataSource.fetchWarehouseLinesForStage(
        warehouseId: warehouseId,
        stage: stage,
      );
    } catch (_) {
      return _localDataSource.fetchWarehouseLinesForStage(
        warehouseId: warehouseId,
        stage: stage,
      );
    }
  }

  @override
  Future<List<WarehouseLineRecord>> getWarehouseLines({
    required List<String> warehouseIds,
  }) async {
    if (warehouseIds.length == 1 &&
        await _shouldPreferLocalData(warehouseIds.first)) {
      return _localDataSource.getWarehouseLines(warehouseIds: warehouseIds);
    }

    try {
      return await _remoteDataSource.getWarehouseLines(
        warehouseIds: warehouseIds,
      );
    } catch (_) {
      return _localDataSource.getWarehouseLines(warehouseIds: warehouseIds);
    }
  }

  @override
  Future<List<ProductionStageQueueItem>> getStageQueue({
    required String warehouseId,
    required String stageCode,
  }) async {
    if (await _shouldPreferLocalData(warehouseId)) {
      return _localDataSource.getStageQueue(
        warehouseId: warehouseId,
        stageCode: stageCode,
      );
    }

    try {
      return await _remoteDataSource.getStageQueue(
        warehouseId: warehouseId,
        stageCode: stageCode,
      );
    } catch (_) {
      return _localDataSource.getStageQueue(
        warehouseId: warehouseId,
        stageCode: stageCode,
      );
    }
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
    return _remoteDataSource.assignProductionOrderDetailLine(payload: payload);
  }

  @override
  Future<bool> productionOrderNumberExists({
    required String warehouseId,
    required String poNumber,
    String? excludeOrderId,
  }) async {
    debugPrint(
      '[ProductionOrderCreate][Repository] duplicate check route=local '
      'offline=${_sessionController.isOfflineMode} warehouse=$warehouseId '
      'po=$poNumber exclude=$excludeOrderId',
    );
    final bool exists = await _localDataSource.productionOrderNumberExistsLocal(
      warehouseId: warehouseId,
      poNumber: poNumber,
      excludeOrderId: excludeOrderId,
    );
    debugPrint(
      '[ProductionOrderCreate][Repository] duplicate check success exists=$exists '
      'po=$poNumber',
    );
    return exists;
  }

  @override
  Future<String> createProductionOrder({
    required ProductionOrderUpsertInput input,
  }) async {
    debugPrint(
      '[ProductionOrderCreate][Repository] create requested route=local-first '
      'offline=${_sessionController.isOfflineMode} warehouse=${input.warehouseId} '
      'po=${input.poNumber} lines=${input.lines.length}',
    );
    await _requireProductionOrdersAccess(
      warehouseId: input.warehouseId,
      allows: (RouteAccess access) => access.canCreate,
      deniedMessage: 'You do not have permission to create production orders.',
    );
    debugPrint(
      '[ProductionOrderCreate][Repository] access granted po=${input.poNumber}',
    );
    final String? accountId = _sessionController.activeAccountId;
    if (accountId == null || accountId.isEmpty) {
      throw StateError('A cached account is required to create a PO locally.');
    }
    final String orderId = await _localDataSource.createProductionOrderLocal(
      accountId: accountId,
      input: input,
    );
    _sessionController.notifyProductionDataChanged();
    debugPrint(
      '[ProductionOrderCreate][Repository] local-first create success '
      'po=${input.poNumber} orderId=$orderId',
    );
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
    return _remoteDataSource.updateProductionOrder(
      orderId: orderId,
      input: input,
    );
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
    return _remoteDataSource.deleteProductionOrder(
      orderId: orderId,
      contextWarehouseId: contextWarehouseId,
    );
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
    return _remoteDataSource.assignOrderToStage(
      orderId: orderId,
      stage: stage,
      contextWarehouseId: contextWarehouseId,
    );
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
    return _remoteDataSource.assignOrderLinesToStage(
      orderId: orderId,
      stage: stage,
      lineIds: lineIds,
      contextWarehouseId: contextWarehouseId,
    );
  }

  @override
  Future<void> completeOrderStage({
    required String orderId,
    required String stage,
  }) {
    return _remoteDataSource.completeOrderStage(orderId: orderId, stage: stage);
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
    final String? warehouseId = _sessionController.selectedWarehouse?.id;
    await _requireProductionOrdersAccess(
      warehouseId: warehouseId ?? '',
      allows: (RouteAccess access) => access.canUpdate,
      deniedMessage: 'You do not have permission to update production orders.',
    );
    final String? accountId =
        _sessionController.activeAccountId ??
        _sessionController.userProfile?.id;
    if (accountId == null ||
        accountId.isEmpty ||
        warehouseId == null ||
        warehouseId.isEmpty) {
      throw StateError('Select a warehouse before updating production.');
    }

    await _localDataSource.queueCompleteOrderLinesStage(
      accountId: accountId,
      warehouseId: warehouseId,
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
    final String? accountId =
        _sessionController.activeAccountId ??
        _sessionController.userProfile?.id;
    if (accountId == null || accountId.isEmpty) {
      throw StateError('No active account is available for offline queueing.');
    }
    await _validateWarehouseLineAssignment(
      detailId: detailId,
      warehouseLineId: warehouseLineId,
      contextWarehouseId: contextWarehouseId,
    );
    await _localDataSource.queueAssignWarehouseLine(
      accountId: accountId,
      warehouseId: contextWarehouseId,
      detailId: detailId,
      warehouseLineId: warehouseLineId,
      stageCode: stageCode,
      queueType: queueType,
      stageStatus: stageStatus,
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
    final String? accountId =
        _sessionController.activeAccountId ??
        _sessionController.userProfile?.id;
    if (accountId == null || accountId.isEmpty) {
      throw StateError('No active account is available for offline queueing.');
    }
    await _localDataSource.queueReleaseWarehouseLine(
      accountId: accountId,
      warehouseId: contextWarehouseId,
      detailId: detailId,
      warehouseLineId: warehouseLineId,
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
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueStartCuttingDetails(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
      productionOrderDetailIds: productionOrderDetailIds,
      warehouseLineId: warehouseLineId,
      stageCode: stageCode,
      cpiNumber: cpiNumber,
    );
    _sessionController.notifyProductionDataChanged();
    return 'Cutting job started.';
  }

  @override
  Future<List<ProductionCuttingJob>> fetchCuttingJobs({
    required String warehouseId,
  }) async {
    if (await _shouldPreferLocalData(warehouseId)) {
      return _localDataSource.fetchCuttingJobs(warehouseId: warehouseId);
    }
    try {
      return await _remoteDataSource.fetchCuttingJobs(warehouseId: warehouseId);
    } catch (_) {
      return _localDataSource.fetchCuttingJobs(warehouseId: warehouseId);
    }
  }

  @override
  Future<String> completeCuttingItem({
    required String productionOrderDetailId,
    required int completedQuantity,
  }) async {
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueCompleteCuttingItem(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
      productionOrderDetailId: productionOrderDetailId,
      completedQuantity: completedQuantity,
    );
    _sessionController.notifyProductionDataChanged();
    return 'Cutting output saved.';
  }

  @override
  Future<String> closeCuttingJobShort({
    required String productionOrderDetailId,
  }) async {
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueCloseCuttingJobShort(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
      productionOrderDetailId: productionOrderDetailId,
    );
    _sessionController.notifyProductionDataChanged();
    return 'Cutting close-short was saved locally and will sync when the device reconnects.';
  }

  @override
  Future<List<ProductionRejectedItem>> fetchRejectedItems({
    required String warehouseId,
  }) {
    return _localDataSource.fetchRejectedItems(warehouseId: warehouseId);
  }

  @override
  Future<List<ProductionItemTimelineEvent>> fetchProductionItemTimeline({
    required String productionItemId,
  }) {
    return _localDataSource.fetchProductionItemTimeline(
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
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueResizeRejectedItem(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
      productionItemId: productionItemId,
      targetProductVariantId: targetProductVariantId,
      returnStageId: returnStageId,
      requiredStageIds: requiredStageIds,
    );
    _sessionController.notifyProductionDataChanged();
    return 'Rejected item resize was saved locally and will sync when the device reconnects.';
  }

  @override
  Future<String> recutRejectedItem({
    required String productionItemId,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) async {
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueRecutRejectedItem(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
      productionItemId: productionItemId,
      returnStageId: returnStageId,
      requiredStageIds: requiredStageIds,
    );
    _sessionController.notifyProductionDataChanged();
    return 'Rejected item recut was saved locally and will sync when the device reconnects.';
  }

  @override
  Future<String> combineRejectedItems({
    required String primaryProductionItemId,
    required String donorProductionItemId,
    required List<String> donorPanelKeys,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) async {
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueCombineRejectedItems(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
      primaryProductionItemId: primaryProductionItemId,
      donorProductionItemId: donorProductionItemId,
      donorPanelKeys: donorPanelKeys,
      returnStageId: returnStageId,
      requiredStageIds: requiredStageIds,
    );
    _sessionController.notifyProductionDataChanged();
    return 'Rejected item combine was saved locally and will sync when the device reconnects.';
  }

  @override
  Future<String> scrapRejectedItem({
    required String productionItemId,
    required String reason,
  }) async {
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueScrapRejectedItem(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
      productionItemId: productionItemId,
      reason: reason,
    );
    _sessionController.notifyProductionDataChanged();
    return 'Rejected item scrap was saved locally and will sync when the device reconnects.';
  }

  @override
  Future<void> holdProductionItem({
    required ProductionUnitItem item,
    required String reason,
  }) async {
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueHoldProductionItem(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
      item: item,
      reason: reason,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> sendProductionItemToStain({
    required ProductionUnitItem item,
    required String reason,
  }) async {
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueSendProductionItemToStain(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
      item: item,
      reason: reason,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> returnProductionItemFromStain({
    required String productionItemId,
  }) async {
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueReturnProductionItemFromStain(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
      productionItemId: productionItemId,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<void> rejectProductionItemFromStain({
    required String productionItemId,
    String? reason,
  }) async {
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueRejectProductionItemFromStain(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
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
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueInspectProductionQcItem(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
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
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueCompleteRedoProductionItem(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
      item: item,
    );
    _sessionController.notifyProductionDataChanged();
  }

  @override
  Future<String> rejectProductionStageItem({
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String reason,
    required List<RejectedPanelDraft> rejectedPanels,
  }) async {
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueRejectProductionStageItem(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
      productionOrderDetailId: productionOrderDetailId,
      itemIdentifier: itemIdentifier,
      reason: reason,
      rejectedPanels: rejectedPanels,
    );
    _sessionController.notifyProductionDataChanged();
    return 'Item queued locally and will sync when the device reconnects.';
  }

  @override
  Future<void> passRemainingQcStage({
    required String productionOrderDetailId,
  }) async {
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queuePassRemainingQcStage(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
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
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueResolveHeldItem(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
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
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queuePackProductionItemIntoOpenBin(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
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
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    final ProductionPackingTempBinSummary summary = await _localDataSource
        .stagePackingItemInTempBin(
          accountId: context.accountId,
          warehouseId: context.warehouseId,
          productionOrderDetailId: productionOrderDetailId,
          itemIdentifier: itemIdentifier,
          actorUserId: _sessionController.userProfile?.id,
        );
    _sessionController.notifyProductionDataChanged();
    return summary;
  }

  @override
  Future<ProductionPackingTempBinSummary?> getActivePackingTempBin({
    required String productionOrderDetailId,
  }) async {
    return _localDataSource.getActivePackingTempBin(
      productionOrderDetailId: productionOrderDetailId,
    );
  }

  @override
  Future<List<ProductionPackingTempBinItemRecord>> getPackingTempBinItems({
    required String warehouseId,
  }) async {
    return _localDataSource.getPackingTempBinItems(warehouseId: warehouseId);
  }

  @override
  Future<String> transferPackingTempBinToOpenBin({
    required String tempBinId,
    required String openBinId,
  }) async {
    final ({String accountId, String warehouseId}) context =
        await _offlineQueueContext();
    await _localDataSource.queueTransferPackingTempBinToOpenBin(
      accountId: context.accountId,
      warehouseId: context.warehouseId,
      tempBinId: tempBinId,
      openBinId: openBinId,
    );
    _sessionController.notifyProductionDataChanged();
    return 'Packing temp bin transfer was saved locally and will sync when the device reconnects.';
  }

  @override
  Future<void> syncOfflineSnapshot({
    required String accountId,
    required String warehouseId,
  }) async {
    final List<ProductionOrderDetail> orders = await _remoteDataSource
        .fetchProductionOrdersWithDetails(warehouseId: warehouseId);
    final List<String> detailIds = orders
        .expand((ProductionOrderDetail order) => order.lines)
        .map((ProductionOrderLineDetail line) => line.id)
        .toList(growable: false);

    final List<ProductionUnitItem> items = <ProductionUnitItem>[];
    if (detailIds.isNotEmpty) {
      final int totalChunks = (detailIds.length / _offlineSnapshotItemChunkSize)
          .ceil();
      for (int chunkIndex = 0; chunkIndex < totalChunks; chunkIndex += 1) {
        final int start = chunkIndex * _offlineSnapshotItemChunkSize;
        final int end =
            (start + _offlineSnapshotItemChunkSize > detailIds.length)
            ? detailIds.length
            : start + _offlineSnapshotItemChunkSize;
        final List<String> chunk = detailIds.sublist(start, end);

        _sessionController.setSwitchingWarehouseLabel(
          'Syncing offline production data... ${chunkIndex + 1}/$totalChunks',
        );
        final List<ProductionUnitItem> chunkItems = await _remoteDataSource
            .fetchProductionItemsForDetails(detailIds: chunk);
        items.addAll(chunkItems);
      }
    }
    final List<WarehouseLineRecord> warehouseLineRecords =
        await _remoteDataSource.getWarehouseLines(
          warehouseIds: <String>[warehouseId],
        );
    final WarehouseLineJobsResult warehouseLineJobsResult =
        await _warehouseRemoteDataSource.fetchWarehouseLineJobs(
          warehouseId: warehouseId,
        );

    await _localDataSource.replaceOfflineSnapshot(
      accountId: accountId,
      warehouseId: warehouseId,
      orders: orders,
      items: items,
      warehouseLineRecords: warehouseLineRecords,
      warehouseLineJobs: warehouseLineJobsResult.records,
      syncedAt: DateTime.now(),
    );
  }

  @override
  Future<void> syncPendingProductionActions({
    required String accountId,
    required String warehouseId,
    void Function(String tableName)? onTableSyncing,
  }) async {
    await _localDataSource.syncPendingActions(
      warehouseId: warehouseId,
      remoteDataSource: _remoteDataSource,
      onTableSyncing: onTableSyncing,
    );
  }

  @override
  Future<int> countPendingProductionActions({required String warehouseId}) {
    return _localDataSource.countPendingActionsForWarehouse(warehouseId);
  }

  @override
  Future<int> countPendingProductionSyncRows({required String warehouseId}) {
    return _localDataSource.countDirtyProductionRowsForWarehouse(warehouseId);
  }

  @override
  Future<List<ProductionSyncQueueEntry>> loadPendingProductionActions({
    required String warehouseId,
  }) {
    return _localDataSource.loadPendingActionEntries(warehouseId: warehouseId);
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

    List<WarehouseLineRecord> lineRecords = await _localDataSource
        .getWarehouseLines(warehouseIds: <String>[contextWarehouseId]);
    if (lineRecords.isEmpty && !_sessionController.isOfflineMode) {
      lineRecords = await _remoteDataSource.getWarehouseLines(
        warehouseIds: <String>[contextWarehouseId],
      );
    }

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

    final String? currentlyAssignedLineId = await _localDataSource
        .loadAssignedWarehouseLineIdForDetail(detailId: detailId);
    validateWarehouseLineAvailabilityForAssignment(
      line: selectedLine,
      currentlyAssignedLineId: currentlyAssignedLineId,
    );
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

  Future<bool> _shouldPreferLocalData(String warehouseId) async {
    return true;
  }

  Future<({String accountId, String warehouseId})>
  _offlineQueueContext() async {
    final String? warehouseId = _sessionController.selectedWarehouse?.id;
    await _requireProductionOrdersAccess(
      warehouseId: warehouseId ?? '',
      allows: (RouteAccess access) => access.canUpdate,
      deniedMessage: 'You do not have permission to update production orders.',
    );
    final String? accountId =
        _sessionController.activeAccountId ??
        _sessionController.userProfile?.id;
    if (accountId == null ||
        accountId.isEmpty ||
        warehouseId == null ||
        warehouseId.isEmpty) {
      throw StateError('Select a warehouse before updating production.');
    }
    return (accountId: accountId, warehouseId: warehouseId);
  }
}
