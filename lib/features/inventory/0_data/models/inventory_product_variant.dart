class InventoryProductVariant {
  const InventoryProductVariant({
    required this.id,
    required this.productId,
    required this.sku,
    required this.color,
    required this.size,
    required this.unit,
    required this.costPrice,
    required this.sellingPrice,
    required this.reorderLevel,
    this.quantityOnHand = 0,
  });

  final String id;
  final String productId;
  final String sku;
  final String color;
  final String size;
  final String unit;
  final num costPrice;
  final num sellingPrice;
  final int reorderLevel;
  final int quantityOnHand;

  factory InventoryProductVariant.fromMap(Map<String, dynamic> map) {
    return InventoryProductVariant(
      id: map['id'] as String,
      productId: map['product_id'] as String,
      sku: map['sku'] as String,
      color: map['color'] as String,
      size: map['size'] as String,
      unit: map['unit'] as String,
      costPrice: map['cost_price'] as num? ?? 0,
      sellingPrice: map['selling_price'] as num? ?? 0,
      reorderLevel: map['reorder_level'] as int? ?? 0,
      quantityOnHand: map['quantity_on_hand'] as int? ?? 0,
    );
  }
}
