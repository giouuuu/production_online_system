import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant_lookup.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_sku_location_snapshot.dart';

abstract class InventoryRepository {
  Future<List<InventoryProduct>> fetchProducts({required String warehouseId});

  Future<List<InventoryProductVariant>> fetchProductVariants({
    required String warehouseId,
    required String productId,
  });

  Future<List<InventoryProductVariantLookup>> fetchAllProductVariants({
    required String warehouseId,
  });

  Future<List<InventoryProductVariantLookup>> fetchGlobalProductVariants();

  Future<InventorySkuLocationSnapshot> fetchSkuLocationSnapshot({
    required String warehouseId,
  });

  Future<InventoryProduct> createProduct({
    required String warehouseId,
    required String productCode,
    required String productName,
    required String? category,
    required String? brand,
    required String? description,
  });

  Future<List<InventoryProductVariant>> createProductVariants({
    required String warehouseId,
    required String productId,
    required String productCode,
    required List<String> colors,
    required List<String> sizes,
    required String unit,
    required double costPrice,
    required double sellingPrice,
    required int reorderLevel,
    required int initialQuantity,
  });
}
