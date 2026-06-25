import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class CompleteOrderStage {
  const CompleteOrderStage({required ProductionOrderRepository repository})
    : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<void> call({required String orderId, required String stage}) {
    return _repository.completeOrderStage(orderId: orderId, stage: stage);
  }
}
