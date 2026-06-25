import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class AssignOrderLinesToStage {
  const AssignOrderLinesToStage({required ProductionOrderRepository repository})
    : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<void> call({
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
}
