import 'package:production_inventory_system/features/production/1_domain/entities/production_stage_board_snapshot.dart';

class ProductionStageWorkspaceState {
  const ProductionStageWorkspaceState({
    required this.snapshot,
    required this.isLoading,
    required this.isSaving,
    this.loadError,
    this.feedbackMessage,
  });

  const ProductionStageWorkspaceState.initial()
    : snapshot = null,
      isLoading = true,
      isSaving = false,
      loadError = null,
      feedbackMessage = null;

  final ProductionStageBoardSnapshot? snapshot;
  final bool isLoading;
  final bool isSaving;
  final String? loadError;
  final String? feedbackMessage;

  ProductionStageWorkspaceState copyWith({
    ProductionStageBoardSnapshot? snapshot,
    bool? isLoading,
    bool? isSaving,
    String? loadError,
    String? feedbackMessage,
    bool clearLoadError = false,
    bool clearFeedbackMessage = false,
  }) {
    return ProductionStageWorkspaceState(
      snapshot: snapshot ?? this.snapshot,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      loadError: clearLoadError ? null : loadError ?? this.loadError,
      feedbackMessage: clearFeedbackMessage
          ? null
          : feedbackMessage ?? this.feedbackMessage,
    );
  }
}
