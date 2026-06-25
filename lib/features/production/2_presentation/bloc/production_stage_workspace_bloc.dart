import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/assign_order_lines_to_stage.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/assign_order_to_stage.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/assign_warehouse_line_to_detail.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/complete_redo_production_item.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/complete_order_lines_stage.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/complete_order_stage.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/hold_production_item.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/inspect_production_qc_item.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/load_production_stage_board.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/pack_production_item_into_open_bin.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/pass_remaining_qc_stage.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/reject_production_stage_item.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/release_warehouse_line_from_detail.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/resolve_held_item.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/send_production_item_to_stain.dart';
import 'package:production_inventory_system/features/production/2_presentation/bloc/production_stage_workspace_event.dart';
import 'package:production_inventory_system/features/production/2_presentation/bloc/production_stage_workspace_state.dart';

class ProductionStageWorkspaceBloc
    extends Bloc<ProductionStageWorkspaceEvent, ProductionStageWorkspaceState> {
  ProductionStageWorkspaceBloc({
    required LoadProductionStageBoard loadProductionStageBoard,
    required AssignOrderToStage assignOrderToStage,
    required AssignOrderLinesToStage assignOrderLinesToStage,
    required CompleteOrderStage completeOrderStage,
    required CompleteOrderLinesStage completeOrderLinesStage,
    required AssignWarehouseLineToDetail assignWarehouseLineToDetail,
    required ReleaseWarehouseLineFromDetail releaseWarehouseLineFromDetail,
    required HoldProductionItem holdProductionItem,
    required InspectProductionQcItem inspectProductionQcItem,
    required CompleteRedoProductionItem completeRedoProductionItem,
    required RejectProductionStageItem rejectProductionStageItem,
    required PassRemainingQcStage passRemainingQcStage,
    required ResolveHeldItem resolveHeldItem,
    required PackProductionItemIntoOpenBin packProductionItemIntoOpenBin,
    required SendProductionItemToStain sendProductionItemToStain,
  }) : _loadProductionStageBoard = loadProductionStageBoard,
       _assignOrderToStage = assignOrderToStage,
       _assignOrderLinesToStage = assignOrderLinesToStage,
       _completeOrderStage = completeOrderStage,
       _completeOrderLinesStage = completeOrderLinesStage,
       _assignWarehouseLineToDetail = assignWarehouseLineToDetail,
       _releaseWarehouseLineFromDetail = releaseWarehouseLineFromDetail,
       _holdProductionItem = holdProductionItem,
       _inspectProductionQcItem = inspectProductionQcItem,
       _completeRedoProductionItem = completeRedoProductionItem,
       _rejectProductionStageItem = rejectProductionStageItem,
       _passRemainingQcStage = passRemainingQcStage,
       _resolveHeldItem = resolveHeldItem,
       _packProductionItemIntoOpenBin = packProductionItemIntoOpenBin,
       _sendProductionItemToStain = sendProductionItemToStain,
       super(const ProductionStageWorkspaceState.initial()) {
    on<LoadProductionStageWorkspaceEvent>(_onLoad);
    on<AssignProductionOrderToStageEvent>(_onAssignOrder);
    on<AssignProductionOrderLinesToStageEvent>(_onAssignOrderLines);
    on<CompleteProductionOrderStageEvent>(_onCompleteOrder);
    on<CompleteProductionOrderLineStageEvent>(_onCompleteLine);
    on<AssignProductionWarehouseLineEvent>(_onAssignWarehouseLine);
    on<ReleaseProductionWarehouseLineEvent>(_onReleaseWarehouseLine);
    on<PrioritizeProductionLineEvent>(_onPrioritizeLine);
    on<HoldProductionStageItemEvent>(_onHoldItem);
    on<PassRemainingQcItemsEvent>(_onPassRemainingQcItems);
    on<InspectQcItemEvent>(_onInspectQcItem);
    on<CompleteRedoItemEvent>(_onCompleteRedoItem);
    on<RejectStageItemEvent>(_onRejectStageItem);
    on<ResolveHeldItemEvent>(_onResolveHeldItem);
    on<PackProductionItemIntoOpenBinEvent>(_onPackProductionItemIntoOpenBin);
    on<SendProductionStageItemToStainEvent>(_onSendItemToStain);
  }

  final LoadProductionStageBoard _loadProductionStageBoard;
  final AssignOrderToStage _assignOrderToStage;
  final AssignOrderLinesToStage _assignOrderLinesToStage;
  final CompleteOrderStage _completeOrderStage;
  final CompleteOrderLinesStage _completeOrderLinesStage;
  final AssignWarehouseLineToDetail _assignWarehouseLineToDetail;
  final ReleaseWarehouseLineFromDetail _releaseWarehouseLineFromDetail;
  final HoldProductionItem _holdProductionItem;
  final InspectProductionQcItem _inspectProductionQcItem;
  final CompleteRedoProductionItem _completeRedoProductionItem;
  final RejectProductionStageItem _rejectProductionStageItem;
  final PassRemainingQcStage _passRemainingQcStage;
  final ResolveHeldItem _resolveHeldItem;
  final PackProductionItemIntoOpenBin _packProductionItemIntoOpenBin;
  final SendProductionItemToStain _sendProductionItemToStain;

  Future<void> _onLoad(
    LoadProductionStageWorkspaceEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    emit(
      state.copyWith(
        isLoading: true,
        clearLoadError: true,
        clearFeedbackMessage: true,
      ),
    );

    try {
      final snapshot = await _loadProductionStageBoard(
        warehouseId: event.warehouseId,
        stage: event.stage,
      );
      emit(
        state.copyWith(
          snapshot: snapshot,
          isLoading: false,
          clearLoadError: true,
          clearFeedbackMessage: true,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          isLoading: false,
          loadError: 'Unable to load stage assignments right now.',
        ),
      );
    }
  }

  Future<void> _onAssignOrder(
    AssignProductionOrderToStageEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: 'PO started in ${event.stage}.',
      action: () => _assignOrderToStage(
        orderId: event.orderId,
        stage: event.stage,
        contextWarehouseId: event.warehouseId,
      ),
    );
  }

  Future<void> _onAssignOrderLines(
    AssignProductionOrderLinesToStageEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: 'Selected PO lines started in ${event.stage}.',
      action: () => _assignOrderLinesToStage(
        orderId: event.orderId,
        stage: event.stage,
        lineIds: event.lineIds,
        contextWarehouseId: event.warehouseId,
      ),
    );
  }

  Future<void> _onCompleteOrder(
    CompleteProductionOrderStageEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: '${event.stage} stage completed.',
      action: () =>
          _completeOrderStage(orderId: event.orderId, stage: event.stage),
    );
  }

  Future<void> _onCompleteLine(
    CompleteProductionOrderLineStageEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: 'Selected line marked complete.',
      action: () => _completeOrderLinesStage(
        orderId: event.orderId,
        stage: event.stage,
        lineIds: <String>[event.lineId],
        completedQuantity: event.completedQuantity,
        productionItemIds: event.productionItemIds,
        nextWarehouseLineId: event.nextWarehouseLineId,
        queueType: event.queueType,
      ),
    );
  }

  Future<void> _onAssignWarehouseLine(
    AssignProductionWarehouseLineEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: event.successMessage,
      action: () => _assignWarehouseLineToDetail(
        detailId: event.detailId,
        warehouseLineId: event.warehouseLineId,
        stageCode: event.stageCode,
        queueType: event.queueType,
        stageStatus: event.stageStatus,
        contextWarehouseId: event.warehouseId,
      ),
    );
  }

  Future<void> _onReleaseWarehouseLine(
    ReleaseProductionWarehouseLineEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: event.successMessage,
      action: () => _releaseWarehouseLineFromDetail(
        detailId: event.detailId,
        warehouseLineId: event.warehouseLineId,
        contextWarehouseId: event.warehouseId,
      ),
    );
  }

  Future<void> _onPrioritizeLine(
    PrioritizeProductionLineEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    emit(
      state.copyWith(
        isSaving: true,
        clearFeedbackMessage: true,
        clearLoadError: true,
      ),
    );

    final bool isPackingStage = event.stage.trim().toLowerCase() == 'packing';
    if (!isPackingStage) {
      try {
        await _completeOrderLinesStage(
          orderId: event.workingOrderId,
          stage: event.stage,
          lineIds: <String>[event.workingDetailId],
          productionItemIds: event.selectedProductionItemIds,
          nextWarehouseLineId: event.nextWarehouseLineId,
          queueType: 'normal',
        );
      } catch (error) {
        await _emitPriorityFailureWithRefresh(
          emit,
          event: event,
          message: _messageForError(error),
        );
        return;
      }
    }

    try {
      await _assignWarehouseLineToDetail(
        detailId: event.waitingDetailId,
        warehouseLineId: event.releasedWarehouseLineId,
        stageCode: event.stageCode,
        queueType: 'normal',
        stageStatus: event.stageStatus,
        contextWarehouseId: event.warehouseId,
      );
    } catch (error) {
      await _emitPriorityFailureWithRefresh(
        emit,
        event: event,
        message:
            '${isPackingStage ? '' : 'Good items were moved forward, but '}'
            '${event.waitingPoNumber} '
            'could not be assigned to ${event.releasedWarehouseLineName}: '
            '${_messageForError(error)}',
      );
      return;
    }

    try {
      final snapshot = await _loadProductionStageBoard(
        warehouseId: event.warehouseId,
        stage: event.stage,
      );
      emit(
        state.copyWith(
          snapshot: snapshot,
          isSaving: false,
          feedbackMessage:
              '${event.waitingPoNumber} was assigned to '
              '${event.releasedWarehouseLineName}.',
          clearLoadError: true,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          isSaving: false,
          feedbackMessage:
              '${event.waitingPoNumber} was assigned to '
              '${event.releasedWarehouseLineName}. Refresh the queue to view '
              'the latest line state.',
        ),
      );
    }
  }

  Future<void> _emitPriorityFailureWithRefresh(
    Emitter<ProductionStageWorkspaceState> emit, {
    required PrioritizeProductionLineEvent event,
    required String message,
  }) async {
    try {
      final snapshot = await _loadProductionStageBoard(
        warehouseId: event.warehouseId,
        stage: event.stage,
      );
      emit(
        state.copyWith(
          snapshot: snapshot,
          isSaving: false,
          feedbackMessage: message,
          clearLoadError: true,
        ),
      );
    } catch (_) {
      emit(state.copyWith(isSaving: false, feedbackMessage: message));
    }
  }

  String _messageForError(Object error) {
    return error is StateError
        ? error.message
        : 'Unable to update this production stage right now.';
  }

  Future<void> _onHoldItem(
    HoldProductionStageItemEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: event.successMessage,
      action: () async {
        for (final item in event.items) {
          await _holdProductionItem(item: item, reason: event.reason);
        }
      },
    );
  }

  Future<void> _onSendItemToStain(
    SendProductionStageItemToStainEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: event.successMessage,
      action: () async {
        for (final item in event.items) {
          await _sendProductionItemToStain(item: item, reason: event.reason);
        }
      },
    );
  }

  Future<void> _onPassRemainingQcItems(
    PassRemainingQcItemsEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: event.successMessage,
      action: () => _passRemainingQcStage(
        productionOrderDetailId: event.productionOrderDetailId,
      ),
    );
  }

  Future<void> _onInspectQcItem(
    InspectQcItemEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: event.successMessage,
      action: () => _inspectProductionQcItem(
        item: event.item,
        resolution: event.resolution,
        returnStageId: event.returnStageId,
      ),
    );
  }

  Future<void> _onCompleteRedoItem(
    CompleteRedoItemEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: event.successMessage,
      action: () => _completeRedoProductionItem(item: event.item),
    );
  }

  Future<void> _onRejectStageItem(
    RejectStageItemEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: event.successMessage,
      action: () async {
        await _rejectProductionStageItem(
          productionOrderDetailId: event.productionOrderDetailId,
          itemIdentifier: event.itemIdentifier,
          reason: event.reason,
          rejectedPanels: event.rejectedPanels,
        );
      },
    );
  }

  Future<void> _onResolveHeldItem(
    ResolveHeldItemEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: event.successMessage,
      action: () => _resolveHeldItem(
        productionItemId: event.productionItemId,
        resolution: event.resolution,
        reason: event.reason,
      ),
    );
  }

  Future<void> _onPackProductionItemIntoOpenBin(
    PackProductionItemIntoOpenBinEvent event,
    Emitter<ProductionStageWorkspaceState> emit,
  ) async {
    await _runStageAction(
      emit,
      warehouseId: event.warehouseId,
      stage: event.stage,
      successMessage: event.successMessage,
      action: () => _packProductionItemIntoOpenBin(
        productionOrderDetailId: event.productionOrderDetailId,
        itemIdentifier: event.itemIdentifier,
        openBinId: event.openBinId,
      ),
    );
  }

  Future<void> _runStageAction(
    Emitter<ProductionStageWorkspaceState> emit, {
    required String warehouseId,
    required String stage,
    required String successMessage,
    required Future<void> Function() action,
  }) async {
    emit(
      state.copyWith(
        isSaving: true,
        clearFeedbackMessage: true,
        clearLoadError: true,
      ),
    );

    try {
      debugPrint(
        '[ProductionStageWorkspaceBloc] Stage action start stage=$stage warehouseId=$warehouseId successMessage="$successMessage"',
      );
      await action();
      debugPrint(
        '[ProductionStageWorkspaceBloc] Stage action success stage=$stage warehouseId=$warehouseId',
      );
      final snapshot = await _loadProductionStageBoard(
        warehouseId: warehouseId,
        stage: stage,
      );
      emit(
        state.copyWith(
          snapshot: snapshot,
          isSaving: false,
          feedbackMessage: successMessage,
          clearLoadError: true,
        ),
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[ProductionStageWorkspaceBloc] Stage action failure stage=$stage warehouseId=$warehouseId error=$error',
      );
      debugPrint(
        '[ProductionStageWorkspaceBloc] Stage action stackTrace:\n$stackTrace',
      );
      final String message = _messageForError(error);
      emit(state.copyWith(isSaving: false, feedbackMessage: message));
    }
  }
}
