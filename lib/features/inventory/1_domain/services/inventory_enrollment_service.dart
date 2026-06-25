import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant_lookup.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_sku_location_snapshot.dart';
import 'package:production_inventory_system/features/inventory/1_domain/repositories/inventory_repository.dart';

class InventoryEnrollmentService {
  const InventoryEnrollmentService({
    required InventoryRepository inventoryRepository,
  }) : _inventoryRepository = inventoryRepository;

  final InventoryRepository _inventoryRepository;

  Future<List<InventoryProduct>> fetchProducts({required String warehouseId}) {
    return _inventoryRepository.fetchProducts(warehouseId: warehouseId);
  }

  Future<List<InventoryProductVariant>> fetchProductVariants({
    required String warehouseId,
    required String productId,
  }) {
    return _inventoryRepository.fetchProductVariants(
      warehouseId: warehouseId,
      productId: productId,
    );
  }

  Future<List<InventoryProductVariantLookup>> fetchAllProductVariants({
    required String warehouseId,
  }) {
    return _inventoryRepository.fetchAllProductVariants(
      warehouseId: warehouseId,
    );
  }

  Future<List<InventoryProductVariantLookup>> fetchGlobalProductVariants() {
    return _inventoryRepository.fetchGlobalProductVariants();
  }

  Future<InventorySkuLocationSnapshot> fetchSkuLocationSnapshot({
    required String warehouseId,
  }) {
    return _inventoryRepository.fetchSkuLocationSnapshot(
      warehouseId: warehouseId,
    );
  }

  Future<InventoryProduct> createProduct({
    required String warehouseId,
    required String productCode,
    required String productName,
    required String? category,
    required String? brand,
    required String? description,
  }) {
    return _inventoryRepository.createProduct(
      warehouseId: warehouseId,
      productCode: productCode,
      productName: productName,
      category: category,
      brand: brand,
      description: description,
    );
  }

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
  }) {
    return _inventoryRepository.createProductVariants(
      warehouseId: warehouseId,
      productId: productId,
      productCode: productCode,
      colors: colors,
      sizes: sizes,
      unit: unit,
      costPrice: costPrice,
      sellingPrice: sellingPrice,
      reorderLevel: reorderLevel,
      initialQuantity: initialQuantity,
    );
  }

  Future<void> createProductEnrollment({
    required String warehouseId,
    required String productCode,
    required String productName,
    required List<String> colors,
    required List<String> sizes,
    required String? category,
    required String? brand,
    required String? description,
    required String unit,
    required double costPrice,
    required double sellingPrice,
    required int reorderLevel,
    required int initialQuantity,
  }) async {
    final InventoryProduct product = await createProduct(
      warehouseId: warehouseId,
      productCode: productCode,
      productName: productName,
      category: category,
      brand: brand,
      description: description,
    );

    await createProductVariants(
      warehouseId: warehouseId,
      productId: product.id,
      productCode: product.productCode,
      colors: colors,
      sizes: sizes,
      unit: unit,
      costPrice: costPrice,
      sellingPrice: sellingPrice,
      reorderLevel: reorderLevel,
      initialQuantity: initialQuantity,
    );
  }
}
