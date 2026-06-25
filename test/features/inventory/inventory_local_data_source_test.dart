import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart';
import 'package:production_inventory_system/features/inventory/0_data/data_sources/inventory_local_data_source.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_sku_location_snapshot.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_storage_zone.dart';

void main() {
  group('InventoryLocalDataSource.fetchSkuLocationSnapshot', () {
    late AppLocalDatabase database;
    late InventoryLocalDataSource dataSource;

    setUp(() async {
      database = AppLocalDatabase.forTesting(NativeDatabase.memory());
      dataSource = InventoryLocalDataSource(database: database);
    });

    tearDown(() async {
      await database.close();
    });

    test('builds SKU locations from cached warehouse tables', () async {
      await _seedVariant(database, variantId: 'variant-1', sku: 'SKU-1');
      await _seedVariant(database, variantId: 'variant-2', sku: 'SKU-2');
      await _seedWarehouseLayout(database);

      await database
          .into(database.inventoryStockEntries)
          .insert(
            InventoryStockEntriesCompanion.insert(
              id: 'warehouse-1::variant-1',
              variantId: 'variant-1',
              warehouseId: 'warehouse-1',
              quantityOnHand: const Value(4),
            ),
          );
      await database
          .into(database.inventoryStockEntries)
          .insert(
            InventoryStockEntriesCompanion.insert(
              id: 'warehouse-1::variant-2',
              variantId: 'variant-2',
              warehouseId: 'warehouse-1',
              quantityOnHand: const Value(1),
            ),
          );

      final InventorySkuLocationSnapshot snapshot = await dataSource
          .fetchSkuLocationSnapshot(warehouseId: 'warehouse-1');

      expect(snapshot.totalFinishedUnits, 12);
      expect(snapshot.openUnits, 3);
      expect(snapshot.bulkUnits, 8);
      expect(snapshot.pickUnits, 1);
      expect(snapshot.variants, hasLength(2));

      final InventorySkuLocationVariantSummary first = snapshot.variants.first;
      expect(first.variant.id, 'variant-1');
      expect(first.totalUnits, 11);
      expect(first.openUnits, 2);
      expect(first.bulkUnits, 8);
      expect(first.pickUnits, 1);
      expect(first.variant.quantityOnHand, 4);

      expect(first.locations, hasLength(3));
      expect(first.locations[0].zoneType, WarehouseZoneType.bulkZone);
      expect(first.locations[0].zoneName, 'Bulk North');
      expect(first.locations[0].binCode, 'BK-01');
      expect(first.locations[0].cellLabel, 'B1');
      expect(first.locations[0].entryCode, 'BULK-001');
      expect(first.locations[0].quantity, 8);

      expect(first.locations[1].zoneType, WarehouseZoneType.openBin);
      expect(first.locations[1].zoneName, 'Open A');
      expect(first.locations[1].binCode, 'OB-01');
      expect(first.locations[1].cellLabel, 'A1');
      expect(first.locations[1].entryCode, isNull);
      expect(first.locations[1].quantity, 2);

      expect(first.locations[2].zoneType, WarehouseZoneType.pickZone);
      expect(first.locations[2].zoneName, 'Pick Front');
      expect(first.locations[2].binCode, 'PK-01');
      expect(first.locations[2].cellLabel, 'P1');
      expect(first.locations[2].quantity, 1);
    });

    test('skips items when cached bin metadata is missing', () async {
      await _seedVariant(database, variantId: 'variant-1', sku: 'SKU-1');

      await database
          .into(database.warehouseStorageBins)
          .insert(
            WarehouseStorageBinsCompanion.insert(
              id: 'bin-missing-group',
              warehouseId: 'warehouse-1',
              groupId: 'missing-group',
              cellLabel: 'X1',
              binCode: 'MISS-01',
              currentProductVariantId: const Value('variant-1'),
              packedItemCount: const Value(3),
            ),
          );

      final InventorySkuLocationSnapshot snapshot = await dataSource
          .fetchSkuLocationSnapshot(warehouseId: 'warehouse-1');

      expect(snapshot.totalFinishedUnits, 0);
      expect(snapshot.variants, isEmpty);
    });
  });
}

