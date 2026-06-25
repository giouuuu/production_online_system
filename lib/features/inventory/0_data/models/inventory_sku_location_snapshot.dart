import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant_lookup.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_storage_zone.dart';

class InventorySkuLocationSnapshot {
  const InventorySkuLocationSnapshot({
    required this.variants,
    required this.totalFinishedUnits,
    required this.openUnits,
    required this.bulkUnits,
    required this.pickUnits,
  });

  final List<InventorySkuLocationVariantSummary> variants;
  final int totalFinishedUnits;
  final int openUnits;
  final int bulkUnits;
  final int pickUnits;
}

class InventorySkuLocationVariantSummary {
  const InventorySkuLocationVariantSummary({
    required this.variant,
    required this.totalUnits,
    required this.openUnits,
    required this.bulkUnits,
    required this.pickUnits,
    required this.locations,
  });

  final InventoryProductVariantLookup variant;
  final int totalUnits;
  final int openUnits;
  final int bulkUnits;
  final int pickUnits;
  final List<InventorySkuLocationEntry> locations;

  String get searchIndex {
    final String locationTerms = locations
        .map((InventorySkuLocationEntry entry) {
          return '${entry.zoneName} ${entry.binCode} ${entry.cellLabel} ${entry.entryCode ?? ''}';
        })
        .join(' ');
    return '${variant.searchIndex} $locationTerms'.toLowerCase();
  }
}

class InventorySkuLocationEntry {
  const InventorySkuLocationEntry({
    required this.binId,
    required this.zoneType,
    required this.zoneName,
    required this.binCode,
    required this.cellLabel,
    this.entryCode,
    required this.quantity,
  });

  final String binId;
  final WarehouseZoneType zoneType;
  final String zoneName;
  final String binCode;
  final String cellLabel;
  final String? entryCode;
  final int quantity;
}
