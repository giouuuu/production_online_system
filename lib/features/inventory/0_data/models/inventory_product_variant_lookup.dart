class InventoryProductVariantLookup {
  const InventoryProductVariantLookup({
    required this.id,
    required this.productId,
    required this.productCode,
    required this.productName,
    required this.fabricTypeId,
    required this.fabricName,
    required this.sku,
    required this.color,
    required this.size,
    required this.unit,
    required this.quantityOnHand,
  });

  final String id;
  final String productId;
  final String productCode;
  final String productName;
  final String? fabricTypeId;
  final String? fabricName;
  final String sku;
  final String color;
  final String size;
  final String unit;
  final int quantityOnHand;

  String get displayLabel => '$productName • $color / $size • $sku';

  String get searchIndex =>
      '$productName $productCode $sku $color $size'.toLowerCase();

  factory InventoryProductVariantLookup.fromMap(Map<String, dynamic> map) {
    final Map<String, dynamic> product =
        map['products'] as Map<String, dynamic>? ?? <String, dynamic>{};

    return InventoryProductVariantLookup(
      id: map['id'] as String,
      productId: map['product_id'] as String,
      productCode: product['product_code'] as String? ?? '',
      productName: product['product_name'] as String? ?? 'Unnamed Product',
      fabricTypeId: map['fabric_type_id'] as String?,
      fabricName: map['fabric_name'] as String?,
      sku: map['sku'] as String? ?? '',
      color: map['color'] as String? ?? '',
      size: map['size'] as String? ?? '',
      unit: map['unit'] as String? ?? 'pcs',
      quantityOnHand: map['quantity_on_hand'] as int? ?? 0,
    );
  }
}
