class ProductionStageRejectionPanel {
  const ProductionStageRejectionPanel({
    required this.id,
    required this.panelCode,
    required this.panelName,
    required this.isRequired,
  });

  final String id;
  final String panelCode;
  final String panelName;
  final bool isRequired;

  factory ProductionStageRejectionPanel.fromMap(Map<String, dynamic> map) {
    return ProductionStageRejectionPanel(
      id: map['id'] as String,
      panelCode: map['panel_code'] as String? ?? '',
      panelName: map['panel_name'] as String? ?? '',
      isRequired: map['is_required'] as bool? ?? false,
    );
  }
}

class RejectedPanelDraft {
  const RejectedPanelDraft({
    required this.productCategoryPanelId,
    required this.panelCode,
    required this.panelName,
    this.problemNote,
  });

  final String productCategoryPanelId;
  final String panelCode;
  final String panelName;
  final String? problemNote;

  Map<String, dynamic> toRpcJson() => <String, dynamic>{
    'product_category_panel_id': productCategoryPanelId,
    'panel_code': panelCode,
    'panel_name': panelName,
    'problem_note': problemNote?.trim().isEmpty ?? true
        ? null
        : problemNote!.trim(),
  };
}
