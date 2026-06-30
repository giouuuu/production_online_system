import 'package:production_system_online/features/production/1_domain/repositories/production_order_repository.dart';

class PassRemainingQcStage {
  const PassRemainingQcStage({required ProductionOrderRepository repository})
    : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<void> call({required String productionOrderDetailId}) {
    return _repository.passRemainingQcStage(
      productionOrderDetailId: productionOrderDetailId,
    );
  }
}
