import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class AssignWarehouseLineToDetail {
  const AssignWarehouseLineToDetail({
    required ProductionOrderRepository repository,
  }) : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<void> call({
    required String detailId,
    required String warehouseLineId,
    required String stageCode,
    required String queueType,
    required String stageStatus,
    required String contextWarehouseId,
  }) {
    return _repository.assignWarehouseLineToDetail(
      detailId: detailId,
      warehouseLineId: warehouseLineId,
      stageCode: stageCode,
      queueType: queueType,
      stageStatus: stageStatus,
      contextWarehouseId: contextWarehouseId,
    );
  }
}
