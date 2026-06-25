import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class CheckProductionOrderNumberExists {
  const CheckProductionOrderNumberExists({
    required ProductionOrderRepository repository,
  }) : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<bool> call({
    required String warehouseId,
    required String poNumber,
    String? excludeOrderId,
  }) {
    return _repository.productionOrderNumberExists(
      warehouseId: warehouseId,
      poNumber: poNumber,
      excludeOrderId: excludeOrderId,
    );
  }
}
