import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/features/inventory/0_data/data_sources/inventory_local_data_source.dart';
import 'package:production_inventory_system/features/inventory/0_data/data_sources/inventory_remote_data_source.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant_lookup.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_sku_location_snapshot.dart';
import 'package:production_inventory_system/features/inventory/1_domain/repositories/inventory_repository.dart';

class InventoryRepositoryImpl implements InventoryRepository {
  const InventoryRepositoryImpl({
    required InventoryLocalDataSource localDataSource,
    required InventoryRemoteDataSource remoteDataSource,
    required AppSessionController sessionController,
  }) : _localDataSource = localDataSource,
       _remoteDataSource = remoteDataSource,
       _sessionController = sessionController;

  final InventoryLocalDataSource _localDataSource;
  final InventoryRemoteDataSource _remoteDataSource;
  final AppSessionController _sessionController;

  @override
  Future<List<InventoryProduct>> fetchProducts({
    required String warehouseId,
  }) async {
    return _localDataSource.fetchProducts(warehouseId: warehouseId);
  }

  @override
  Future<List<InventoryProductVariant>> fetchProductVariants({
    required String warehouseId,
    required String productId,
  }) async {
    return _localDataSource.fetchProductVariants(
      warehouseId: warehouseId,
      productId: productId,
    );
  }

  @override
  Future<List<InventoryProductVariantLookup>> fetchAllProductVariants({
    required String warehouseId,
  }) async {
    return _localDataSource.fetchAllProductVariants(warehouseId: warehouseId);
  }

  @override
  Future<List<InventoryProductVariantLookup>>
  fetchGlobalProductVariants() async {
    return _localDataSource.fetchGlobalProductVariants();
  }

  @override
  Future<InventorySkuLocationSnapshot> fetchSkuLocationSnapshot({
    required String warehouseId,
  }) async {
    final InventorySkuLocationSnapshot localSnapshot =
        await _localDataSource.fetchSkuLocationSnapshot(
          warehouseId: warehouseId,
        );
    if (_hasSnapshotData(localSnapshot) || _sessionController.isOfflineMode) {
      return localSnapshot;
    }

    try {
      final InventorySkuLocationSnapshot remoteSnapshot =
          await _remoteDataSource.fetchSkuLocationSnapshot(
            warehouseId: warehouseId,
          );
      if (_hasSnapshotData(remoteSnapshot)) {
        await _localDataSource.cacheVariantLookups(
          warehouseId: warehouseId,
          lookups: remoteSnapshot.variants
              .map(
                (InventorySkuLocationVariantSummary summary) => summary.variant,
              )
              .toList(growable: false),
        );
      }
      return remoteSnapshot;
    } catch (_) {
      return localSnapshot;
    }
  }

  bool _hasSnapshotData(InventorySkuLocationSnapshot snapshot) {
    return snapshot.variants.isNotEmpty || snapshot.totalFinishedUnits > 0;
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
