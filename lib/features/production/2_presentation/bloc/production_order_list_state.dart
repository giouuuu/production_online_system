import 'package:production_inventory_system/features/production/0_data/models/production_order_detail.dart';

class ProductionOrderListState {
  const ProductionOrderListState({
    required this.orders,
    required this.isLoading,
    this.errorMessage,
  });

  const ProductionOrderListState.initial()
    : orders = const <ProductionOrderDetail>[],
      isLoading = true,
      errorMessage = null;

  final List<ProductionOrderDetail> orders;
  final bool isLoading;
  final String? errorMessage;

  ProductionOrderListState copyWith({
    List<ProductionOrderDetail>? orders,
    bool? isLoading,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return ProductionOrderListState(
      orders: orders ?? this.orders,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
    );
  }
}
