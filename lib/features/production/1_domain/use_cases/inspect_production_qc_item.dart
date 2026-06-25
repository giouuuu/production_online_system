import 'package:production_inventory_system/features/production/0_data/models/production_unit_item.dart';
import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class InspectProductionQcItem {
  const InspectProductionQcItem({required ProductionOrderRepository repository})
    : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<void> call({
    required ProductionUnitItem item,
    required String resolution,
    String? returnStageId,
  }) {
    return _repository.inspectProductionQcItem(
      item: item,
      resolution: resolution,
      returnStageId: returnStageId,
    );
  }
}
