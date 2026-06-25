import 'package:production_inventory_system/features/production/0_data/models/production_unit_item.dart';
import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class CompleteRedoProductionItem {
  const CompleteRedoProductionItem({
    required ProductionOrderRepository repository,
  }) : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<void> call({required ProductionUnitItem item}) {
    return _repository.completeRedoProductionItem(item: item);
  }
}
