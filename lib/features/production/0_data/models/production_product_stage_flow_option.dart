class ProductionProductStageFlowOption {
  const ProductionProductStageFlowOption({
    required this.id,
    required this.code,
    required this.name,
    required this.sortOrder,
    required this.isRequired,
    required this.isActive,
  });

  final String id;
  final String code;
  final String name;
  final int sortOrder;
  final bool isRequired;
  final bool isActive;
}

class ProductionResizeVariantOption {
  const ProductionResizeVariantOption({
    required this.id,
    required this.sku,
    required this.color,
    required this.sizePrefix,
    required this.sizeName,
  });

  final String id;
  final String sku;
  final String color;
  final String? sizePrefix;
  final String? sizeName;

  String get label {
    final String sizeLabel = sizePrefix?.trim().isNotEmpty == true
        ? sizePrefix!.trim()
        : sizeName?.trim().isNotEmpty == true
        ? sizeName!.trim()
        : 'Unknown size';
    return sku.trim().isEmpty ? sizeLabel : '$sizeLabel • $sku';
  }
}
