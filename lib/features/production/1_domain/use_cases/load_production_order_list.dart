import 'package:production_inventory_system/features/production/0_data/models/production_order_detail.dart';
import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class LoadProductionOrderList {
  const LoadProductionOrderList({required ProductionOrderRepository repository})
    : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<List<ProductionOrderDetail>> call({required String warehouseId}) {
    return _repository.fetchProductionOrdersWithDetails(
      warehouseId: warehouseId,
    );
  }
}