Future<void> _seedVariant(
  AppLocalDatabase database, {
  required String variantId,
  required String sku,
}) async {
  await database
      .into(database.products)
      .insert(
        ProductsCompanion.insert(
          id: 'product-${variantId}',
          productCode: 'PC-${variantId.toUpperCase()}',
          productName: 'Product $variantId',
          warehouseId: const Value('warehouse-1'),
        ),
      );
  await database
      .into(database.productVariants)
      .insert(
        ProductVariantsCompanion.insert(
          id: variantId,
          productId: 'product-${variantId}',
          sku: sku,
          color: 'Blue',
          size: 'L',
          unit: const Value('pcs'),
        ),
      );
}

Future<void> _seedWarehouseLayout(AppLocalDatabase database) async {
  await database
      .into(database.warehouseStorageZoneGroups)
      .insert(
        WarehouseStorageZoneGroupsCompanion.insert(
          id: 'group-open',
          warehouseId: 'warehouse-1',
          zoneType: 'open_bin',
          name: 'Open A',
          labelPrefix: const Value('OB'),
        ),
      );
  await database
      .into(database.warehouseStorageZoneGroups)
      .insert(
        WarehouseStorageZoneGroupsCompanion.insert(
          id: 'group-bulk',
          warehouseId: 'warehouse-1',
          zoneType: 'bulk_zone',
          name: 'Bulk North',
          labelPrefix: const Value('BK'),
        ),
      );
  await database
      .into(database.warehouseStorageZoneGroups)
      .insert(
        WarehouseStorageZoneGroupsCompanion.insert(
          id: 'group-pick',
          warehouseId: 'warehouse-1',
          zoneType: 'pick_zone',
          name: 'Pick Front',
          labelPrefix: const Value('PK'),
        ),
      );

  await database
      .into(database.warehouseStorageBins)
      .insert(
        WarehouseStorageBinsCompanion.insert(
          id: 'bin-open-1',
          warehouseId: 'warehouse-1',
          groupId: 'group-open',
          cellLabel: 'A1',
          binCode: 'OB-01',
          currentProductVariantId: const Value('variant-1'),
          packedItemCount: const Value(2),
        ),
      );
  await database
      .into(database.warehouseStorageBins)
      .insert(
        WarehouseStorageBinsCompanion.insert(
          id: 'bin-bulk-1',
          warehouseId: 'warehouse-1',
          groupId: 'group-bulk',
          cellLabel: 'B1',
          binCode: 'BK-01',
        ),
      );
  await database
      .into(database.warehouseStorageBins)
      .insert(
        WarehouseStorageBinsCompanion.insert(
          id: 'bin-pick-1',
          warehouseId: 'warehouse-1',
          groupId: 'group-pick',
          cellLabel: 'P1',
          binCode: 'PK-01',
          currentProductVariantId: const Value('variant-1'),
          packedItemCount: const Value(1),
        ),
      );
  await database
      .into(database.warehouseStorageBins)
      .insert(
        WarehouseStorageBinsCompanion.insert(
          id: 'bin-open-2',
          warehouseId: 'warehouse-1',
          groupId: 'group-open',
          cellLabel: 'A2',
          binCode: 'OB-02',
          currentProductVariantId: const Value('variant-2'),
          packedItemCount: const Value(1),
        ),
      );

  await database
      .into(database.warehouseBulkEntries)
      .insert(
        WarehouseBulkEntriesCompanion.insert(
          id: 'bulk-entry-1',
          warehouseId: 'warehouse-1',
          bulkBinId: 'bin-bulk-1',
          productVariantId: 'variant-1',
          entryCode: 'BULK-001',
          quantity: const Value(8),
        ),
      );
}
