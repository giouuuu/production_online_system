import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:production_system_online/features/production/1_domain/use_cases/load_production_order_list.dart';
import 'package:production_system_online/features/production/2_presentation/bloc/production_order_list_event.dart';
import 'package:production_system_online/features/production/2_presentation/bloc/production_order_list_state.dart';

class ProductionOrderListBloc
    extends Bloc<ProductionOrderListEvent, ProductionOrderListState> {
  ProductionOrderListBloc({
    required LoadProductionOrderList loadProductionOrderList,
  }) : _loadProductionOrderList = loadProductionOrderList,
       super(const ProductionOrderListState.initial()) {
    on<LoadProductionOrderListEvent>(_onLoad);
  }

  final LoadProductionOrderList _loadProductionOrderList;

  Future<void> _onLoad(
    LoadProductionOrderListEvent event,
    Emitter<ProductionOrderListState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, clearErrorMessage: true));

    try {
      final orders = await _loadProductionOrderList(
        warehouseId: event.warehouseId,
      );
      emit(
        state.copyWith(
          orders: orders,
          isLoading: false,
          clearErrorMessage: true,
        ),
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[ProductionOrderListBloc] Failed to load production orders: $error',
      );
      debugPrint('[ProductionOrderListBloc] Stack trace:\n$stackTrace');
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: error is StateError
              ? error.message
              : 'Unable to load production orders right now.',
        ),
      );
    }
  }
}
