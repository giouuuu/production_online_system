import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class ReleaseWarehouseLineFromDetail {
  const ReleaseWarehouseLineFromDetail({
    required ProductionOrderRepository repository,
  }) : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<void> call({
    required String detailId,
    required String warehouseLineId,
    required String contextWarehouseId,
  }) {
    return _repository.releaseWarehouseLineFromDetail(
      detailId: detailId,
      warehouseLineId: warehouseLineId,
      contextWarehouseId: contextWarehouseId,
    );
  }
}
