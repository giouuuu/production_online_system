import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant_lookup.dart';

class ProductionVariantOption {
  const ProductionVariantOption({
    required this.variantId,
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

  final String variantId;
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

  String get helperLabel =>
      'Code: $productCode • On hand: $quantityOnHand $unit';

  String get searchIndex =>
      '$productName $productCode $sku $color $size'.toLowerCase();

  factory ProductionVariantOption.fromLookup(
    InventoryProductVariantLookup lookup,
  ) {
    return ProductionVariantOption(
      variantId: lookup.id,
      productId: lookup.productId,
      productCode: lookup.productCode,
      productName: lookup.productName,
      fabricTypeId: lookup.fabricTypeId,
      fabricName: lookup.fabricName,
      sku: lookup.sku,
      color: lookup.color,
      size: lookup.size,
      unit: lookup.unit,
      quantityOnHand: lookup.quantityOnHand,
    );
  }
}
