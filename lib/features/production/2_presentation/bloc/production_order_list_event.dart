class ProductionOrderListEvent {
  const ProductionOrderListEvent._();

  const factory ProductionOrderListEvent.load({required String warehouseId}) =
      LoadProductionOrderListEvent;
}

class LoadProductionOrderListEvent extends ProductionOrderListEvent {
  const LoadProductionOrderListEvent({required this.warehouseId}) : super._();

  final String warehouseId;
}
