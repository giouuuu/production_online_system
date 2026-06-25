import 'package:flutter/foundation.dart';
import 'package:production_inventory_system/core/sync/production_inventory_sync_snapshot.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProductionInventorySyncRemoteDataSource {
  const ProductionInventorySyncRemoteDataSource({
    required SupabaseClient supabaseClient,
  }) : _supabaseClient = supabaseClient;

  static const int _filterChunkSize = 100;
  static const int _selectPageSize = 1000;

  final SupabaseClient _supabaseClient;

  Future<ProductionInventorySyncSnapshot> fetchWarehouseSnapshot({
    required String warehouseId,
    void Function(String tableName)? onTableSyncing,
  }) async {
    onTableSyncing?.call('product_categories');
    final List<Map<String, dynamic>> productCategories = await _selectRows(
      'product_categories',
    );
    onTableSyncing?.call('products');
    final List<Map<String, dynamic>> products = await _selectRows('products');
    onTableSyncing?.call('product_variants');
    final List<Map<String, dynamic>> productVariants = await _selectRows(
      'product_variants',
      columns: '*, fabric_types(*, fabrics(*), colors(*)), sizes(*)',
    );
    onTableSyncing?.call('product_category_panels');
    final List<Map<String, dynamic>> productCategoryPanels = await _selectRows(
      'product_category_panels',
    );
    onTableSyncing?.call('sizes');
    final List<Map<String, dynamic>> sizes = await _selectRows('sizes');
    onTableSyncing?.call('colors');
    final List<Map<String, dynamic>> colors = await _selectRows('colors');
    onTableSyncing?.call('fabrics');
    final List<Map<String, dynamic>> fabrics = await _selectRows('fabrics');
    onTableSyncing?.call('fabric_types');
    final List<Map<String, dynamic>> fabricTypes = await _selectRows(
      'fabric_types',
    );
    onTableSyncing?.call('production_stages');
    final List<Map<String, dynamic>> productionStages = await _selectRows(
      'production_stages',
    );
    onTableSyncing?.call('product_production_stages');
    final List<Map<String, dynamic>> productProductionStages =
        await _selectRows('product_production_stages');

    onTableSyncing?.call('inventory_stock');
    final List<Map<String, dynamic>> inventoryStockEntries = await _selectRows(
      'inventory_stock',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          query.eq('warehouse_id', warehouseId),
    );
    onTableSyncing?.call('production_orders');
    final List<Map<String, dynamic>> productionOrders = await _selectRows(
      'production_orders',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          query.eq('warehouse_id', warehouseId),
    );
    final List<String> productionOrderIds = productionOrders
        .map((Map<String, dynamic> row) => row['id'] as String?)
        .whereType<String>()
        .toList(growable: false);
    List<Map<String, dynamic>> productionOrderDetails =
        const <Map<String, dynamic>>[];
    if (productionOrderIds.isNotEmpty) {
      onTableSyncing?.call('production_order_details');
      productionOrderDetails = await _selectRowsByInFilterChunks(
        'production_order_details',
        column: 'production_order_id',
        values: productionOrderIds,
      );
    }
    onTableSyncing?.call('production_items');
    final List<Map<String, dynamic>> productionItems = await _selectRows(
      'production_items',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          query.eq('warehouse_id', warehouseId),
    );
    onTableSyncing?.call('production_packing_temp_bins');
    final List<Map<String, dynamic>> productionPackingTempBins =
        await _selectRows(
          'production_packing_temp_bins',
          filters: (PostgrestFilterBuilder<dynamic> query) =>
              query.eq('warehouse_id', warehouseId),
        );
    final List<String> productionItemIds = productionItems
        .map((Map<String, dynamic> row) => row['id'] as String?)
        .whereType<String>()
        .toList(growable: false);
    List<Map<String, dynamic>> productionItemRejectedPanels =
        const <Map<String, dynamic>>[];
    List<Map<String, dynamic>> productionItemPanelRepairs =
        const <Map<String, dynamic>>[];
    if (productionItemIds.isNotEmpty) {
      onTableSyncing?.call('production_item_rejected_panels');
      productionItemRejectedPanels = await _selectRowsByInFilterChunks(
        'production_item_rejected_panels',
        column: 'production_item_id',
        values: productionItemIds,
      );
      onTableSyncing?.call('production_item_panel_repairs');
      productionItemPanelRepairs = await _selectRowsByOrInFilterChunks(
        'production_item_panel_repairs',
        columns: const <String>[
          'recovered_production_item_id',
          'donor_production_item_id',
        ],
        values: productionItemIds,
      );
    }
    onTableSyncing?.call('warehouse_lines');
    final List<Map<String, dynamic>> warehouseLines = await _selectRows(
      'warehouse_lines',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          query.eq('warehouse_id', warehouseId),
    );
    onTableSyncing?.call('warehouse_line_jobs');
    final List<Map<String, dynamic>> warehouseLineJobs = await _selectRows(
      'warehouse_line_jobs',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          query.eq('warehouse_id', warehouseId),
    );
    onTableSyncing?.call('production_item_stage_events');
    final List<Map<String, dynamic>> productionItemStageEvents =
        await _selectRows(
          'production_item_stage_events',
          filters: (PostgrestFilterBuilder<dynamic> query) =>
              query.eq('warehouse_id', warehouseId),
        );

    onTableSyncing?.call('warehouse_open_bin_groups');
    final List<Map<String, dynamic>> warehouseStorageZoneGroups =
        await _selectRows(
          'warehouse_open_bin_groups',
          filters: (PostgrestFilterBuilder<dynamic> query) =>
              query.eq('warehouse_id', warehouseId),
        );
    final List<String> storageGroupIds = warehouseStorageZoneGroups
        .map((Map<String, dynamic> row) => row['id'] as String?)
        .whereType<String>()
        .toList(growable: false);
    List<Map<String, dynamic>> warehouseStorageBins =
        const <Map<String, dynamic>>[];
    if (storageGroupIds.isNotEmpty) {
      onTableSyncing?.call('warehouse_open_bins');
      warehouseStorageBins = await _selectRowsByInFilterChunks(
        'warehouse_open_bins',
        column: 'group_id',
        values: storageGroupIds,
      );
    }
    onTableSyncing?.call('warehouse_bulk_entries');
    final List<Map<String, dynamic>> warehouseBulkEntries = await _selectRows(
      'warehouse_bulk_entries',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          query.eq('warehouse_id', warehouseId),
    );
    onTableSyncing?.call('warehouse_inventory_events');
    final List<Map<String, dynamic>> warehouseInventoryEvents =
        await _selectRows(
          'warehouse_inventory_events',
          allowMissingTable: true,
          filters: (PostgrestFilterBuilder<dynamic> query) =>
              query.eq('warehouse_id', warehouseId),
        );

    return ProductionInventorySyncSnapshot(
      productCategories: productCategories,
      products: products,
      productVariants: productVariants,
      productCategoryPanels: productCategoryPanels,
      sizes: sizes,
      colors: colors,
      fabrics: fabrics,
      fabricTypes: fabricTypes,
      inventoryStockEntries: inventoryStockEntries,
      productionStages: productionStages,
      productProductionStages: productProductionStages,
      productionOrders: productionOrders,
      productionOrderDetails: productionOrderDetails,
      productionItems: productionItems,
      productionPackingTempBins: productionPackingTempBins,
      warehouseLines: warehouseLines,
      warehouseLineJobs: warehouseLineJobs,
      productionItemStageEvents: productionItemStageEvents,
      productionItemRejectedPanels: productionItemRejectedPanels,
      productionItemPanelRepairs: productionItemPanelRepairs,
      warehouseStorageZoneGroups: warehouseStorageZoneGroups,
      warehouseStorageBins: warehouseStorageBins,
      warehouseBulkEntries: warehouseBulkEntries,
      warehouseInventoryEvents: warehouseInventoryEvents,
    );
  }

  Future<ProductionInventorySyncSnapshot> fetchWarehouseChanges({
    required String warehouseId,
    required DateTime since,
    void Function(String tableName)? onTableSyncing,
  }) async {
    final String changedSince = since.toUtc().toIso8601String();

    onTableSyncing?.call('product_categories');
    final List<Map<String, dynamic>> productCategories = await _selectRows(
      'product_categories',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          _changedSinceFilter(query, changedSince),
    );
    onTableSyncing?.call('products');
    final List<Map<String, dynamic>> products = await _selectRows(
      'products',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          _changedSinceFilter(query, changedSince),
    );
    onTableSyncing?.call('product_variants');
    final List<Map<String, dynamic>> productVariants = await _selectRows(
      'product_variants',
      columns: '*, fabric_types(*, fabrics(*), colors(*)), sizes(*)',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          _changedSinceFilter(query, changedSince),
    );
    onTableSyncing?.call('product_category_panels');
    final List<Map<String, dynamic>> productCategoryPanels = await _selectRows(
      'product_category_panels',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          _changedSinceFilter(query, changedSince),
    );
    onTableSyncing?.call('sizes');
    final List<Map<String, dynamic>> sizes = await _selectRows('sizes');
    onTableSyncing?.call('colors');
    final List<Map<String, dynamic>> colors = await _selectRows('colors');
    onTableSyncing?.call('fabrics');
    final List<Map<String, dynamic>> fabrics = await _selectRows(
      'fabrics',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          _changedSinceFilter(query, changedSince),
    );
    onTableSyncing?.call('fabric_types');
    final List<Map<String, dynamic>> fabricTypes = await _selectRows(
      'fabric_types',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          _changedSinceFilter(query, changedSince),
    );
    onTableSyncing?.call('production_stages');
    final List<Map<String, dynamic>> productionStages = await _selectRows(
      'production_stages',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          _changedSinceFilter(query, changedSince),
    );
    onTableSyncing?.call('product_production_stages');
    final List<Map<String, dynamic>> productProductionStages =
        await _selectRows(
          'product_production_stages',
          filters: (PostgrestFilterBuilder<dynamic> query) =>
              _changedSinceFilter(query, changedSince),
        );

    onTableSyncing?.call('inventory_stock');
    final List<Map<String, dynamic>> inventoryStockEntries = await _selectRows(
      'inventory_stock',
      filters: (PostgrestFilterBuilder<dynamic> query) => _changedSinceFilter(
        query.eq('warehouse_id', warehouseId),
        changedSince,
      ),
    );
    final List<String> allProductionOrderIds = await _selectIds(
      'production_orders',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          query.eq('warehouse_id', warehouseId),
    );
    onTableSyncing?.call('production_orders');
    final List<Map<String, dynamic>> productionOrders = await _selectRows(
      'production_orders',
      filters: (PostgrestFilterBuilder<dynamic> query) => _changedSinceFilter(
        query.eq('warehouse_id', warehouseId),
        changedSince,
      ),
    );
    onTableSyncing?.call('production_order_details');
    final List<Map<String, dynamic>> productionOrderDetails =
        await _selectRowsByInFilterChunks(
          'production_order_details',
          column: 'production_order_id',
          values: allProductionOrderIds,
          extraFilters: (PostgrestFilterBuilder<dynamic> query) =>
              _changedSinceFilter(query, changedSince),
        );
    final List<String> allProductionItemIds = await _selectIds(
      'production_items',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          query.eq('warehouse_id', warehouseId),
    );
    onTableSyncing?.call('production_items');
    final List<Map<String, dynamic>> productionItems = await _selectRows(
      'production_items',
      filters: (PostgrestFilterBuilder<dynamic> query) => _changedSinceFilter(
        query.eq('warehouse_id', warehouseId),
        changedSince,
      ),
    );
    onTableSyncing?.call('production_packing_temp_bins');
    final List<Map<String, dynamic>> productionPackingTempBins =
        await _selectRows(
          'production_packing_temp_bins',
          filters: (PostgrestFilterBuilder<dynamic> query) =>
              _changedSinceFilter(
                query.eq('warehouse_id', warehouseId),
                changedSince,
              ),
        );
    onTableSyncing?.call('production_item_rejected_panels');
    final List<Map<String, dynamic>> productionItemRejectedPanels =
        await _selectRowsByInFilterChunks(
          'production_item_rejected_panels',
          column: 'production_item_id',
          values: allProductionItemIds,
          extraFilters: (PostgrestFilterBuilder<dynamic> query) =>
              _createdSinceFilter(query, changedSince),
        );
    onTableSyncing?.call('production_item_panel_repairs');
    final List<Map<String, dynamic>> productionItemPanelRepairs =
        await _selectRowsByOrInFilterChunks(
          'production_item_panel_repairs',
          columns: const <String>[
            'recovered_production_item_id',
            'donor_production_item_id',
          ],
          values: allProductionItemIds,
          extraFilters: (PostgrestFilterBuilder<dynamic> query) =>
              _createdSinceFilter(query, changedSince),
        );
    onTableSyncing?.call('warehouse_lines');
    final List<Map<String, dynamic>> warehouseLines = await _selectRows(
      'warehouse_lines',
      filters: (PostgrestFilterBuilder<dynamic> query) => _changedSinceFilter(
        query.eq('warehouse_id', warehouseId),
        changedSince,
      ),
    );
    onTableSyncing?.call('warehouse_line_jobs');
    final List<Map<String, dynamic>> warehouseLineJobs = await _selectRows(
      'warehouse_line_jobs',
      filters: (PostgrestFilterBuilder<dynamic> query) => _changedSinceFilter(
        query.eq('warehouse_id', warehouseId),
        changedSince,
      ),
    );
    onTableSyncing?.call('production_item_stage_events');
    final List<Map<String, dynamic>> productionItemStageEvents =
        await _selectRows(
          'production_item_stage_events',
          filters: (PostgrestFilterBuilder<dynamic> query) =>
              _createdSinceFilter(
                query.eq('warehouse_id', warehouseId),
                changedSince,
              ),
        );

    final List<String> allStorageGroupIds = await _selectIds(
      'warehouse_open_bin_groups',
      filters: (PostgrestFilterBuilder<dynamic> query) =>
          query.eq('warehouse_id', warehouseId),
    );
    onTableSyncing?.call('warehouse_open_bin_groups');
    final List<Map<String, dynamic>> warehouseStorageZoneGroups =
        await _selectRows(
          'warehouse_open_bin_groups',
          filters: (PostgrestFilterBuilder<dynamic> query) =>
              _changedSinceFilter(
                query.eq('warehouse_id', warehouseId),
                changedSince,
              ),
        );
    onTableSyncing?.call('warehouse_open_bins');
    final List<Map<String, dynamic>> warehouseStorageBins =
        await _selectRowsByInFilterChunks(
          'warehouse_open_bins',
          column: 'group_id',
          values: allStorageGroupIds,
          extraFilters: (PostgrestFilterBuilder<dynamic> query) =>
              _changedSinceFilter(query, changedSince),
        );
    onTableSyncing?.call('warehouse_bulk_entries');
    final List<Map<String, dynamic>> warehouseBulkEntries = await _selectRows(
      'warehouse_bulk_entries',
      filters: (PostgrestFilterBuilder<dynamic> query) => _changedSinceFilter(
        query.eq('warehouse_id', warehouseId),
        changedSince,
      ),
    );
    onTableSyncing?.call('warehouse_inventory_events');
    final List<Map<String, dynamic>> warehouseInventoryEvents =
        await _selectRows(
          'warehouse_inventory_events',
          allowMissingTable: true,
          filters: (PostgrestFilterBuilder<dynamic> query) =>
              _createdSinceFilter(
                query.eq('warehouse_id', warehouseId),
                changedSince,
              ),
        );

    return ProductionInventorySyncSnapshot(
      productCategories: productCategories,
      products: products,
      productVariants: productVariants,
      productCategoryPanels: productCategoryPanels,
      sizes: sizes,
      colors: colors,
      fabrics: fabrics,
      fabricTypes: fabricTypes,
      inventoryStockEntries: inventoryStockEntries,
      productionStages: productionStages,
      productProductionStages: productProductionStages,
      productionOrders: productionOrders,
      productionOrderDetails: productionOrderDetails,
      productionItems: productionItems,
      productionPackingTempBins: productionPackingTempBins,
      warehouseLines: warehouseLines,
      warehouseLineJobs: warehouseLineJobs,
      productionItemStageEvents: productionItemStageEvents,
      productionItemRejectedPanels: productionItemRejectedPanels,
      productionItemPanelRepairs: productionItemPanelRepairs,
      warehouseStorageZoneGroups: warehouseStorageZoneGroups,
      warehouseStorageBins: warehouseStorageBins,
      warehouseBulkEntries: warehouseBulkEntries,
      warehouseInventoryEvents: warehouseInventoryEvents,
    );
  }

  Future<List<Map<String, dynamic>>> _selectRows(
    String tableName, {
    String columns = '*',
    bool allowMissingTable = false,
    PostgrestFilterBuilder<dynamic> Function(
      PostgrestFilterBuilder<dynamic> query,
    )?
    filters,
  }) async {
    try {
      return _collectPagedRows(
        pageSize: _selectPageSize,
        loadPage: (int offset, int end) async {
          PostgrestFilterBuilder<dynamic> query = _supabaseClient
              .from(tableName)
              .select(columns);
          if (filters != null) {
            query = filters(query);
          }
          final List<dynamic> response = await query
              .order('id', ascending: true)
              .range(offset, end);
          return response.cast<Map<String, dynamic>>();
        },
      );
    } on PostgrestException catch (error) {
      if (allowMissingTable &&
          (error.code == '42P01' || error.code == 'PGRST205')) {
        return const <Map<String, dynamic>>[];
      }
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> _selectRowsByInFilterChunks(
    String tableName, {
    required String column,
    required Iterable<String> values,
    String columns = '*',
    bool allowMissingTable = false,
    PostgrestFilterBuilder<dynamic> Function(
      PostgrestFilterBuilder<dynamic> query,
    )?
    extraFilters,
  }) async {
    final List<String> normalizedValues = _normalizedFilterValues(values);
    if (normalizedValues.isEmpty) {
      return const <Map<String, dynamic>>[];
    }
    if (normalizedValues.length <= _filterChunkSize) {
      return _selectRows(
        tableName,
        columns: columns,
        allowMissingTable: allowMissingTable,
        filters: (PostgrestFilterBuilder<dynamic> query) {
          final PostgrestFilterBuilder<dynamic> scopedQuery = query.inFilter(
            column,
            normalizedValues,
          );
          return extraFilters == null ? scopedQuery : extraFilters(scopedQuery);
        },
      );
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
          allowMissingTable: allowMissingTable,
          filters: (PostgrestFilterBuilder<dynamic> query) {
            final PostgrestFilterBuilder<dynamic> scopedQuery = query.inFilter(
              column,
              normalizedValues.sublist(start, end),
            );
            return extraFilters == null
                ? scopedQuery
                : extraFilters(scopedQuery);
          },
        ),
      );
    }
    return _dedupeRowsById(rows);
  }

  Future<List<Map<String, dynamic>>> _selectRowsByOrInFilterChunks(
    String tableName, {
    required List<String> columns,
    required Iterable<String> values,
    String columnsSelection = '*',
    bool allowMissingTable = false,
    PostgrestFilterBuilder<dynamic> Function(
      PostgrestFilterBuilder<dynamic> query,
    )?
    extraFilters,
  }) async {
    final List<String> normalizedValues = _normalizedFilterValues(values);
    if (normalizedValues.isEmpty || columns.isEmpty) {
      return const <Map<String, dynamic>>[];
    }
    if (normalizedValues.length <= _filterChunkSize) {
      return _selectRows(
        tableName,
        columns: columnsSelection,
        allowMissingTable: allowMissingTable,
        filters: (PostgrestFilterBuilder<dynamic> query) {
          final PostgrestFilterBuilder<dynamic> scopedQuery = query.or(
            _orInFilter(columns, normalizedValues),
          );
          return extraFilters == null ? scopedQuery : extraFilters(scopedQuery);
        },
      );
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
          columns: columnsSelection,
          allowMissingTable: allowMissingTable,
          filters: (PostgrestFilterBuilder<dynamic> query) {
            final PostgrestFilterBuilder<dynamic> scopedQuery = query.or(
              _orInFilter(columns, normalizedValues.sublist(start, end)),
            );
            return extraFilters == null
                ? scopedQuery
                : extraFilters(scopedQuery);
          },
        ),
      );
    }
    return _dedupeRowsById(rows);
  }

  List<String> _normalizedFilterValues(Iterable<String> values) {
    return values
        .map((String value) => value.trim())
        .where((String value) => value.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  String _orInFilter(List<String> columns, List<String> values) {
    final String joinedValues = values.join(',');
    return columns
        .map((String column) => '$column.in.($joinedValues)')
        .join(',');
  }

  Future<List<String>> _selectIds(
    String tableName, {
    PostgrestFilterBuilder<dynamic> Function(
      PostgrestFilterBuilder<dynamic> query,
    )?
    filters,
  }) async {
    final List<Map<String, dynamic>> rows = await _selectRows(
      tableName,
      columns: 'id',
      filters: filters,
    );
    return rows
        .map((Map<String, dynamic> row) => row['id'] as String?)
        .whereType<String>()
        .toList(growable: false);
  }

  PostgrestFilterBuilder<dynamic> _changedSinceFilter(
    PostgrestFilterBuilder<dynamic> query,
    String changedSince,
  ) {
    return query.or('created_at.gt.$changedSince,updated_at.gt.$changedSince');
  }

  PostgrestFilterBuilder<dynamic> _createdSinceFilter(
    PostgrestFilterBuilder<dynamic> query,
    String changedSince,
  ) {
    return query.gt('created_at', changedSince);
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
}

@visibleForTesting
Future<List<Map<String, dynamic>>> collectPagedSyncRows({
  required int pageSize,
  required Future<List<Map<String, dynamic>>> Function(int offset, int end)
  loadPage,
}) {
  return _collectPagedRows(pageSize: pageSize, loadPage: loadPage);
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
