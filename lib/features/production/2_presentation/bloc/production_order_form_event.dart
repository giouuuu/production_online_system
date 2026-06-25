import 'package:production_inventory_system/features/production/0_data/models/production_order_upsert_input.dart';

class ProductionOrderFormEvent {
  const ProductionOrderFormEvent._();

  const factory ProductionOrderFormEvent.loadVariants({
    required String warehouseId,
  }) = LoadProductionVariantsEvent;

  const factory ProductionOrderFormEvent.submit({
    required ProductionOrderUpsertInput input,
  }) = SubmitProductionOrderFormEvent;
}

class LoadProductionVariantsEvent extends ProductionOrderFormEvent {
  const LoadProductionVariantsEvent({required this.warehouseId}) : super._();

  final String warehouseId;
}

class SubmitProductionOrderFormEvent extends ProductionOrderFormEvent {
  const SubmitProductionOrderFormEvent({required this.input}) : super._();

  final ProductionOrderUpsertInput input;
}
