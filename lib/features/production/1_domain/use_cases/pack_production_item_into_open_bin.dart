import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';

class PackProductionItemIntoOpenBin {
  const PackProductionItemIntoOpenBin({
    required ProductionOrderRepository repository,
  }) : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<void> call({
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String openBinId,
  }) {
    return _repository.packProductionItemIntoOpenBin(
      productionOrderDetailId: productionOrderDetailId,
      itemIdentifier: itemIdentifier,
      openBinId: openBinId,
    );
  }
}
