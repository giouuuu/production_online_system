import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:production_system_online/core/rbac/route_access.dart';
import 'package:production_system_online/features/production/1_domain/use_cases/check_production_order_number_exists.dart';
import 'package:production_system_online/features/production/1_domain/use_cases/create_production_order.dart';
import 'package:production_system_online/features/production/1_domain/use_cases/load_production_variant_options.dart';
import 'package:production_system_online/features/production/2_presentation/bloc/production_order_form_event.dart';
import 'package:production_system_online/features/production/2_presentation/bloc/production_order_form_state.dart';

class ProductionOrderFormBloc
    extends Bloc<ProductionOrderFormEvent, ProductionOrderFormState> {
  ProductionOrderFormBloc({
    required LoadProductionVariantOptions loadProductionVariantOptions,
    required CheckProductionOrderNumberExists checkProductionOrderNumberExists,
    required CreateProductionOrder createProductionOrder,
  }) : _loadProductionVariantOptions = loadProductionVariantOptions,
       _checkProductionOrderNumberExists = checkProductionOrderNumberExists,
       _createProductionOrder = createProductionOrder,
       super(const ProductionOrderFormState.initial()) {
    on<LoadProductionVariantsEvent>(_onLoadVariants);
    on<SubmitProductionOrderFormEvent>(_onSubmit);
  }

  final LoadProductionVariantOptions _loadProductionVariantOptions;
  final CheckProductionOrderNumberExists _checkProductionOrderNumberExists;
  final CreateProductionOrder _createProductionOrder;

  Future<void> _onLoadVariants(
    LoadProductionVariantsEvent event,
    Emitter<ProductionOrderFormState> emit,
  ) async {
    emit(
      state.copyWith(
        isLoadingVariants: true,
        clearVariantLoadError: true,
        didSaveSucceed: false,
      ),
    );

    try {
      final options = await _loadProductionVariantOptions(
        warehouseId: event.warehouseId,
      );
      emit(
        state.copyWith(
          variantOptions: options,
          isLoadingVariants: false,
          clearVariantLoadError: true,
        ),
      );
    } on RouteAccessDeniedException catch (error) {
      emit(state.copyWith(isSaving: false, submissionError: error.message));
    } catch (_) {
      emit(
        state.copyWith(
          isLoadingVariants: false,
          variantLoadError:
              'Unable to load product variants for this warehouse right now.',
        ),
      );
    }
  }

  Future<void> _onSubmit(
    SubmitProductionOrderFormEvent event,
    Emitter<ProductionOrderFormState> emit,
  ) async {
    debugPrint(
      '[ProductionOrderCreate][Form] submit po=${event.input.poNumber} '
      'warehouse=${event.input.warehouseId} lines=${event.input.lines.length}',
    );
    emit(
      state.copyWith(
        isSaving: true,
        clearSubmissionError: true,
        didSaveSucceed: false,
      ),
    );

    try {
      debugPrint(
        '[ProductionOrderCreate][Form] checking duplicate po=${event.input.poNumber}',
      );
      final bool exists = await _checkProductionOrderNumberExists(
        warehouseId: event.input.warehouseId,
        poNumber: event.input.poNumber,
      );
      debugPrint(
        '[ProductionOrderCreate][Form] duplicateCheck exists=$exists '
        'po=${event.input.poNumber}',
      );
      if (exists) {
        emit(
          state.copyWith(
            isSaving: false,
            submissionError: 'PO number already exists in this warehouse.',
          ),
        );
        return;
      }

      debugPrint(
        '[ProductionOrderCreate][Form] creating po=${event.input.poNumber}',
      );
      await _createProductionOrder(input: event.input);
      debugPrint(
        '[ProductionOrderCreate][Form] create success po=${event.input.poNumber}',
      );
      emit(
        state.copyWith(
          isSaving: false,
          didSaveSucceed: true,
          clearSubmissionError: true,
        ),
      );
    } on RouteAccessDeniedException catch (error) {
      emit(state.copyWith(isSaving: false, submissionError: error.message));
    } catch (error, stackTrace) {
      debugPrint(
        '[ProductionOrderCreate][Form] create failed po=${event.input.poNumber} '
        'error=$error\n$stackTrace',
      );
      final String message = error is StateError
          ? error.message
          : 'Unable to create production order right now.';
      emit(
        state.copyWith(
          isSaving: false,
          submissionError: message,
        ),
      );
    }
  }
}
