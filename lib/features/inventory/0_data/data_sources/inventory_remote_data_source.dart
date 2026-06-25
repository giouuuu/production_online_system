import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant_lookup.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_sku_location_snapshot.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_storage_zone.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class InventoryRemoteDataSource {
  const InventoryRemoteDataSource({required SupabaseClient supabaseClient})
    : _supabaseClient = supabaseClient;

  static const int _filterChunkSize = 100;
  static const int _selectPageSize = 1000;

  final SupabaseClient _supabaseClient;

  Future<List<InventoryProduct>> fetchProducts({
    required String warehouseId,
  }) async {
    final List<Map<String, dynamic>> warehouseStockRows = await _selectRows(
      'inventory_stock',
      columns: 'variant_id',
      apply: (dynamic query) => query.eq('warehouse_id', warehouseId),
    );
    final Set<String> variantIds = warehouseStockRows
        .map((Map<String, dynamic> row) => row['variant_id'] as String?)
        .whereType<String>()
        .toSet();
    if (variantIds.isEmpty) {
      return const <InventoryProduct>[];
    }

    final List<Map<String, dynamic>> variantRows =
        await _selectRowsByInFilterChunks(
          'product_variants',
          column: 'id',
          values: variantIds,
          columns: 'id, product_id',
        );

    final Set<String> productIds = variantRows
        .map((Map<String, dynamic> row) => row['product_id'] as String?)
        .whereType<String>()
        .toSet();
    if (productIds.isEmpty) {
      return const <InventoryProduct>[];
    }

    final List<Map<String, dynamic>> products =
        await _selectRowsByInFilterChunks(
          'products',
          column: 'id',
          values: productIds,
          columns:
              'id, product_code, product_name, category, brand, description',
          apply: (dynamic query) => query.order('product_name'),
        );

    final Map<String, int> variantCountByProductId = <String, int>{};
    for (final Map<String, dynamic> row
        in variantRows.cast<Map<String, dynamic>>()) {
      final String productId = row['product_id'] as String;
      variantCountByProductId.update(
        productId,
        (int count) => count + 1,
        ifAbsent: () => 1,
      );
    }

    return products
        .map(
          (Map<String, dynamic> row) =>
              InventoryProduct.fromMap(<String, dynamic>{
                ...row,
                'warehouse_id': warehouseId,
                'variant_count': variantCountByProductId[row['id']] ?? 0,
              }),
        )
        .toList();
  }

  Future<List<InventoryProductVariant>> fetchProductVariants({
    required String warehouseId,
    required String productId,
  }) async {
    final List<Map<String, dynamic>> variants = await _selectRows(
      'product_variants',
      columns:
          'id, product_id, sku, unit, cost_price, selling_price, reorder_level, '
          'fabric_types(id, fabrics(name), colors(name)), sizes(prefix)',
      apply: (dynamic query) => query.eq('product_id', productId).order('sku'),
    );

    if (variants.isEmpty) {
      return const <InventoryProductVariant>[];
    }

    final List<String> variantIds = variants
        .map((Map<String, dynamic> row) => row['id'] as String)
        .toList();

    final List<Map<String, dynamic>> stockRows =
        await _selectRowsByInFilterChunks(
          'inventory_stock',
          column: 'variant_id',
          values: variantIds,
          columns: 'variant_id, quantity_on_hand',
          apply: (dynamic query) => query.eq('warehouse_id', warehouseId),
        );

    final Map<String, int> quantityByVariantId = <String, int>{
      for (final Map<String, dynamic> row in stockRows)
        row['variant_id'] as String: row['quantity_on_hand'] as int? ?? 0,
    };

    return variants
        .map(
          (Map<String, dynamic> row) =>
              InventoryProductVariant.fromMap(<String, dynamic>{
                ..._variantWithDimensionLabels(row),
                'quantity_on_hand': quantityByVariantId[row['id']] ?? 0,
              }),
        )
        .toList();
  }

  Future<List<InventoryProductVariantLookup>> fetchAllProductVariants({
    required String warehouseId,
  }) async {
    final List<Map<String, dynamic>> warehouseStockRows = await _selectRows(
      'inventory_stock',
      columns: 'variant_id',
      apply: (dynamic query) => query.eq('warehouse_id', warehouseId),
    );

    final Set<String> variantIdSet = warehouseStockRows
        .map((Map<String, dynamic> row) => row['variant_id'] as String?)
        .whereType<String>()
        .toSet();

    if (variantIdSet.isEmpty) {
      return const <InventoryProductVariantLookup>[];
    }

    final List<Map<String, dynamic>> variants =
        await _selectRowsByInFilterChunks(
          'product_variants',
          column: 'id',
          values: variantIdSet,
          columns:
              'id, product_id, sku, unit, '
              'fabric_types(id, fabrics(name), colors(name)), sizes(prefix), '
              'products!inner(id, product_code, product_name)',
          apply: (dynamic query) => query.order('sku'),
        );

    final List<String> variantIds = variants
        .map((Map<String, dynamic> row) => row['id'] as String)
        .toList();

    final List<Map<String, dynamic>> stockRows =
        await _selectRowsByInFilterChunks(
          'inventory_stock',
          column: 'variant_id',
          values: variantIds,
          columns: 'variant_id, quantity_on_hand',
          apply: (dynamic query) => query.eq('warehouse_id', warehouseId),
        );

    final Map<String, int> quantityByVariantId = <String, int>{
      for (final Map<String, dynamic> row in stockRows)
        row['variant_id'] as String: row['quantity_on_hand'] as int? ?? 0,
    };

    final List<InventoryProductVariantLookup> lookups = variants
        .map(
          (Map<String, dynamic> row) =>
              InventoryProductVariantLookup.fromMap(<String, dynamic>{
                ..._variantWithDimensionLabels(row),
                'quantity_on_hand': quantityByVariantId[row['id']] ?? 0,
              }),
        )
        .toList();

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

  Future<List<InventoryProductVariantLookup>>
  fetchGlobalProductVariants() async {
    final List<Map<String, dynamic>> variantRows = await _selectRows(
      'product_variants',
      columns:
          'id, product_id, sku, unit, '
          'fabric_types(id, fabrics(name), colors(name)), sizes(prefix), '
          'products!inner(id, product_code, product_name)',
      apply: (dynamic query) => query.order('sku'),
    );

    final List<InventoryProductVariantLookup> lookups = variantRows
        .map(
          (Map<String, dynamic> row) =>
              InventoryProductVariantLookup.fromMap(<String, dynamic>{
                ..._variantWithDimensionLabels(row),
                'quantity_on_hand': 0,
              }),
        )
        .toList();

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

  Future<InventorySkuLocationSnapshot> fetchSkuLocationSnapshot({
    required String warehouseId,
  }) async {
    final List<Map<String, dynamic>> groupRows = await _selectRows(
      'warehouse_open_bin_groups',
      columns: 'id, warehouse_id, name, zone_type',
      apply: (dynamic query) => query
          .eq('warehouse_id', warehouseId)
          .inFilter('zone_type', <String>['open_bin', 'pick_zone', 'bulk_zone'])
          .order('name'),
    );

    if (groupRows.isEmpty) {
      return const InventorySkuLocationSnapshot(
        variants: <InventorySkuLocationVariantSummary>[],
        totalFinishedUnits: 0,
        openUnits: 0,
        bulkUnits: 0,
        pickUnits: 0,
      );
    }

    final List<String> groupIds = groupRows
        .map((Map<String, dynamic> row) => row['id'] as String)
        .toList(growable: false);
    final List<Map<String, dynamic>>
    binRows = await _selectRowsByInFilterChunks(
      'warehouse_open_bins',
      column: 'group_id',
      values: groupIds,
      columns:
          'id, warehouse_id, group_id, cell_label, bin_code, packed_item_count, current_product_variant_id',
    );

    if (binRows.isEmpty) {
      return const InventorySkuLocationSnapshot(
        variants: <InventorySkuLocationVariantSummary>[],
        totalFinishedUnits: 0,
        openUnits: 0,
        bulkUnits: 0,
        pickUnits: 0,
      );
    }

    final List<String> binIds = binRows
        .cast<Map<String, dynamic>>()
        .map((Map<String, dynamic> row) => row['id'] as String)
        .toList(growable: false);
    final List<Map<String, dynamic>> bulkEntryRows = binIds.isEmpty
        ? const <Map<String, dynamic>>[]
        : await _selectRowsByInFilterChunks(
            'warehouse_bulk_entries',
            column: 'bulk_bin_id',
            values: binIds,
            columns:
                'id, bulk_bin_id, product_variant_id, entry_code, quantity, status',
            apply: (dynamic query) => query.eq('warehouse_id', warehouseId),
          );

    final Map<String, Map<String, dynamic>> groupsById =
        <String, Map<String, dynamic>>{
          for (final Map<String, dynamic> row in groupRows)
            row['id'] as String: row,
        };
    final Map<String, List<Map<String, dynamic>>> bulkEntriesByBinId =
        <String, List<Map<String, dynamic>>>{};
    for (final Map<String, dynamic> row in bulkEntryRows) {
      if ((row['status'] as String? ?? 'active') != 'active') {
        continue;
      }
      final String binId = row['bulk_bin_id'] as String? ?? '';
      if (binId.isEmpty) {
        continue;
      }
      bulkEntriesByBinId
          .putIfAbsent(binId, () => <Map<String, dynamic>>[])
          .add(row);
    }

    final Set<String> variantIds = <String>{
      for (final Map<String, dynamic> row in binRows)
        if ((row['current_product_variant_id'] as String? ?? '')
                .trim()
                .isNotEmpty &&
            (row['packed_item_count'] as int? ?? 0) > 0)
          (row['current_product_variant_id'] as String).trim(),
      for (final Map<String, dynamic> row in bulkEntryRows)
        if ((row['product_variant_id'] as String? ?? '').trim().isNotEmpty &&
            (row['quantity'] as int? ?? 0) > 0 &&
            (row['status'] as String? ?? 'active') == 'active')
          (row['product_variant_id'] as String).trim(),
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

    final List<Map<String, dynamic>>
    variantRows = await _selectRowsByInFilterChunks(
      'product_variants',
      column: 'id',
      values: variantIds,
      columns:
          'id, product_id, sku, unit, fabric_types(id, fabrics(name), colors(name)), sizes(prefix), products(id, product_name, product_code)',
    );
    final List<Map<String, dynamic>> stockRows =
        await _selectRowsByInFilterChunks(
          'inventory_stock',
          column: 'variant_id',
          values: variantIds,
          columns: 'variant_id, quantity_on_hand',
          apply: (dynamic query) => query.eq('warehouse_id', warehouseId),
        );
    final Map<String, int> quantityByVariantId = <String, int>{
      for (final Map<String, dynamic> row in stockRows)
        row['variant_id'] as String: row['quantity_on_hand'] as int? ?? 0,
    };
    final Map<String, InventoryProductVariantLookup> variantsById =
        <String, InventoryProductVariantLookup>{
          for (final Map<String, dynamic> row in variantRows)
            (row['id'] as String):
                InventoryProductVariantLookup.fromMap(<String, dynamic>{
                  ..._variantWithDimensionLabels(row),
                  'quantity_on_hand':
                      quantityByVariantId[row['id'] as String] ?? 0,
                }),
        };

    final Map<String, Map<String, _InventoryAggregatedLocation>>
    locationsByVariant = <String, Map<String, _InventoryAggregatedLocation>>{};
    int totalFinishedUnits = 0;
    int openUnits = 0;
    int bulkUnits = 0;
    int pickUnits = 0;

    for (final Map<String, dynamic> row in binRows) {
      final String binId = row['id'] as String? ?? '';
      final String groupId = row['group_id'] as String? ?? '';
      final Map<String, dynamic>? storageGroup = groupsById[groupId];
      if (binId.isEmpty || storageGroup == null) {
        continue;
      }

      final WarehouseZoneType zoneType = _parseZoneType(
        storageGroup['zone_type'] as String?,
      );
      final String zoneName = storageGroup['name'] as String? ?? 'Zone';
      final String binCode = row['bin_code'] as String? ?? '';
      final String cellLabel = row['cell_label'] as String? ?? '';

      if (zoneType == WarehouseZoneType.bulkZone) {
        final List<Map<String, dynamic>> entries =
            bulkEntriesByBinId[binId] ?? const <Map<String, dynamic>>[];
        for (final Map<String, dynamic> entry in entries) {
          final String variantId = entry['product_variant_id'] as String? ?? '';
          final int quantity = entry['quantity'] as int? ?? 0;
          final InventoryProductVariantLookup? variant =
              variantsById[variantId];
          if (variant == null || quantity <= 0) {
            continue;
          }
          final String entryCode = entry['entry_code'] as String? ?? '';
          final String locationKey =
              '$binId::${entryCode.isEmpty ? entry['id'] : entryCode}';
          _addRemoteLocation(
            locationsByVariant: locationsByVariant,
            variantId: variant.id,
            locationKey: locationKey,
            location: _InventoryAggregatedLocation(
              binId: binId,
              zoneType: zoneType,
              zoneName: zoneName,
              binCode: binCode,
              cellLabel: cellLabel,
              entryCode: entryCode.isEmpty ? null : entryCode,
              quantity: quantity,
            ),
          );
          totalFinishedUnits += quantity;
          bulkUnits += quantity;
        }
        continue;
      }

      final String variantId =
          row['current_product_variant_id'] as String? ?? '';
      final int quantity = row['packed_item_count'] as int? ?? 0;
      final InventoryProductVariantLookup? variant = variantsById[variantId];
      if (variant == null || quantity <= 0) {
        continue;
      }
      _addRemoteLocation(
        locationsByVariant: locationsByVariant,
        variantId: variant.id,
        locationKey: binId,
        location: _InventoryAggregatedLocation(
          binId: binId,
          zoneType: zoneType,
          zoneName: zoneName,
          binCode: binCode,
          cellLabel: cellLabel,
          entryCode: null,
          quantity: quantity,
        ),
      );

      totalFinishedUnits += quantity;

      switch (zoneType) {
        case WarehouseZoneType.openBin:
          openUnits += quantity;
        case WarehouseZoneType.bulkZone:
          bulkUnits += quantity;
        case WarehouseZoneType.pickZone:
          pickUnits += quantity;
      }
    }

    final List<InventorySkuLocationVariantSummary> summaries =
        <InventorySkuLocationVariantSummary>[];

    for (final MapEntry<String, Map<String, _InventoryAggregatedLocation>>
        variantEntry
        in locationsByVariant.entries) {
      final InventoryProductVariantLookup? variant =
          variantsById[variantEntry.key];
      if (variant == null) {
        continue;
      }

      final List<InventorySkuLocationEntry> locations =
          <InventorySkuLocationEntry>[];
      int variantOpenUnits = 0;
      int variantBulkUnits = 0;
      int variantPickUnits = 0;

      for (final _InventoryAggregatedLocation location
          in variantEntry.value.values) {
        locations.add(
          InventorySkuLocationEntry(
            binId: location.binId,
            zoneType: location.zoneType,
            zoneName: location.zoneName,
            binCode: location.binCode,
            cellLabel: location.cellLabel,
            entryCode: location.entryCode,
            quantity: location.quantity,
          ),
        );

        switch (location.zoneType) {
          case WarehouseZoneType.openBin:
            variantOpenUnits += location.quantity;
          case WarehouseZoneType.bulkZone:
            variantBulkUnits += location.quantity;
          case WarehouseZoneType.pickZone:
            variantPickUnits += location.quantity;
        }
      }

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

  void _addRemoteLocation({
    required Map<String, Map<String, _InventoryAggregatedLocation>>
    locationsByVariant,
    required String variantId,
    required String locationKey,
    required _InventoryAggregatedLocation location,
  }) {
    final Map<String, _InventoryAggregatedLocation> variantLocations =
        locationsByVariant.putIfAbsent(
          variantId,
          () => <String, _InventoryAggregatedLocation>{},
        );
    final _InventoryAggregatedLocation currentLocation =
        variantLocations[locationKey] ?? location.copyWith(quantity: 0);
    variantLocations[locationKey] = currentLocation.copyWith(
      quantity: currentLocation.quantity + location.quantity,
    );
  }

  Map<String, dynamic>? _normalizeRelatedMap(dynamic value) {
    if (value is List<dynamic>) {
      if (value.isEmpty) {
        return null;
      }
      final dynamic first = value.first;
      return first is Map<String, dynamic> ? first : null;
    }

    return value is Map<String, dynamic> ? value : null;
  }

  Map<String, dynamic> _variantWithDimensionLabels(
    Map<String, dynamic> variant,
  ) {
    final Map<String, dynamic>? fabricType = _normalizeRelatedMap(
      variant['fabric_types'],
    );
    final Map<String, dynamic>? fabric = _normalizeRelatedMap(
      fabricType?['fabrics'],
    );
    final Map<String, dynamic>? color = _normalizeRelatedMap(
      fabricType?['colors'],
    );
    final Map<String, dynamic>? size = _normalizeRelatedMap(variant['sizes']);

    return <String, dynamic>{
      ...variant,
      'fabric_type_id': fabricType?['id'] as String?,
      'fabric_name': fabric?['name'] as String?,
      'color': color?['name'] as String? ?? '',
      'size': size?['prefix'] as String? ?? '',
    };
  }

  Future<InventoryProduct> createProduct({
    required String warehouseId,
    required String productCode,
    required String productName,
    required String? category,
    required String? brand,
    required String? description,
  }) async {
    final String normalizedProductCode = productCode.trim().toUpperCase();
    final String normalizedProductName = productName.trim();

    final Map<String, dynamic> productRow = await _supabaseClient
        .from('products')
        .insert(<String, dynamic>{
          'product_code': normalizedProductCode,
          'product_name': normalizedProductName,
          'category': _nullableValue(category),
          'brand': _nullableValue(brand),
          'description': _nullableValue(description),
        })
        .select('id, product_code, product_name, category, brand, description')
        .single();

    return InventoryProduct.fromMap(<String, dynamic>{
      ...productRow,
      'warehouse_id': warehouseId,
    });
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
  }) async {
    final String normalizedProductCode = productCode.trim().toUpperCase();
    final List<String> normalizedColors = _normalizeOptions(colors);
    final List<String> normalizedSizes = _normalizeOptions(sizes);
    final String normalizedUnit = unit.trim().isEmpty ? 'pcs' : unit.trim();
    final List<String> colorsToCreate = normalizedColors.isEmpty
        ? <String>['Standard']
        : normalizedColors;

    if (normalizedSizes.isEmpty) {
      throw StateError('At least one size is required.');
    }

    final List<Map<String, dynamic>> variantPayloads = <Map<String, dynamic>>[];

    for (final String color in colorsToCreate) {
      for (final String size in normalizedSizes) {
        variantPayloads.add(<String, dynamic>{
          'product_id': productId,
          'sku': _buildSku(
            productCode: normalizedProductCode,
            color: color,
            size: size,
          ),
          'color': color,
          'size': size,
          'unit': normalizedUnit,
          'cost_price': costPrice,
          'selling_price': sellingPrice,
          'reorder_level': reorderLevel,
        });
      }
    }

    final List<dynamic> insertedVariants = await _supabaseClient
        .from('product_variants')
        .insert(variantPayloads)
        .select(
          'id, product_id, sku, color, size, unit, cost_price, selling_price, reorder_level',
        );

    final List<InventoryProductVariant> variants = insertedVariants
        .cast<Map<String, dynamic>>()
        .map(InventoryProductVariant.fromMap)
        .toList();

    final List<Map<String, dynamic>> stockPayloads = variants
        .map(
          (InventoryProductVariant variant) => <String, dynamic>{
            'variant_id': variant.id,
            'warehouse_id': warehouseId,
            'quantity_on_hand': initialQuantity,
          },
        )
        .toList();

    if (stockPayloads.isNotEmpty) {
      await _supabaseClient.from('inventory_stock').insert(stockPayloads);
    }

    return variants;
  }

  List<String> _normalizeOptions(List<String> values) {
    return values
        .map((String value) => value.trim())
        .where((String value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  String? _nullableValue(String? value) {
    final String trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  String _buildSku({
    required String productCode,
    required String color,
    required String size,
  }) {
    return <String>[productCode, _slugPart(color), _slugPart(size)].join('-');
  }

  String _slugPart(String raw) {
    final String uppercase = raw.trim().toUpperCase();
    final String sanitized = uppercase.replaceAll(RegExp(r'[^A-Z0-9]+'), '');
    return sanitized.isEmpty ? 'NA' : sanitized;
  }

  Future<List<Map<String, dynamic>>> _selectRows(
    String tableName, {
    String columns = '*',
    dynamic Function(dynamic query)? apply,
  }) {
    return _collectPagedRows(
      pageSize: _selectPageSize,
      loadPage: (int offset, int end) async {
        dynamic query = _supabaseClient.from(tableName).select(columns);
        if (apply != null) {
          query = apply(query);
        }
        final List<dynamic> response = await query
            .order('id', ascending: true)
            .range(offset, end);
        return response.cast<Map<String, dynamic>>();
      },
    );
  }

  Future<List<Map<String, dynamic>>> _selectRowsByInFilterChunks(
    String tableName, {
    required String column,
    required Iterable<String> values,
    String columns = '*',
    dynamic Function(dynamic query)? apply,
  }) async {
    final List<String> normalizedValues = values
        .map((String value) => value.trim())
        .where((String value) => value.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (normalizedValues.isEmpty) {
      return const <Map<String, dynamic>>[];
    }

    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
    for (
      int start = 0;
      start < normalizedValues.length;
      start += _filterChunkSize
    ) {
      final int end = (start + _filterChunkSize > normalizedValues.length)
          ? normalizedValues.length
          : start + _filterChunkSize;
      rows.addAll(
        await _selectRows(
          tableName,
          columns: columns,
          apply: (dynamic query) {
            dynamic scopedQuery = query.inFilter(
              column,
              normalizedValues.sublist(start, end),
            );
            if (apply != null) {
              scopedQuery = apply(scopedQuery);
            }
            return scopedQuery;
          },
        ),
      );
    }
    return _dedupeRowsById(rows);
  }

  List<Map<String, dynamic>> _dedupeRowsById(List<Map<String, dynamic>> rows) {
    final Map<Object?, Map<String, dynamic>> rowsById =
        <Object?, Map<String, dynamic>>{};
    final List<Map<String, dynamic>> withoutId = <Map<String, dynamic>>[];
    for (final Map<String, dynamic> row in rows) {
      final Object? id = row['id'];
      if (id == null) {
        withoutId.add(row);
        continue;
      }
      rowsById[id] = row;
    }
    return <Map<String, dynamic>>[...rowsById.values, ...withoutId];
  }

  Future<List<Map<String, dynamic>>> _collectPagedRows({
    required int pageSize,
    required Future<List<Map<String, dynamic>>> Function(int offset, int end)
    loadPage,
  }) async {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
    for (int offset = 0; ; offset += pageSize) {
      final List<Map<String, dynamic>> page = await loadPage(
        offset,
        offset + pageSize - 1,
      );
      rows.addAll(page);
      if (page.length < pageSize) {
        break;
      }
    }
    return rows;
  }

  WarehouseZoneType _parseZoneType(String? value) {
    return switch (value) {
      'pick_zone' => WarehouseZoneType.pickZone,
      'bulk_zone' => WarehouseZoneType.bulkZone,
      _ => WarehouseZoneType.openBin,
    };
  }
}

class _InventoryAggregatedLocation {
  const _InventoryAggregatedLocation({
    required this.binId,
    required this.binCode,
    required this.cellLabel,
    required this.zoneType,
    required this.zoneName,
    required this.entryCode,
    required this.quantity,
  });

  final String binId;
  final String binCode;
  final String cellLabel;
  final WarehouseZoneType zoneType;
  final String zoneName;
  final String? entryCode;
  final int quantity;

  _InventoryAggregatedLocation copyWith({
    String? binId,
    String? binCode,
    String? cellLabel,
    WarehouseZoneType? zoneType,
    String? zoneName,
    String? entryCode,
    int? quantity,
  }) {
    return _InventoryAggregatedLocation(
      binId: binId ?? this.binId,
      binCode: binCode ?? this.binCode,
      cellLabel: cellLabel ?? this.cellLabel,
      zoneType: zoneType ?? this.zoneType,
      zoneName: zoneName ?? this.zoneName,
      entryCode: entryCode ?? this.entryCode,
      quantity: quantity ?? this.quantity,
    );
  }
}
