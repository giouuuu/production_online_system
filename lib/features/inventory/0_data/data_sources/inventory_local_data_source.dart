import 'package:drift/drift.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart'
    as db;
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant_lookup.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_sku_location_snapshot.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_storage_zone.dart';

class InventoryLocalDataSource {
  const InventoryLocalDataSource({required db.AppLocalDatabase database})
    : _database = database;

  final db.AppLocalDatabase _database;

  Future<List<InventoryProduct>> fetchProducts({
    required String warehouseId,
  }) async {
    final List<db.Product> rows =
        await (_database.select(_database.products)..where(
              (db.$ProductsTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .get();

    if (rows.isEmpty) {
      return const <InventoryProduct>[];
    }

    final Set<String> productIds = rows.map((db.Product row) => row.id).toSet();
    final List<db.ProductVariant> variants =
        await (_database.select(_database.productVariants)..where(
              (db.$ProductVariantsTable table) =>
                  table.productId.isIn(productIds),
            ))
            .get();
    final Map<String, int> variantCountByProductId = <String, int>{};
    for (final db.ProductVariant variant in variants) {
      variantCountByProductId.update(
        variant.productId,
        (int value) => value + 1,
        ifAbsent: () => 1,
      );
    }

    rows.sort((db.Product left, db.Product right) {
      return left.productName.toLowerCase().compareTo(
        right.productName.toLowerCase(),
      );
    });

    return rows
        .map(
          (db.Product row) => InventoryProduct(
            id: row.id,
            warehouseId: row.warehouseId ?? warehouseId,
            productCode: row.productCode,
            productName: row.productName,
            category: row.category,
            brand: row.brand,
            description: row.description,
            variantCount: variantCountByProductId[row.id] ?? 0,
          ),
        )
        .toList(growable: false);
  }

  Future<List<InventoryProductVariant>> fetchProductVariants({
    required String warehouseId,
    required String productId,
  }) async {
    final List<db.ProductVariant> rows =
        await (_database.select(_database.productVariants)..where(
              (db.$ProductVariantsTable table) =>
                  table.productId.equals(productId),
            ))
            .get();

    if (rows.isEmpty) {
      return const <InventoryProductVariant>[];
    }

    final Map<String, int> quantityByVariantId = await _quantityByVariantId(
      warehouseId: warehouseId,
      variantIds: rows.map((db.ProductVariant row) => row.id).toSet(),
    );

    rows.sort((db.ProductVariant left, db.ProductVariant right) {
      return left.sku.toLowerCase().compareTo(right.sku.toLowerCase());
    });

    return rows
        .map(
          (db.ProductVariant row) => InventoryProductVariant(
            id: row.id,
            productId: row.productId,
            sku: row.sku,
            color: row.color,
            size: row.size,
            unit: row.unit,
            costPrice: row.costPrice,
            sellingPrice: row.sellingPrice,
            reorderLevel: row.reorderLevel,
            quantityOnHand: quantityByVariantId[row.id] ?? 0,
          ),
        )
        .toList(growable: false);
  }

  Future<List<InventoryProductVariantLookup>> fetchAllProductVariants({
    required String warehouseId,
  }) async {
    final List<db.InventoryStockEntry> stockRows =
        await (_database.select(_database.inventoryStockEntries)..where(
              (db.$InventoryStockEntriesTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .get();

    final Set<String> variantIds = stockRows
        .map((db.InventoryStockEntry row) => row.variantId)
        .toSet();
    if (variantIds.isEmpty) {
      return const <InventoryProductVariantLookup>[];
    }

    return _lookupsForVariantIds(
      variantIds: variantIds,
      warehouseId: warehouseId,
    );
  }

  Future<List<InventoryProductVariantLookup>>
  fetchGlobalProductVariants() async {
    final List<db.ProductVariant> rows = await (_database.select(
      _database.productVariants,
    )).get();
    final Set<String> variantIds = rows
        .map((db.ProductVariant row) => row.id)
        .toSet();
    if (variantIds.isEmpty) {
      return const <InventoryProductVariantLookup>[];
    }

    return _lookupsForVariantIds(variantIds: variantIds);
  }

  Future<InventorySkuLocationSnapshot> fetchSkuLocationSnapshot({
    required String warehouseId,
  }) async {
    final List<db.WarehouseStorageZoneGroup> groupRows =
        await (_database.select(_database.warehouseStorageZoneGroups)..where(
              (db.$WarehouseStorageZoneGroupsTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.zoneType.isIn(<String>[
                    WarehouseZoneType.openBin.dbValue,
                    WarehouseZoneType.pickZone.dbValue,
                    WarehouseZoneType.bulkZone.dbValue,
                  ]),
            ))
            .get();
    if (groupRows.isEmpty) {
      return const InventorySkuLocationSnapshot(
        variants: <InventorySkuLocationVariantSummary>[],
        totalFinishedUnits: 0,
        openUnits: 0,
        bulkUnits: 0,
        pickUnits: 0,
      );
    }

    final Set<String> groupIds = groupRows
        .map((db.WarehouseStorageZoneGroup row) => row.id)
        .toSet();
    final List<db.WarehouseStorageBin> binRows =
        await (_database.select(_database.warehouseStorageBins)..where(
              (db.$WarehouseStorageBinsTable table) => table.groupId.isIn(groupIds),
            ))
            .get();
    if (binRows.isEmpty) {
      return const InventorySkuLocationSnapshot(
        variants: <InventorySkuLocationVariantSummary>[],
        totalFinishedUnits: 0,
        openUnits: 0,
        bulkUnits: 0,
        pickUnits: 0,
      );
    }

    final Set<String> binIds = binRows.map((db.WarehouseStorageBin row) => row.id).toSet();
    final List<db.WarehouseBulkEntry> bulkEntryRows = binIds.isEmpty
        ? const <db.WarehouseBulkEntry>[]
        : await (_database.select(_database.warehouseBulkEntries)..where(
                (db.$WarehouseBulkEntriesTable table) =>
                    table.bulkBinId.isIn(binIds) & table.status.equals('active'),
              ))
              .get();

    final Map<String, db.WarehouseStorageZoneGroup> groupsById =
        <String, db.WarehouseStorageZoneGroup>{
          for (final db.WarehouseStorageZoneGroup row in groupRows) row.id: row,
        };
    final Map<String, List<db.WarehouseBulkEntry>> bulkEntriesByBinId =
        <String, List<db.WarehouseBulkEntry>>{};
    for (final db.WarehouseBulkEntry row in bulkEntryRows) {
      bulkEntriesByBinId.putIfAbsent(row.bulkBinId, () => <db.WarehouseBulkEntry>[]).add(row);
    }

    final Set<String> variantIds = <String>{
      for (final db.WarehouseStorageBin row in binRows)
        if ((row.currentProductVariantId ?? '').trim().isNotEmpty &&
            row.packedItemCount > 0)
          row.currentProductVariantId!.trim(),
      for (final db.WarehouseBulkEntry row in bulkEntryRows)
        if (row.productVariantId.trim().isNotEmpty && row.quantity > 0)
          row.productVariantId.trim(),
    };
    if (variantIds.isEmpty) {
      return const InventorySkuLocationSnapshot(
        variants: <InventorySkuLocationVariantSummary>[],
        totalFinishedUnits: 0,
        openUnits: 0,
        bulkUnits: 0,
        pickUnits: 0,
      );
    }

    final Map<String, InventoryProductVariantLookup> variantsById =
        <String, InventoryProductVariantLookup>{
          for (final InventoryProductVariantLookup item
              in await _lookupsForVariantIds(
                variantIds: variantIds,
                warehouseId: warehouseId,
              ))
            item.id: item,
        };
    final Map<String, Map<String, _LocalInventoryLocation>> locationsByVariant =
        <String, Map<String, _LocalInventoryLocation>>{};
    int totalFinishedUnits = 0;
    int openUnits = 0;
    int bulkUnits = 0;
    int pickUnits = 0;

    for (final db.WarehouseStorageBin row in binRows) {
      final db.WarehouseStorageZoneGroup? storageGroup = groupsById[row.groupId];
      if (storageGroup == null) {
        continue;
      }
      final WarehouseZoneType zoneType = _parseZoneType(storageGroup.zoneType);

      if (zoneType == WarehouseZoneType.bulkZone) {
        final List<db.WarehouseBulkEntry> entries =
            bulkEntriesByBinId[row.id] ?? const <db.WarehouseBulkEntry>[];
        for (final db.WarehouseBulkEntry entry in entries) {
          final String variantId = entry.productVariantId.trim();
          if (variantId.isEmpty || entry.quantity <= 0) {
            continue;
          }
          final InventoryProductVariantLookup? variant = variantsById[variantId];
          if (variant == null) {
            continue;
          }
          final String entryCode = entry.entryCode.trim();
          final String locationKey = '${row.id}::${entryCode.isEmpty ? entry.id : entryCode}';
          _addSnapshotLocation(
            locationsByVariant: locationsByVariant,
            variantId: variant.id,
            locationKey: locationKey,
            location: _LocalInventoryLocation(
              binId: row.id,
              zoneType: zoneType,
              zoneName: storageGroup.name.trim().isEmpty
                  ? zoneType.singularLabel
                  : storageGroup.name,
              binCode: row.binCode,
              cellLabel: row.cellLabel,
              entryCode: entryCode.isEmpty ? null : entryCode,
              quantity: entry.quantity,
            ),
          );
          totalFinishedUnits += entry.quantity;
          bulkUnits += entry.quantity;
        }
        continue;
      }

      final String variantId = row.currentProductVariantId?.trim() ?? '';
      if (variantId.isEmpty || row.packedItemCount <= 0) {
        continue;
      }
      final InventoryProductVariantLookup? variant = variantsById[variantId];
      if (variant == null) {
        continue;
      }
      _addSnapshotLocation(
        locationsByVariant: locationsByVariant,
        variantId: variant.id,
        locationKey: row.id,
        location: _LocalInventoryLocation(
          binId: row.id,
          zoneType: zoneType,
          zoneName: storageGroup.name.trim().isEmpty
              ? zoneType.singularLabel
              : storageGroup.name,
          binCode: row.binCode,
          cellLabel: row.cellLabel,
          entryCode: null,
          quantity: row.packedItemCount,
        ),
      );
      totalFinishedUnits += row.packedItemCount;
      switch (zoneType) {
        case WarehouseZoneType.openBin:
          openUnits += row.packedItemCount;
        case WarehouseZoneType.pickZone:
          pickUnits += row.packedItemCount;
        case WarehouseZoneType.bulkZone:
          bulkUnits += row.packedItemCount;
      }
    }

    if (locationsByVariant.isEmpty) {
      return const InventorySkuLocationSnapshot(
        variants: <InventorySkuLocationVariantSummary>[],
        totalFinishedUnits: 0,
        openUnits: 0,
        bulkUnits: 0,
        pickUnits: 0,
      );
    }

    final List<InventorySkuLocationVariantSummary> summaries =
        <InventorySkuLocationVariantSummary>[];
    for (final MapEntry<String, Map<String, _LocalInventoryLocation>> entry
        in locationsByVariant.entries) {
      final InventoryProductVariantLookup? variant = variantsById[entry.key];
      if (variant == null) {
        continue;
      }

      int variantOpenUnits = 0;
      int variantBulkUnits = 0;
      int variantPickUnits = 0;
      final List<InventorySkuLocationEntry> locations = entry.value.values
          .map((_LocalInventoryLocation location) {
            switch (location.zoneType) {
              case WarehouseZoneType.openBin:
                variantOpenUnits += location.quantity;
              case WarehouseZoneType.bulkZone:
                variantBulkUnits += location.quantity;
              case WarehouseZoneType.pickZone:
                variantPickUnits += location.quantity;
            }
            return InventorySkuLocationEntry(
              binId: location.binId,
              zoneType: location.zoneType,
              zoneName: location.zoneName,
              binCode: location.binCode,
              cellLabel: location.cellLabel,
              entryCode: location.entryCode,
              quantity: location.quantity,
            );
          })
          .toList(growable: false);

      locations.sort((
        InventorySkuLocationEntry left,
        InventorySkuLocationEntry right,
      ) {
        final int byQuantity = right.quantity.compareTo(left.quantity);
        if (byQuantity != 0) {
          return byQuantity;
        }
        final String leftLabel =
            '${left.zoneName} ${left.binCode} ${left.cellLabel} ${left.entryCode ?? ''}';
        final String rightLabel =
            '${right.zoneName} ${right.binCode} ${right.cellLabel} ${right.entryCode ?? ''}';
        return leftLabel.compareTo(rightLabel);
      });

      summaries.add(
        InventorySkuLocationVariantSummary(
          variant: variant,
          totalUnits: variantOpenUnits + variantBulkUnits + variantPickUnits,
          openUnits: variantOpenUnits,
          bulkUnits: variantBulkUnits,
          pickUnits: variantPickUnits,
          locations: locations,
        ),
      );
    }

    summaries.sort((
      InventorySkuLocationVariantSummary left,
      InventorySkuLocationVariantSummary right,
    ) {
      final int byUnits = right.totalUnits.compareTo(left.totalUnits);
      if (byUnits != 0) {
        return byUnits;
      }
      return left.variant.sku.compareTo(right.variant.sku);
    });

    return InventorySkuLocationSnapshot(
      variants: summaries,
      totalFinishedUnits: totalFinishedUnits,
      openUnits: openUnits,
      bulkUnits: bulkUnits,
      pickUnits: pickUnits,
    );
  }

  Future<void> cacheProducts(List<InventoryProduct> products) async {
    if (products.isEmpty) {
      return;
    }
    await _database.batch((Batch batch) {
      batch.insertAllOnConflictUpdate(
        _database.products,
        products
            .map((InventoryProduct item) {
              return db.ProductsCompanion.insert(
                id: item.id,
                productCode: item.productCode,
                productName: item.productName,
                category: Value(item.category),
                brand: Value(item.brand),
                description: Value(item.description),
                warehouseId: Value(item.warehouseId),
                localUpdatedAt: Value(DateTime.now()),
                isSynced: const Value(true),
                syncAction: const Value(null),
                lastSyncedAt: Value(DateTime.now()),
              );
            })
            .toList(growable: false),
      );
    });
  }

  Future<void> cacheProductVariants({
    required String warehouseId,
    required List<InventoryProductVariant> variants,
  }) async {
    if (variants.isEmpty) {
      return;
    }
    final DateTime now = DateTime.now();
    await _database.batch((Batch batch) {
      batch.insertAllOnConflictUpdate(
        _database.productVariants,
        variants
            .map((InventoryProductVariant item) {
              return db.ProductVariantsCompanion.insert(
                id: item.id,
                productId: item.productId,
                sku: item.sku,
                color: item.color,
                size: item.size,
                unit: Value(item.unit),
                costPrice: Value(item.costPrice.toDouble()),
                sellingPrice: Value(item.sellingPrice.toDouble()),
                reorderLevel: Value(item.reorderLevel),
                localUpdatedAt: Value(now),
                isSynced: const Value(true),
                syncAction: const Value(null),
                lastSyncedAt: Value(now),
              );
            })
            .toList(growable: false),
      );
      batch.insertAllOnConflictUpdate(
        _database.inventoryStockEntries,
        variants
            .map((InventoryProductVariant item) {
              return db.InventoryStockEntriesCompanion.insert(
                id: _stockEntryId(warehouseId, item.id),
                variantId: item.id,
                warehouseId: warehouseId,
                quantityOnHand: Value(item.quantityOnHand),
                localUpdatedAt: Value(now),
                isSynced: const Value(true),
                syncAction: const Value(null),
                lastSyncedAt: Value(now),
              );
            })
            .toList(growable: false),
      );
    });
  }

  Future<void> cacheVariantLookups({
    String? warehouseId,
    required List<InventoryProductVariantLookup> lookups,
  }) async {
    if (lookups.isEmpty) {
      return;
    }
    final DateTime now = DateTime.now();
    await _database.batch((Batch batch) {
      batch.insertAllOnConflictUpdate(
        _database.products,
        lookups
            .map((InventoryProductVariantLookup item) {
              return db.ProductsCompanion.insert(
                id: item.productId,
                productCode: item.productCode,
                productName: item.productName,
                warehouseId: Value(warehouseId),
                localUpdatedAt: Value(now),
                isSynced: const Value(true),
                syncAction: const Value(null),
                lastSyncedAt: Value(now),
              );
            })
            .toList(growable: false),
      );
      batch.insertAllOnConflictUpdate(
        _database.productVariants,
        lookups
            .map((InventoryProductVariantLookup item) {
              return db.ProductVariantsCompanion.insert(
                id: item.id,
                productId: item.productId,
                sku: item.sku,
                color: item.color,
                size: item.size,
                unit: Value(item.unit),
                localUpdatedAt: Value(now),
                isSynced: const Value(true),
                syncAction: const Value(null),
                lastSyncedAt: Value(now),
              );
            })
            .toList(growable: false),
      );
      if (warehouseId != null && warehouseId.trim().isNotEmpty) {
        batch.insertAllOnConflictUpdate(
          _database.inventoryStockEntries,
          lookups
              .map((InventoryProductVariantLookup item) {
                return db.InventoryStockEntriesCompanion.insert(
                  id: _stockEntryId(warehouseId, item.id),
                  variantId: item.id,
                  warehouseId: warehouseId,
                  quantityOnHand: Value(item.quantityOnHand),
                  localUpdatedAt: Value(now),
                  isSynced: const Value(true),
                  syncAction: const Value(null),
                  lastSyncedAt: Value(now),
                );
              })
              .toList(growable: false),
        );
      }
    });
  }

  Future<Map<String, int>> _quantityByVariantId({
    required String warehouseId,
    required Set<String> variantIds,
  }) async {
    if (variantIds.isEmpty) {
      return const <String, int>{};
    }
    final List<db.InventoryStockEntry> rows =
        await (_database.select(_database.inventoryStockEntries)..where(
              (db.$InventoryStockEntriesTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.variantId.isIn(variantIds),
            ))
            .get();
    return <String, int>{
      for (final db.InventoryStockEntry row in rows)
        row.variantId: row.quantityOnHand,
    };
  }

  Future<List<InventoryProductVariantLookup>> _lookupsForVariantIds({
    required Set<String> variantIds,
    String? warehouseId,
  }) async {
    final List<db.ProductVariant> variants =
        await (_database.select(_database.productVariants)..where(
              (db.$ProductVariantsTable table) => table.id.isIn(variantIds),
            ))
            .get();
    if (variants.isEmpty) {
      return const <InventoryProductVariantLookup>[];
    }

    final Set<String> productIds = variants
        .map((db.ProductVariant item) => item.productId)
        .toSet();
    final List<db.Product> products = await (_database.select(
      _database.products,
    )..where((db.$ProductsTable table) => table.id.isIn(productIds))).get();
    final Map<String, db.Product> productsById = <String, db.Product>{
      for (final db.Product item in products) item.id: item,
    };
    final Map<String, int> quantityByVariantId = warehouseId == null
        ? const <String, int>{}
        : await _quantityByVariantId(
            warehouseId: warehouseId,
            variantIds: variantIds,
          );

    final List<InventoryProductVariantLookup> lookups = variants
        .map((db.ProductVariant variant) {
          final db.Product? product = productsById[variant.productId];
          return InventoryProductVariantLookup(
            id: variant.id,
            productId: variant.productId,
            productCode: product?.productCode ?? '',
            productName: product?.productName ?? 'Unnamed Product',
            fabricTypeId: null,
            fabricName: null,
            sku: variant.sku,
            color: variant.color,
            size: variant.size,
            unit: variant.unit,
            quantityOnHand: quantityByVariantId[variant.id] ?? 0,
          );
        })
        .toList(growable: false);

    lookups.sort((
      InventoryProductVariantLookup left,
      InventoryProductVariantLookup right,
    ) {
      final int productCompare = left.productName.toLowerCase().compareTo(
        right.productName.toLowerCase(),
      );
      if (productCompare != 0) {
        return productCompare;
      }
      return left.sku.toLowerCase().compareTo(right.sku.toLowerCase());
    });

    return lookups;
  }

  void _addSnapshotLocation({
    required Map<String, Map<String, _LocalInventoryLocation>> locationsByVariant,
    required String variantId,
    required String locationKey,
    required _LocalInventoryLocation location,
  }) {
    final Map<String, _LocalInventoryLocation> variantLocations =
        locationsByVariant.putIfAbsent(
          variantId,
          () => <String, _LocalInventoryLocation>{},
        );
    final _LocalInventoryLocation existing = variantLocations[locationKey] ?? location.copyWith(quantity: 0);
    variantLocations[locationKey] = existing.copyWith(
      quantity: existing.quantity + location.quantity,
    );
  }

  WarehouseZoneType _parseZoneType(String? value) {
    return switch (value) {
      'pick_zone' => WarehouseZoneType.pickZone,
      'bulk_zone' => WarehouseZoneType.bulkZone,
      _ => WarehouseZoneType.openBin,
    };
  }

  String _stockEntryId(String warehouseId, String variantId) {
    return '$warehouseId::$variantId';
  }
}

class _LocalInventoryLocation {
  const _LocalInventoryLocation({
    required this.binId,
    required this.zoneType,
    required this.zoneName,
    required this.binCode,
    required this.cellLabel,
    required this.entryCode,
    required this.quantity,
  });

  final String binId;
  final WarehouseZoneType zoneType;
  final String zoneName;
  final String binCode;
  final String cellLabel;
  final String? entryCode;
  final int quantity;

  _LocalInventoryLocation copyWith({int? quantity}) {
    return _LocalInventoryLocation(
      binId: binId,
      zoneType: zoneType,
      zoneName: zoneName,
      binCode: binCode,
      cellLabel: cellLabel,
      entryCode: entryCode,
      quantity: quantity ?? this.quantity,
    );
  }
}
