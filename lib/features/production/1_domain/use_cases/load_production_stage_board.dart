import 'package:production_inventory_system/features/production/1_domain/entities/production_stage_board_snapshot.dart';
import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class LoadProductionStageBoard {
  const LoadProductionStageBoard({
    required ProductionOrderRepository repository,
  }) : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<ProductionStageBoardSnapshot> call({
    required String warehouseId,
    required String stage,
  }) async {
    return _repository.fetchProductionStageBoardSummary(
      warehouseId: warehouseId,
      stage: stage,
    );
  }
}
