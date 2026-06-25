import 'package:production_inventory_system/features/production/0_data/models/production_variant_option.dart';

class ProductionOrderFormState {
  const ProductionOrderFormState({
    required this.variantOptions,
    required this.isLoadingVariants,
    required this.isSaving,
    this.variantLoadError,
    this.submissionError,
    this.didSaveSucceed = false,
  });

  const ProductionOrderFormState.initial()
    : variantOptions = const <ProductionVariantOption>[],
      isLoadingVariants = true,
      isSaving = false,
      variantLoadError = null,
      submissionError = null,
      didSaveSucceed = false;

  final List<ProductionVariantOption> variantOptions;
  final bool isLoadingVariants;
  final bool isSaving;
  final String? variantLoadError;
  final String? submissionError;
  final bool didSaveSucceed;

  ProductionOrderFormState copyWith({
    List<ProductionVariantOption>? variantOptions,
    bool? isLoadingVariants,
    bool? isSaving,
    String? variantLoadError,
    String? submissionError,
    bool? didSaveSucceed,
    bool clearVariantLoadError = false,
    bool clearSubmissionError = false,
  }) {
    return ProductionOrderFormState(
      variantOptions: variantOptions ?? this.variantOptions,
      isLoadingVariants: isLoadingVariants ?? this.isLoadingVariants,
      isSaving: isSaving ?? this.isSaving,
      variantLoadError: clearVariantLoadError
          ? null
          : variantLoadError ?? this.variantLoadError,
      submissionError: clearSubmissionError
          ? null
          : submissionError ?? this.submissionError,
      didSaveSucceed: didSaveSucceed ?? this.didSaveSucceed,
    );
  }
}
