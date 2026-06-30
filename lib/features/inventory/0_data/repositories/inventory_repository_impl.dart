import 'package:production_system_online/features/inventory/0_data/data_sources/inventory_remote_data_source.dart';
import 'package:production_system_online/features/inventory/0_data/models/inventory_product.dart';
import 'package:production_system_online/features/inventory/0_data/models/inventory_product_variant.dart';
import 'package:production_system_online/features/inventory/0_data/models/inventory_product_variant_lookup.dart';
import 'package:production_system_online/features/inventory/0_data/models/inventory_sku_location_snapshot.dart';
import 'package:production_system_online/features/inventory/1_domain/repositories/inventory_repository.dart';

class InventoryRepositoryImpl implements InventoryRepository {
  const InventoryRepositoryImpl({
    required InventoryRemoteDataSource remoteDataSource,
  }) : _remoteDataSource = remoteDataSource;

  final InventoryRemoteDataSource _remoteDataSource;

  @override
  Future<List<InventoryProduct>> fetchProducts({
    required String warehouseId,
  }) {
    return _remoteDataSource.fetchProducts(warehouseId: warehouseId);
  }

  @override
  Future<List<InventoryProductVariant>> fetchProductVariants({
    required String warehouseId,
    required String productId,
  }) {
    return _remoteDataSource.fetchProductVariants(
      warehouseId: warehouseId,
      productId: productId,
    );
  }

  @override
  Future<List<InventoryProductVariantLookup>> fetchAllProductVariants({
    required String warehouseId,
  }) {
    return _remoteDataSource.fetchAllProductVariants(warehouseId: warehouseId);
  }

  @override
  Future<List<InventoryProductVariantLookup>>
  fetchGlobalProductVariants() {
    return _remoteDataSource.fetchGlobalProductVariants();
  }

  @override
  Future<InventorySkuLocationSnapshot> fetchSkuLocationSnapshot({
    required String warehouseId,
  }) {
    return _remoteDataSource.fetchSkuLocationSnapshot(warehouseId: warehouseId);
  }

  @override
  Future<InventoryProduct> createProduct({
    required String warehouseId,
    required String productCode,
    required String productName,
    required String? category,
    required String? brand,
    required String? description,
  }) {
    return _remoteDataSource.createProduct(
      warehouseId: warehouseId,
      productCode: productCode,
      productName: productName,
      category: category,
      brand: brand,
      description: description,
    );
  }

  @override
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
    return _remoteDataSource.createProductVariants(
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
}
