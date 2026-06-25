import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class StartCuttingDetails {
  const StartCuttingDetails({required ProductionOrderRepository repository})
    : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<String> call({
    required List<String> productionOrderDetailIds,
    required String warehouseLineId,
    required String stageCode,
    required num cpiNumber,
  }) {
    return _repository.startCuttingDetails(
      productionOrderDetailIds: productionOrderDetailIds,
      warehouseLineId: warehouseLineId,
      stageCode: stageCode,
      cpiNumber: cpiNumber,
    );
  }
}
