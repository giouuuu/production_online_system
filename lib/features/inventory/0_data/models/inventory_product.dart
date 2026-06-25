class InventoryProduct {
  const InventoryProduct({
    required this.id,
    required this.warehouseId,
    required this.productCode,
    required this.productName,
    required this.category,
    required this.brand,
    required this.description,
    this.variantCount = 0,
  });

  final String id;
  final String warehouseId;
  final String productCode;
  final String productName;
  final String? category;
  final String? brand;
  final String? description;
  final int variantCount;

  factory InventoryProduct.fromMap(Map<String, dynamic> map) {
    return InventoryProduct(
      id: map['id'] as String,
      warehouseId: map['warehouse_id'] as String,
      productCode: map['product_code'] as String,
      productName: map['product_name'] as String,
      category: map['category'] as String?,
      brand: map['brand'] as String?,
      description: map['description'] as String?,
      variantCount: map['variant_count'] as int? ?? 0,
    );
  }
}
