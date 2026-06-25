import 'package:production_inventory_system/features/production/0_data/models/production_unit_item.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_stage_rejection_panel.dart';

class ProductionStageWorkspaceEvent {
  const ProductionStageWorkspaceEvent._();

  const factory ProductionStageWorkspaceEvent.load({
    required String warehouseId,
    required String stage,
  }) = LoadProductionStageWorkspaceEvent;

  const factory ProductionStageWorkspaceEvent.assignOrder({
    required String warehouseId,
    required String stage,
    required String orderId,
  }) = AssignProductionOrderToStageEvent;

  const factory ProductionStageWorkspaceEvent.assignOrderLines({
    required String warehouseId,
    required String stage,
    required String orderId,
    required List<String> lineIds,
  }) = AssignProductionOrderLinesToStageEvent;

  const factory ProductionStageWorkspaceEvent.completeOrder({
    required String warehouseId,
    required String stage,
    required String orderId,
  }) = CompleteProductionOrderStageEvent;

  const factory ProductionStageWorkspaceEvent.completeLine({
    required String warehouseId,
    required String stage,
    required String orderId,
    required String lineId,
    int? completedQuantity,
    List<String>? productionItemIds,
    String? nextWarehouseLineId,
    required String queueType,
  }) = CompleteProductionOrderLineStageEvent;

  const factory ProductionStageWorkspaceEvent.assignWarehouseLine({
    required String warehouseId,
    required String stage,
    required String detailId,
    required String warehouseLineId,
    required String stageCode,
    required String queueType,
    required String stageStatus,
    required String successMessage,
  }) = AssignProductionWarehouseLineEvent;

  const factory ProductionStageWorkspaceEvent.releaseWarehouseLine({
    required String warehouseId,
    required String stage,
    required String detailId,
    required String warehouseLineId,
    required String successMessage,
  }) = ReleaseProductionWarehouseLineEvent;

  const factory ProductionStageWorkspaceEvent.prioritizeLine({
    required String warehouseId,
    required String stage,
    required String waitingPoNumber,
    required String waitingDetailId,
    required String workingOrderId,
    required String workingDetailId,
    required String releasedWarehouseLineId,
    required String releasedWarehouseLineName,
    required String stageCode,
    required String stageStatus,
    required List<String> selectedProductionItemIds,
    String? nextWarehouseLineId,
  }) = PrioritizeProductionLineEvent;

  const factory ProductionStageWorkspaceEvent.holdItem({
    required String warehouseId,
    required String stage,
    required List<ProductionUnitItem> items,
    required String reason,
    required String successMessage,
  }) = HoldProductionStageItemEvent;

  const factory ProductionStageWorkspaceEvent.sendItemToStain({
    required String warehouseId,
    required String stage,
    required List<ProductionUnitItem> items,
    required String reason,
    required String successMessage,
  }) = SendProductionStageItemToStainEvent;

  const factory ProductionStageWorkspaceEvent.passRemainingQcItems({
    required String warehouseId,
    required String stage,
    required String productionOrderDetailId,
    required int itemCount,
    required String successMessage,
  }) = PassRemainingQcItemsEvent;

  const factory ProductionStageWorkspaceEvent.inspectQcItem({
    required String warehouseId,
    required String stage,
    required ProductionUnitItem item,
    required String resolution,
    String? returnStageId,
    required String successMessage,
  }) = InspectQcItemEvent;

  const factory ProductionStageWorkspaceEvent.completeRedoItem({
    required String warehouseId,
    required String stage,
    required ProductionUnitItem item,
    required String successMessage,
  }) = CompleteRedoItemEvent;

  const factory ProductionStageWorkspaceEvent.rejectStageItem({
    required String warehouseId,
    required String stage,
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String reason,
    required List<RejectedPanelDraft> rejectedPanels,
    required String successMessage,
  }) = RejectStageItemEvent;

  const factory ProductionStageWorkspaceEvent.resolveHeldItem({
    required String warehouseId,
    required String stage,
    required String productionItemId,
    required String resolution,
    String? reason,
    required String successMessage,
  }) = ResolveHeldItemEvent;

  const factory ProductionStageWorkspaceEvent.packProductionItemIntoOpenBin({
    required String warehouseId,
    required String stage,
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String openBinId,
    required String successMessage,
  }) = PackProductionItemIntoOpenBinEvent;
}

class LoadProductionStageWorkspaceEvent extends ProductionStageWorkspaceEvent {
  const LoadProductionStageWorkspaceEvent({
    required this.warehouseId,
    required this.stage,
  }) : super._();

  final String warehouseId;
  final String stage;
}

class AssignProductionOrderToStageEvent extends ProductionStageWorkspaceEvent {
  const AssignProductionOrderToStageEvent({
    required this.warehouseId,
    required this.stage,
    required this.orderId,
  }) : super._();

  final String warehouseId;
  final String stage;
  final String orderId;
}

class AssignProductionOrderLinesToStageEvent
    extends ProductionStageWorkspaceEvent {
  const AssignProductionOrderLinesToStageEvent({
    required this.warehouseId,
    required this.stage,
    required this.orderId,
    required this.lineIds,
  }) : super._();

  final String warehouseId;
  final String stage;
  final String orderId;
  final List<String> lineIds;
}

class CompleteProductionOrderStageEvent extends ProductionStageWorkspaceEvent {
  const CompleteProductionOrderStageEvent({
    required this.warehouseId,
    required this.stage,
    required this.orderId,
  }) : super._();

  final String warehouseId;
  final String stage;
  final String orderId;
}

