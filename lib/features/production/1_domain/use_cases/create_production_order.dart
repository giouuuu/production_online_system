import 'package:production_inventory_system/features/production/0_data/models/production_order_upsert_input.dart';
import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class CreateProductionOrder {
  const CreateProductionOrder({required ProductionOrderRepository repository})
    : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<String> call({required ProductionOrderUpsertInput input}) {
    return _repository.createProductionOrder(input: input);
  }
}
