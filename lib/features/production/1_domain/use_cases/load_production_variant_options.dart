import 'package:production_inventory_system/features/inventory/1_domain/services/inventory_enrollment_service.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_variant_option.dart';

class LoadProductionVariantOptions {
  const LoadProductionVariantOptions({
    required InventoryEnrollmentService inventoryEnrollmentService,
  }) : _inventoryEnrollmentService = inventoryEnrollmentService;

  final InventoryEnrollmentService _inventoryEnrollmentService;

  Future<List<ProductionVariantOption>> call({
    required String warehouseId,
  }) async {
    final lookups = await _inventoryEnrollmentService
        .fetchGlobalProductVariants();
    return lookups.map(ProductionVariantOption.fromLookup).toList();
  }
}