class CompleteProductionOrderLineStageEvent
    extends ProductionStageWorkspaceEvent {
  const CompleteProductionOrderLineStageEvent({
    required this.warehouseId,
    required this.stage,
    required this.orderId,
    required this.lineId,
    this.completedQuantity,
    this.productionItemIds,
    this.nextWarehouseLineId,
    this.queueType = 'normal',
  }) : super._();

  final String warehouseId;
  final String stage;
  final String orderId;
  final String lineId;
  final int? completedQuantity;
  final List<String>? productionItemIds;
  final String? nextWarehouseLineId;
  final String queueType;
}

class AssignProductionWarehouseLineEvent extends ProductionStageWorkspaceEvent {
  const AssignProductionWarehouseLineEvent({
    required this.warehouseId,
    required this.stage,
    required this.detailId,
    required this.warehouseLineId,
    required this.stageCode,
    required this.queueType,
    required this.stageStatus,
    required this.successMessage,
  }) : super._();

  final String warehouseId;
  final String stage;
  final String detailId;
  final String warehouseLineId;
  final String stageCode;
  final String queueType;
  final String stageStatus;
  final String successMessage;
}

class ReleaseProductionWarehouseLineEvent
    extends ProductionStageWorkspaceEvent {
  const ReleaseProductionWarehouseLineEvent({
    required this.warehouseId,
    required this.stage,
    required this.detailId,
    required this.warehouseLineId,
    required this.successMessage,
  }) : super._();

  final String warehouseId;
  final String stage;
  final String detailId;
  final String warehouseLineId;
  final String successMessage;
}

class PrioritizeProductionLineEvent extends ProductionStageWorkspaceEvent {
  const PrioritizeProductionLineEvent({
    required this.warehouseId,
    required this.stage,
    required this.waitingPoNumber,
    required this.waitingDetailId,
    required this.workingOrderId,
    required this.workingDetailId,
    required this.releasedWarehouseLineId,
    required this.releasedWarehouseLineName,
    required this.stageCode,
    required this.stageStatus,
    required this.selectedProductionItemIds,
    this.nextWarehouseLineId,
  }) : super._();

  final String warehouseId;
  final String stage;
  final String waitingPoNumber;
  final String waitingDetailId;
  final String workingOrderId;
  final String workingDetailId;
  final String releasedWarehouseLineId;
  final String releasedWarehouseLineName;
  final String stageCode;
  final String stageStatus;
  final List<String> selectedProductionItemIds;
  final String? nextWarehouseLineId;
}

class HoldProductionStageItemEvent extends ProductionStageWorkspaceEvent {
  const HoldProductionStageItemEvent({
    required this.warehouseId,
    required this.stage,
    required this.items,
    required this.reason,
    required this.successMessage,
  }) : super._();

  final String warehouseId;
  final String stage;
  final List<ProductionUnitItem> items;
  final String reason;
  final String successMessage;
}

class SendProductionStageItemToStainEvent
    extends ProductionStageWorkspaceEvent {
  const SendProductionStageItemToStainEvent({
    required this.warehouseId,
    required this.stage,
    required this.items,
    required this.reason,
    required this.successMessage,
  }) : super._();

  final String warehouseId;
  final String stage;
  final List<ProductionUnitItem> items;
  final String reason;
  final String successMessage;
}

class PassRemainingQcItemsEvent extends ProductionStageWorkspaceEvent {
  const PassRemainingQcItemsEvent({
    required this.warehouseId,
    required this.stage,
    required this.productionOrderDetailId,
    required this.itemCount,
    required this.successMessage,
  }) : super._();

  final String warehouseId;
  final String stage;
  final String productionOrderDetailId;
  final int itemCount;
  final String successMessage;
}

class InspectQcItemEvent extends ProductionStageWorkspaceEvent {
  const InspectQcItemEvent({
    required this.warehouseId,
    required this.stage,
    required this.item,
    required this.resolution,
    this.returnStageId,
    required this.successMessage,
  }) : super._();

  final String warehouseId;
  final String stage;
  final ProductionUnitItem item;
  final String resolution;
  final String? returnStageId;
  final String successMessage;
}

class CompleteRedoItemEvent extends ProductionStageWorkspaceEvent {
  const CompleteRedoItemEvent({
    required this.warehouseId,
    required this.stage,
    required this.item,
    required this.successMessage,
  }) : super._();

  final String warehouseId;
  final String stage;
  final ProductionUnitItem item;
  final String successMessage;
}

class RejectStageItemEvent extends ProductionStageWorkspaceEvent {
  const RejectStageItemEvent({
    required this.warehouseId,
    required this.stage,
    required this.productionOrderDetailId,
    required this.itemIdentifier,
    required this.reason,
    required this.rejectedPanels,
    required this.successMessage,
  }) : super._();

  final String warehouseId;
  final String stage;
  final String productionOrderDetailId;
  final String itemIdentifier;
  final String reason;
  final List<RejectedPanelDraft> rejectedPanels;
  final String successMessage;
}

class ResolveHeldItemEvent extends ProductionStageWorkspaceEvent {
  const ResolveHeldItemEvent({
    required this.warehouseId,
    required this.stage,
    required this.productionItemId,
    required this.resolution,
    this.reason,
    required this.successMessage,
  }) : super._();

  final String warehouseId;
  final String stage;
  final String productionItemId;
  final String resolution;
  final String? reason;
  final String successMessage;
}

class PackProductionItemIntoOpenBinEvent extends ProductionStageWorkspaceEvent {
  const PackProductionItemIntoOpenBinEvent({
    required this.warehouseId,
    required this.stage,
    required this.productionOrderDetailId,
    required this.itemIdentifier,
    required this.openBinId,
    required this.successMessage,
  }) : super._();

  final String warehouseId;
  final String stage;
  final String productionOrderDetailId;
  final String itemIdentifier;
  final String openBinId;
  final String successMessage;
}
