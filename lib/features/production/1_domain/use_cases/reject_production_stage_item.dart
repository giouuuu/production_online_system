import 'package:production_inventory_system/features/production/1_domain/repositories/production_order_repository.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_stage_rejection_panel.dart';

class RejectProductionStageItem {
  const RejectProductionStageItem({
    required ProductionOrderRepository repository,
  }) : _repository = repository;

  final ProductionOrderRepository _repository;

  Future<String> call({
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String reason,
    required List<RejectedPanelDraft> rejectedPanels,
  }) {
    return _repository.rejectProductionStageItem(
      productionOrderDetailId: productionOrderDetailId,
      itemIdentifier: itemIdentifier,
      reason: reason,
      rejectedPanels: rejectedPanels,
    );
  }
}
