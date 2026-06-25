import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class ResolveHeldItem {
  const ResolveHeldItem({required ProductionOrderRepository repository})
    : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<void> call({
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
}
