import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class CompleteOrderLinesStage {
  const CompleteOrderLinesStage({required ProductionOrderRepository repository})
    : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<void> call({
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
}
