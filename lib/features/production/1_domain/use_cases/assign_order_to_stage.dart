import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class AssignOrderToStage {
  const AssignOrderToStage({required ProductionOrderRepository repository})
    : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<void> call({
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
}
