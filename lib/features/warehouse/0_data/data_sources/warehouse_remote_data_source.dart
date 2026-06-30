import 'dart:developer' as developer;

import 'package:production_system_online/features/auth/0_data/models/app_notification_summary.dart';
import 'package:production_system_online/features/warehouse/0_data/models/app_menu_summary.dart';
import 'package:production_system_online/features/warehouse/0_data/models/invitable_user_summary.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_dashboard_snapshot.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_line_job_record.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_production_stage_option.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_storage_zone.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_role_assignment_summary.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_role_menu_access.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_role_summary.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_summary.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_user_summary.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class WarehouseRemoteDataSource {
  const WarehouseRemoteDataSource({required SupabaseClient supabaseClient})
    : _supabaseClient = supabaseClient;

  static const int _filterChunkSize = 100;
  static const int _selectPageSize = 1000;

  final SupabaseClient _supabaseClient;

  Future<List<WarehouseSummary>> fetchWarehouses() async {
    final User user = _requireCurrentUser();
    final List<Map<String, dynamic>> assignmentRows = await _selectRows(
      'user_roles',
      columns: 'role_id',
      apply: (dynamic query) =>
          query.eq('user_id', user.id).eq('is_active', true),
    );

    final List<String> roleIds = assignmentRows
        .map((Map<String, dynamic> row) => row['role_id'] as String?)
        .whereType<String>()
        .toList();

    final Set<String> warehouseIds = <String>{};
    bool isSystemAdmin = false;

    if (roleIds.isNotEmpty) {
      final List<Map<String, dynamic>> roleRows =
          await _selectRowsByInFilterChunks(
            'roles',
            column: 'id',
            values: roleIds,
            columns: 'id, role_key, name, scope_type, warehouse_id, is_active',
            apply: (dynamic query) => query.eq('is_active', true),
          );

      for (final Map<String, dynamic> role in roleRows) {
        final String scopeType = (role['scope_type'] as String? ?? '').trim();
        if (scopeType == 'warehouse' && role['warehouse_id'] is String) {
          warehouseIds.add(role['warehouse_id'] as String);
        }
        if (scopeType == 'system') {
          final String roleKey = (role['role_key'] as String? ?? '')
              .trim()
              .toLowerCase();
          final String roleName = (role['name'] as String? ?? '')
              .trim()
              .toLowerCase();
          if (roleKey == 'admin' || roleName == 'admin') {
            isSystemAdmin = true;
          }
        }
      }
    }

    final List<Map<String, dynamic>> createdWarehouses = await _selectRows(
      'Warehouses',
      columns: 'id',
      apply: (dynamic query) => query.eq('created_by', user.id),
    );
    for (final Map<String, dynamic> warehouse in createdWarehouses) {
      warehouseIds.add(warehouse['id'] as String);
    }

    if (warehouseIds.isEmpty && !isSystemAdmin) {
      return _fetchWarehousesFromAssignedDevices(user.id);
    }

    final List<Map<String, dynamic>> response = isSystemAdmin
        ? await _selectRows(
            'Warehouses',
            columns: 'id, code, name, is_active',
            apply: (dynamic query) => query.order('name'),
          )
        : await _selectRowsByInFilterChunks(
            'Warehouses',
            column: 'id',
            values: warehouseIds,
            columns: 'id, code, name, is_active',
            apply: (dynamic query) => query.order('name'),
          );

    return response
        .map(
          (Map<String, dynamic> row) => WarehouseSummary.fromMap(
            <String, dynamic>{...row, 'membership_status': 'active'},
          ),
        )
        .toList();
  }

  Future<List<WarehouseSummary>> _fetchWarehousesFromAssignedDevices(
    String userId,
  ) async {
    final List<Map<String, dynamic>> assignedDeviceRows = await _selectRows(
      'warehouse_devices',
      columns: 'warehouse_id',
      apply: (dynamic query) =>
          query.eq('registered_by_user_id', userId).eq('status', 'active'),
    );

    final Set<String> warehouseIds = assignedDeviceRows
        .map((Map<String, dynamic> row) => row['warehouse_id'] as String?)
        .whereType<String>()
        .toSet();

    final List<Map<String, dynamic>> createdWarehouses = await _selectRows(
      'Warehouses',
      columns: 'id',
      apply: (dynamic query) => query.eq('created_by', userId),
    );

    for (final Map<String, dynamic> warehouse in createdWarehouses) {
      warehouseIds.add(warehouse['id'] as String);
    }

    if (warehouseIds.isEmpty) {
      return const <WarehouseSummary>[];
    }

    final List<Map<String, dynamic>> response =
        await _selectRowsByInFilterChunks(
          'Warehouses',
          column: 'id',
          values: warehouseIds,
          columns: 'id, code, name, is_active',
          apply: (dynamic query) => query.order('name'),
        );

    return response
        .map(
          (Map<String, dynamic> row) => WarehouseSummary.fromMap(
            <String, dynamic>{...row, 'membership_status': 'active'},
          ),
        )
        .toList();
  }

  Future<String?> findAssignedWarehouseIdForDevice({
    required String localIdentifier,
  }) async {
    final String normalizedIdentifier = localIdentifier.trim();
    if (normalizedIdentifier.isEmpty) {
      return null;
    }

    final Map<String, dynamic>? deviceRow = await _supabaseClient
        .from('warehouse_devices')
        .select('warehouse_id')
        .eq('local_identifier', normalizedIdentifier)
        .eq('status', 'active')
        .maybeSingle();

    return deviceRow?['warehouse_id'] as String?;
  }

  Future<WarehouseSummary> createWarehouse({
    required String code,
    required String name,
  }) async {
    final dynamic response = await _supabaseClient.rpc(
      'create_warehouse_with_admin',
      params: <String, dynamic>{'p_code': code.trim(), 'p_name': name.trim()},
    );

    final Map<String, dynamic> warehouse = (response as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .single;

    return WarehouseSummary.fromMap(warehouse);
  }

  Future<WarehouseDashboardSnapshot> fetchWarehouseDashboardSnapshot({
    required String warehouseId,
  }) async {
    final List<dynamic> lookup = await Future.wait<dynamic>(<Future<dynamic>>[
      _supabaseClient
          .from('Warehouses')
          .select(
            'id, code, name, is_active, created_at, x_coordinate, y_coordinate',
          )
          .eq('id', warehouseId)
          .maybeSingle(),
      _selectRows(
        'inventory_stock',
        columns: 'variant_id',
        apply: (dynamic query) => query.eq('warehouse_id', warehouseId),
      ),
      _selectRows(
        'warehouse_lines',
        columns: 'id',
        apply: (dynamic query) => query.eq('warehouse_id', warehouseId),
      ),
      _selectRows(
        'warehouse_open_bins',
        columns: 'id',
        apply: (dynamic query) => query.eq('warehouse_id', warehouseId),
      ),
      _selectRows(
        'production_orders',
        columns: 'id',
        apply: (dynamic query) => query.eq('warehouse_id', warehouseId),
      ),
      _fetchNotifications(),
      _fetchWarehouseDeviceRows(warehouseId: warehouseId),
    ]);

    final Map<String, dynamic>? warehouse = lookup[0] as Map<String, dynamic>?;
    if (warehouse == null) {
      throw StateError('Warehouse dashboard could not load this warehouse.');
    }

    final List<AppNotificationSummary> notifications =
        lookup[5] as List<AppNotificationSummary>;
    final List<Map<String, dynamic>> warehouseDevices =
        lookup[6] as List<Map<String, dynamic>>;

    return WarehouseDashboardSnapshot(
      id: warehouse['id'] as String,
      code: warehouse['code'] as String? ?? '',
      name: warehouse['name'] as String? ?? 'Warehouse',
      isActive: warehouse['is_active'] as bool? ?? true,
      createdAt: _parseDateTime(warehouse['created_at']),
      xCoordinate: (warehouse['x_coordinate'] as num?)?.toDouble(),
      yCoordinate: (warehouse['y_coordinate'] as num?)?.toDouble(),
      productCount: (lookup[1] as List<dynamic>).length,
      warehouseLineCount: (lookup[2] as List<dynamic>).length,
      openBinCount: (lookup[3] as List<dynamic>).length,
      productionOrderCount: (lookup[4] as List<dynamic>).length,
      notificationCount: notifications
          .where(
            (AppNotificationSummary item) => item.warehouseId == warehouseId,
          )
          .length,
      deviceCount: warehouseDevices.length,
    );
  }

  Future<List<WarehouseDashboardLineRecord>> fetchWarehouseDashboardLines({
    required String warehouseId,
  }) async {
    final List<Map<String, dynamic>> lineRows = await _selectRows(
      'warehouse_lines',
      columns:
          'id, warehouse_id, name, created_at, updated_at, created_by, '
          'production_stage_id, production_stages(id, code, name)',
      apply: (dynamic query) =>
          query.eq('warehouse_id', warehouseId).order('name'),
    );

    final List<String> lineIds = lineRows
        .map((Map<String, dynamic> row) => row['id'] as String)
        .toList();

    final List<Map<String, dynamic>> activeDetailRows = lineIds.isEmpty
        ? const <Map<String, dynamic>>[]
        : await _selectRowsByInFilterChunks(
            'production_order_details',
            column: 'warehouse_line_id',
            values: lineIds,
            columns: 'warehouse_line_id',
            apply: (dynamic query) => query.inFilter('stage_status', <String>[
              'cutting',
              'embroidering',
              'sewing',
              'qc',
              'printing',
              'packing',
            ]),
          );

    final Set<String> activeLineIds = activeDetailRows
        .map((Map<String, dynamic> row) => row['warehouse_line_id'] as String?)
        .whereType<String>()
        .toSet();

    return lineRows.map((Map<String, dynamic> row) {
      final dynamic stageData = row['production_stages'];
      final Map<String, dynamic>? stage = stageData is List<dynamic>
          ? (stageData.isEmpty ? null : stageData.first as Map<String, dynamic>)
          : stageData as Map<String, dynamic>?;
      final String id = row['id'] as String;

      return WarehouseDashboardLineRecord(
        id: id,
        warehouseId: row['warehouse_id'] as String? ?? warehouseId,
        name: row['name'] as String? ?? 'Warehouse Line',
        reference: id.substring(0, id.length.clamp(0, 8)),
        stageCode: stage?['code'] as String?,
        stageName: stage?['name'] as String?,
        createdAt: _parseDateTime(row['created_at']),
        updatedAt: _parseDateTime(row['updated_at']),
        isWorking: activeLineIds.contains(id),
      );
    }).toList();
  }

  Future<WarehouseLineJobsResult> fetchWarehouseLineJobs({
    required String warehouseId,
  }) async {
    try {
      final List<Map<String, dynamic>> rows = await _selectRows(
        'warehouse_line_jobs',
        columns:
            'id, warehouse_id, warehouse_line_id, production_order_id, '
            'production_order_detail_id, stage_code, stage_name, stage_status, '
            'quantity, started_at, completed_at, status, '
            'production_orders(po_number, customer_name, due_date), '
            'production_order_details(line_number, product_variants(sku, unit, fabric_types(colors(name)), sizes(prefix), products(product_name, product_code)))',
        apply: (dynamic query) => query
            .eq('warehouse_id', warehouseId)
            .order('started_at', ascending: false),
      );

      final List<WarehouseLineJobRecord> records = rows
          .map(_warehouseLineJobFromRow)
          .toList();

      return WarehouseLineJobsResult(records: records, isAvailable: true);
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST205' || error.code == '42P01') {
        return const WarehouseLineJobsResult(
          records: <WarehouseLineJobRecord>[],
          isAvailable: false,
        );
      }

      return const WarehouseLineJobsResult(
        records: <WarehouseLineJobRecord>[],
        isAvailable: true,
      );
    }
  }

  Future<List<WarehouseStorageZoneGroupRecord>> fetchStorageZoneGroups({
    required String warehouseId,
    List<WarehouseZoneType>? zoneTypes,
  }) async {
    final List<String> requestedZoneTypes =
        (zoneTypes == null || zoneTypes.isEmpty)
        ? <String>['open_bin', 'pick_zone', 'bulk_zone']
        : zoneTypes.map((WarehouseZoneType type) => type.dbValue).toList();

    final List<Map<String, dynamic>> groupRows = await _selectRows(
      'warehouse_open_bin_groups',
      apply: (dynamic query) => query
          .eq('warehouse_id', warehouseId)
          .inFilter('zone_type', requestedZoneTypes)
          .order('created_at'),
    );

    if (groupRows.isEmpty) {
      return const <WarehouseStorageZoneGroupRecord>[];
    }

    final List<Map<String, dynamic>> binRows = await _selectRows(
      'warehouse_open_bins',
      columns:
          'id, warehouse_id, group_id, row_index, column_index, cell_label, '
          'bin_code, is_active, max_item_count, packed_item_count, '
          'current_product_variant_id, current_production_order_detail_id, '
          'note, created_at, updated_at',
      apply: (dynamic query) => query
          .eq('warehouse_id', warehouseId)
          .order('row_index')
          .order('column_index'),
    );

    final List<Map<String, dynamic>> bulkEntryRows = await _selectRows(
      'warehouse_bulk_entries',
      columns:
          'id, warehouse_id, bulk_bin_id, product_variant_id, entry_code, quantity, status, created_at',
      apply: (dynamic query) => query
          .eq('warehouse_id', warehouseId)
          .order('created_at', ascending: false),
    );

    final Map<String, WarehouseZoneType> zoneTypeByGroupId =
        <String, WarehouseZoneType>{
          for (final Map<String, dynamic> row in groupRows)
            row['id'] as String: _parseZoneType(row['zone_type'] as String?),
        };

    final Set<String> variantIds = <String>{
      for (final Map<String, dynamic> row in bulkEntryRows)
        if (row['product_variant_id'] is String)
          row['product_variant_id'] as String,
      for (final Map<String, dynamic> row in binRows)
        if (row['current_product_variant_id'] is String)
          row['current_product_variant_id'] as String,
    };

    final Map<String, String> variantLabelsById = await _fetchVariantLabelsById(
      variantIds.toList(),
    );

    final Map<String, List<WarehouseBulkEntryRecord>> bulkEntriesByBinId =
        <String, List<WarehouseBulkEntryRecord>>{};
    for (final Map<String, dynamic> row in bulkEntryRows) {
      if ((row['status'] as String? ?? 'active') != 'active') {
        continue;
      }

      final String binId = row['bulk_bin_id'] as String;
      bulkEntriesByBinId
          .putIfAbsent(binId, () => <WarehouseBulkEntryRecord>[])
          .add(
            WarehouseBulkEntryRecord(
              id: row['id'] as String,
              entryCode: row['entry_code'] as String? ?? 'Bulk Entry',
              quantity: row['quantity'] as int? ?? 0,
              status: row['status'] as String? ?? 'active',
              productVariantId: row['product_variant_id'] as String? ?? '',
              productVariantSku: row['sku'] as String?,
              productVariantLabel:
                  variantLabelsById[row['product_variant_id'] as String? ?? ''],
              createdAt: _parseDateTime(row['created_at']),
            ),
          );
    }

    final Map<String, List<WarehouseStorageBinRecord>> binsByGroupId =
        <String, List<WarehouseStorageBinRecord>>{};
    for (final Map<String, dynamic> row in binRows) {
      final String groupId = row['group_id'] as String;
      final WarehouseZoneType zoneType =
          zoneTypeByGroupId[groupId] ?? WarehouseZoneType.openBin;
      final List<WarehouseBulkEntryRecord> bulkEntries =
          bulkEntriesByBinId[row['id'] as String] ??
          const <WarehouseBulkEntryRecord>[];
      final bool deriveFromProductionItems =
          zoneType == WarehouseZoneType.openBin ||
          zoneType == WarehouseZoneType.pickZone;
      final bool deriveFromBulkEntries = zoneType == WarehouseZoneType.bulkZone;
      final String? currentProductVariantId = deriveFromProductionItems
          ? row['current_product_variant_id'] as String?
          : deriveFromBulkEntries && bulkEntries.isNotEmpty
          ? bulkEntries.first.productVariantId
          : null;
      final String? currentProductionOrderDetailId = deriveFromProductionItems
          ? row['current_production_order_detail_id'] as String?
          : null;
      final int packedItemCount = deriveFromProductionItems
          ? row['packed_item_count'] as int? ?? 0
          : deriveFromBulkEntries
          ? bulkEntries.fold<int>(
              0,
              (int total, WarehouseBulkEntryRecord entry) =>
                  total + entry.quantity,
            )
          : 0;
      final bool isOccupied = deriveFromProductionItems
          ? packedItemCount > 0
          : deriveFromBulkEntries
          ? bulkEntries.isNotEmpty
          : false;
      final String? resolvedVariantId = deriveFromProductionItems
          ? currentProductVariantId
          : deriveFromBulkEntries
          ? currentProductVariantId
          : null;

      binsByGroupId
          .putIfAbsent(groupId, () => <WarehouseStorageBinRecord>[])
          .add(
            WarehouseStorageBinRecord(
              id: row['id'] as String,
              warehouseId: row['warehouse_id'] as String,
              groupId: groupId,
              rowIndex: row['row_index'] as int? ?? 0,
              columnIndex: row['column_index'] as int? ?? 0,
              cellLabel: row['cell_label'] as String? ?? '',
              binCode: row['bin_code'] as String? ?? '',
              isActive: row['is_active'] as bool? ?? false,
              isOccupied: isOccupied,
              packedItemCount: packedItemCount,
              maxItemCount: row['max_item_count'] as int? ?? 0,
              currentProductVariantId: resolvedVariantId,
              currentProductVariantLabel: resolvedVariantId == null
                  ? null
                  : variantLabelsById[resolvedVariantId],
              currentProductionOrderDetailId: deriveFromProductionItems
                  ? currentProductionOrderDetailId
                  : null,
              bulkEntryCount: bulkEntries.length,
              bulkEntries: bulkEntries,
              note: row['note'] as String?,
              createdAt: _parseDateTime(row['created_at']),
              updatedAt: _parseDateTime(row['updated_at']),
            ),
          );
    }

    return groupRows.map((Map<String, dynamic> row) {
      final List<WarehouseStorageBinRecord> bins =
          binsByGroupId[row['id'] as String] ??
          const <WarehouseStorageBinRecord>[];

      return WarehouseStorageZoneGroupRecord(
        id: row['id'] as String,
        warehouseId: row['warehouse_id'] as String,
        zoneType: _parseZoneType(row['zone_type'] as String?),
        name: row['name'] as String? ?? 'Storage Zone',
        labelPrefix: row['label_prefix'] as String? ?? '',
        rowsCount: row['rows_count'] as int? ?? 0,
        columnsCount: row['columns_count'] as int? ?? 0,
        createdAt: _parseDateTime(row['created_at']),
        updatedAt: _parseDateTime(row['updated_at']),
        createdBy: row['created_by'] as String?,
        totalBins: bins.length,
        occupiedBins: bins
            .where((WarehouseStorageBinRecord bin) => bin.isOccupied)
            .length,
        activeBins: bins
            .where((WarehouseStorageBinRecord bin) => bin.isActive)
            .length,
        bins: bins,
      );
    }).toList();
  }

  Future<List<WarehouseProductionStageOption>>
  fetchActiveProductionStages() async {
    final List<Map<String, dynamic>> rows = await _selectRows(
      'production_stages',
      columns: 'id, code, name',
      apply: (dynamic query) => query.eq('is_active', true).order('name'),
    );

    return rows.map((Map<String, dynamic> row) {
      return WarehouseProductionStageOption(
        id: row['id'] as String,
        code: row['code'] as String? ?? '',
        name: row['name'] as String? ?? 'Stage',
      );
    }).toList();
  }

  Future<void> createWarehouseLine({
    required String warehouseId,
    required String name,
    required String stageId,
  }) async {
    await _executeWarehouseRpc(
      functionName: 'warehouse_create_line',
      params: <String, dynamic>{
        'p_warehouse_id': warehouseId,
        'p_name': name.trim(),
        'p_stage_id': stageId,
      },
    );
  }

  Future<void> updateWarehouseLine({
    required String lineId,
    required String warehouseId,
    required String name,
    required String stageId,
  }) async {
    await _executeWarehouseRpc(
      functionName: 'warehouse_update_line',
      params: <String, dynamic>{
        'p_id': lineId,
        'p_warehouse_id': warehouseId,
        'p_name': name.trim(),
        'p_stage_id': stageId,
      },
    );
  }

  Future<void> deleteWarehouseLine({required String lineId}) async {
    await _executeWarehouseRpc(
      functionName: 'warehouse_delete_line',
      params: <String, dynamic>{'p_id': lineId},
    );
  }

  Future<void> createStorageZoneGroup({
    required String warehouseId,
    required WarehouseZoneType zoneType,
    required String name,
    required int rowsCount,
    required int columnsCount,
    required String? labelPrefix,
  }) async {
    await _executeWarehouseRpc(
      functionName: 'warehouse_create_open_bin_group',
      params: <String, dynamic>{
        'p_warehouse_id': warehouseId,
        'p_zone_type': zoneType.dbValue,
        'p_name': name.trim(),
        'p_rows_count': rowsCount,
        'p_columns_count': columnsCount,
        'p_label_prefix': _nullableValue(labelPrefix),
      },
    );
  }

  Future<void> updateStorageZoneGroup({
    required String groupId,
    required String warehouseId,
    required WarehouseZoneType zoneType,
    required String name,
    required int rowsCount,
    required int columnsCount,
    required String? labelPrefix,
  }) async {
    await _executeWarehouseRpc(
      functionName: 'warehouse_update_open_bin_group',
      params: <String, dynamic>{
        'p_id': groupId,
        'p_warehouse_id': warehouseId,
        'p_zone_type': zoneType.dbValue,
        'p_name': name.trim(),
        'p_rows_count': rowsCount,
        'p_columns_count': columnsCount,
        'p_label_prefix': _nullableValue(labelPrefix),
      },
    );
  }

  Future<void> deleteStorageZoneGroup({required String groupId}) async {
    await _executeWarehouseRpc(
      functionName: 'warehouse_delete_open_bin_group',
      params: <String, dynamic>{'p_id': groupId},
    );
  }

  Future<void> updateStorageBin({
    required String binId,
    required int maxItemCount,
    required String? note,
  }) async {
    await _executeWarehouseRpc(
      functionName: 'warehouse_update_open_bin',
      params: <String, dynamic>{
        'p_id': binId,
        'p_max_item_count': maxItemCount,
        'p_note': _nullableValue(note),
      },
    );
  }

  Future<void> assignPickZoneVariant({
    required String binId,
    required String productVariantId,
  }) async {
    await _executeWarehouseRpc(
      functionName: 'warehouse_assign_pick_zone_variant',
      params: <String, dynamic>{
        'p_bin_id': binId,
        'p_product_variant_id': productVariantId,
      },
    );
  }

  Future<void> moveOpenBinToBulkZone({
    required String sourceBinId,
    required String targetBinId,
  }) async {
    await _executeWarehouseRpc(
      functionName: 'warehouse_move_open_bin_to_bulk_zone',
      params: <String, dynamic>{
        'p_source_bin_id': sourceBinId,
        'p_target_bin_id': targetBinId,
      },
    );
  }

  Future<void> replenishPickZoneFromBulk({
    required String pickBinId,
    required String bulkEntryId,
  }) async {
    await _executeWarehouseRpc(
      functionName: 'warehouse_replenish_pick_zone_from_bulk',
      params: <String, dynamic>{
        'p_pick_bin_id': pickBinId,
        'p_bulk_entry_id': bulkEntryId,
      },
    );
  }

  Future<String> manualAddProductionItems({
    required String binId,
    required String productVariantId,
    required int quantity,
    required String? note,
  }) {
    return _executeWarehouseRpcForMessage(
      functionName: 'warehouse_manual_add_production_items',
      params: <String, dynamic>{
        'p_bin_id': binId,
        'p_product_variant_id': productVariantId,
        'p_quantity': quantity,
        'p_note': _nullableValue(note),
      },
    );
  }

  Future<String> manualAddBulkEntries({
    required String binId,
    required List<Map<String, dynamic>> entries,
  }) {
    return _executeWarehouseRpcForMessage(
      functionName: 'warehouse_manual_add_bulk_entries',
      params: <String, dynamic>{'p_bin_id': binId, 'p_entries': entries},
    );
  }

  Future<List<WarehouseRoleSummary>> fetchWarehouseRoles({
    required String warehouseId,
  }) async {
    final List<Map<String, dynamic>> response = await _selectRows(
      'roles',
      columns: 'id, role_key, name, description, is_active',
      apply: (dynamic query) => query
          .eq('scope_type', 'warehouse')
          .eq('warehouse_id', warehouseId)
          .order('name'),
    );

    return response.map(WarehouseRoleSummary.fromMap).toList();
  }

  Future<WarehouseRoleSummary> fetchWarehouseRoleById({
    required String roleId,
  }) async {
    final Map<String, dynamic> response = await _supabaseClient
        .from('roles')
        .select('id, role_key, name, description, is_active')
        .eq('id', roleId)
        .single();

    return WarehouseRoleSummary.fromMap(response);
  }

  Future<List<WarehouseRoleAssignmentSummary>> fetchWarehouseRoleAssignments({
    required String roleId,
  }) async {
    final String profileId = _requireCurrentUser().id;
    final String currentDisplayName = await _loadDisplayName(profileId);

    final List<Map<String, dynamic>> assignments = await _selectRows(
      'user_roles',
      columns: 'id, user_id, is_active',
      apply: (dynamic query) =>
          query.eq('role_id', roleId).eq('is_active', true),
    );

    return assignments
        .map(
          (Map<String, dynamic> row) => WarehouseRoleAssignmentSummary.fromMap(
            row,
            displayName: row['user_id'] == profileId
                ? currentDisplayName
                : 'Assigned user',
          ),
        )
        .toList();
  }

  Future<List<WarehouseRoleMenuAccess>> fetchWarehouseRoleMenuAccess({
    required String roleId,
  }) async {
    final List<Map<String, dynamic>> response = await _selectRows(
      'role_menus',
      columns: 'route_location:route, can_access:can_view',
      apply: (dynamic query) => query.eq('role_id', roleId),
    );

    return response.map(WarehouseRoleMenuAccess.fromMap).toList();
  }

  Future<List<AppMenuSummary>> fetchAppMenus() async {
    final List<Map<String, dynamic>> response = await _selectRows(
      'AppMenus',
      columns:
          'module_label, menu_label, route_location, description, sort_order',
      apply: (dynamic query) => query.order('sort_order'),
    );

    return response.map(AppMenuSummary.fromMap).toList();
  }

  Future<Set<String>> fetchAllowedRouteLocationsForCurrentUser({
    required String warehouseId,
  }) async {
    final String profileId = _requireCurrentUser().id;

    final List<Map<String, dynamic>> assignmentRows = await _selectRows(
      'user_roles',
      columns: 'role_id',
      apply: (dynamic query) =>
          query.eq('user_id', profileId).eq('is_active', true),
    );

    if (assignmentRows.isEmpty) {
      return <String>{};
    }

    final List<String> assignedRoleIds = assignmentRows
        .map((Map<String, dynamic> row) => row['role_id'] as String)
        .toSet()
        .toList();

    final List<Map<String, dynamic>> roleRows =
        await _selectRowsByInFilterChunks(
          'roles',
          column: 'id',
          values: assignedRoleIds,
          columns: 'id, scope_type, warehouse_id, role_key, name',
          apply: (dynamic query) => query.eq('is_active', true),
        );

    final List<String> accessibleRoleIds = roleRows
        .where((Map<String, dynamic> role) {
          final String scopeType = (role['scope_type'] as String? ?? '').trim();
          if (scopeType == 'warehouse') {
            return role['warehouse_id'] == warehouseId;
          }
          if (scopeType != 'system') {
            return false;
          }

          final String roleKey = (role['role_key'] as String? ?? '')
              .trim()
              .toLowerCase();
          final String roleName = (role['name'] as String? ?? '')
              .trim()
              .toLowerCase();
          return roleKey == 'admin' || roleName == 'admin';
        })
        .map((Map<String, dynamic> role) => role['id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();

    if (accessibleRoleIds.isEmpty) {
      return <String>{};
    }

    final List<Map<String, dynamic>> accessRows =
        await _selectRowsByInFilterChunks(
          'role_menus',
          column: 'role_id',
          values: accessibleRoleIds,
          columns: 'route',
          apply: (dynamic query) => query.eq('can_view', true),
        );

    return accessRows
        .map((Map<String, dynamic> row) => row['route'] as String)
        .toSet();
  }

  Future<void> setWarehouseRoleMenuAccess({
    required String roleId,
    required String routeLocation,
    required bool canAccess,
  }) async {
    await _supabaseClient.from('role_menus').upsert(<String, dynamic>{
      'role_id': roleId,
      'route': routeLocation,
      'can_view': canAccess,
      'can_create': canAccess,
      'can_update': canAccess,
      'can_delete': canAccess,
    }, onConflict: 'role_id,route');
  }

  Future<WarehouseRoleSummary> createWarehouseRole({
    required String warehouseId,
    required String name,
    required String? description,
  }) async {
    final String roleKey = name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');

    final Map<String, dynamic> response = await _supabaseClient
        .from('roles')
        .insert(<String, dynamic>{
          'warehouse_id': warehouseId,
          'scope_type': 'warehouse',
          'role_key': roleKey.isEmpty ? 'role' : roleKey,
          'name': name.trim(),
          'description': description,
        })
        .select('id, role_key, name, description, is_active')
        .single();

    return WarehouseRoleSummary.fromMap(response);
  }

  Future<List<WarehouseUserSummary>> fetchWarehouseUsers({
    required String warehouseId,
  }) async {
    final List<Map<String, dynamic>> roleRows = await _selectRows(
      'roles',
      columns: 'id, role_key, name, scope_type, warehouse_id, is_active',
      apply: (dynamic query) => query.eq('is_active', true),
    );
    final Map<String, Map<String, dynamic>> rolesById = {
      for (final Map<String, dynamic> row in roleRows) row['id'] as String: row,
    };

    final List<Map<String, dynamic>> assignmentRows = await _selectRows(
      'user_roles',
      columns: 'user_id, role_id, is_active',
      apply: (dynamic query) => query.eq('is_active', true),
    );

    final Map<String, Set<String>> roleNamesByUserId = <String, Set<String>>{};
    final Map<String, Set<String>> warehouseRoleIdsByUserId =
        <String, Set<String>>{};
    final Map<String, Set<String>> roleSourcesByUserId =
        <String, Set<String>>{};
    final Set<String> includedUserIds = <String>{};

    for (final Map<String, dynamic> assignment in assignmentRows) {
      final String? userId = assignment['user_id'] as String?;
      final String? roleId = assignment['role_id'] as String?;
      if (userId == null || roleId == null) {
        continue;
      }

      final Map<String, dynamic>? role = rolesById[roleId];
      if (role == null) {
        continue;
      }

      final String scopeType = (role['scope_type'] as String? ?? '').trim();
      final String roleKey = (role['role_key'] as String? ?? '')
          .trim()
          .toLowerCase();
      final String roleName = (role['name'] as String? ?? '').trim();
      final String roleNameLower = roleName.toLowerCase();
      final String? roleWarehouseId = role['warehouse_id'] as String?;

      final bool isWarehouseRole =
          scopeType == 'warehouse' && roleWarehouseId == warehouseId;
      final bool isSystemAdmin =
          scopeType == 'system' &&
          (roleKey == 'admin' || roleNameLower == 'admin');

      if (!isWarehouseRole && !isSystemAdmin) {
        continue;
      }

      includedUserIds.add(userId);
      roleNamesByUserId
          .putIfAbsent(userId, () => <String>{})
          .add(roleName.isEmpty ? 'Role' : roleName);

      if (isWarehouseRole) {
        warehouseRoleIdsByUserId
            .putIfAbsent(userId, () => <String>{})
            .add(roleId);
        roleSourcesByUserId
            .putIfAbsent(userId, () => <String>{})
            .add('warehouse role');
      }

      if (isSystemAdmin) {
        roleSourcesByUserId
            .putIfAbsent(userId, () => <String>{})
            .add('system admin');
      }
    }

    if (includedUserIds.isEmpty) {
      return const <WarehouseUserSummary>[];
    }

    final List<Map<String, dynamic>> userRows =
        await _selectRowsByInFilterChunks(
          'Users',
          column: 'id',
          values: includedUserIds,
          columns: 'id, email, first_name, middle_name, last_name, is_active',
        );

    final List<WarehouseUserSummary> results =
        userRows
            .where((Map<String, dynamic> user) => user['is_active'] != false)
            .map((Map<String, dynamic> user) {
              final String userId = user['id'] as String;
              final String firstName =
                  (user['first_name'] as String?)?.trim() ?? '';
              final String middleName =
                  (user['middle_name'] as String?)?.trim() ?? '';
              final String lastName =
                  (user['last_name'] as String?)?.trim() ?? '';
              final String displayName = <String>[
                firstName,
                middleName,
                lastName,
              ].where((String value) => value.isNotEmpty).join(' ').trim();

              final List<String> roleNames =
                  (roleNamesByUserId[userId] ?? <String>{}).toList()..sort();
              final List<String> warehouseRoleIds =
                  (warehouseRoleIdsByUserId[userId] ?? <String>{}).toList()
                    ..sort();
              final List<String> roleSources =
                  (roleSourcesByUserId[userId] ?? <String>{}).toList()..sort();

              return WarehouseUserSummary(
                userId: userId,
                displayName: displayName.isEmpty
                    ? 'Pending profile setup'
                    : displayName,
                email: (user['email'] as String?)?.trim() ?? '',
                status: 'active',
                roleNames: roleNames,
                warehouseRoleIds: warehouseRoleIds,
                roleSources: roleSources,
              );
            })
            .toList()
          ..sort((WarehouseUserSummary a, WarehouseUserSummary b) {
            return a.displayName.toLowerCase().compareTo(
              b.displayName.toLowerCase(),
            );
          });

    return results;
  }

  Future<List<InvitableUserSummary>> findInvitableUsersByEmail({
    required String warehouseId,
    required String query,
  }) async {
    final String normalizedQuery = query.trim().toLowerCase();
    developer.log(
      'Invite search started for warehouseId=$warehouseId query=$normalizedQuery',
      name: 'WarehouseRemoteDataSource',
    );
    if (normalizedQuery.isEmpty) {
      developer.log(
        'Invite search aborted because query is empty.',
        name: 'WarehouseRemoteDataSource',
      );
      return const <InvitableUserSummary>[];
    }

    final List<dynamic> roleRows = await _supabaseClient
        .from('roles')
        .select('id, scope_type, warehouse_id, role_key, name, is_active')
        .eq('is_active', true);
    final Map<String, Map<String, dynamic>> rolesById = {
      for (final Map<String, dynamic> row
          in roleRows.cast<Map<String, dynamic>>())
        row['id'] as String: row,
    };
    final List<dynamic> assignmentRows = await _supabaseClient
        .from('user_roles')
        .select('user_id, role_id, is_active')
        .eq('is_active', true);

    final Set<String> existingUserIds = <String>{};
    for (final Map<String, dynamic> assignment
        in assignmentRows.cast<Map<String, dynamic>>()) {
      final String? userId = assignment['user_id'] as String?;
      final String? roleId = assignment['role_id'] as String?;
      if (userId == null || roleId == null) {
        continue;
      }
      final Map<String, dynamic>? role = rolesById[roleId];
      if (role == null) {
        continue;
      }
      final String scopeType = (role['scope_type'] as String? ?? '').trim();
      final String? roleWarehouseId = role['warehouse_id'] as String?;
      if (scopeType == 'warehouse' && roleWarehouseId == warehouseId) {
        existingUserIds.add(userId);
      }
    }
    developer.log(
      'Existing warehouse members for warehouseId=$warehouseId -> $existingUserIds',
      name: 'WarehouseRemoteDataSource',
    );

    final List<dynamic> userRows = await _supabaseClient
        .from('Users')
        .select('id, email, first_name, middle_name, last_name')
        .ilike('email', '%$normalizedQuery%')
        .order('email')
        .limit(8);

    developer.log(
      'Matched users before warehouse filtering: ${userRows.cast<Map<String, dynamic>>().map((Map<String, dynamic> row) => {'id': row['id'], 'email': row['email']}).toList()}',
      name: 'WarehouseRemoteDataSource',
    );

    final List<InvitableUserSummary> results = userRows
        .cast<Map<String, dynamic>>()
        .where(
          (Map<String, dynamic> row) =>
              !existingUserIds.contains(row['id'] as String),
        )
        .map((Map<String, dynamic> row) {
          final String firstName = (row['first_name'] as String?)?.trim() ?? '';
          final String middleName =
              (row['middle_name'] as String?)?.trim() ?? '';
          final String lastName = (row['last_name'] as String?)?.trim() ?? '';
          final String displayName = <String>[
            firstName,
            middleName,
            lastName,
          ].where((String value) => value.isNotEmpty).join(' ').trim();

          return InvitableUserSummary(
            userId: row['id'] as String,
            email: (row['email'] as String?)?.trim() ?? '',
            displayName: displayName.isEmpty
                ? 'Pending profile setup'
                : displayName,
          );
        })
        .where((InvitableUserSummary user) => user.email.isNotEmpty)
        .toList();

    developer.log(
      'Invitable users after warehouse filtering for warehouseId=$warehouseId: ${results.map((InvitableUserSummary user) => {'id': user.userId, 'email': user.email}).toList()}',
      name: 'WarehouseRemoteDataSource',
    );

    return results;
  }

  Future<void> inviteUserToWarehouse({
    required String warehouseId,
    required String targetUserId,
    required String warehouseRoleId,
    required String message,
  }) async {
    await _supabaseClient.rpc(
      'admin_assign_warehouse_user_role',
      params: <String, dynamic>{
        'p_warehouse_id': warehouseId,
        'p_user_id': targetUserId,
        'p_role_id': warehouseRoleId,
      },
    );
  }

  Future<void> setWarehouseUserRoles({
    required String warehouseId,
    required String targetUserId,
    required List<String> warehouseRoleIds,
  }) async {
    await _supabaseClient.rpc(
      'admin_set_user_warehouse_roles',
      params: <String, dynamic>{
        'p_warehouse_id': warehouseId,
        'p_user_id': targetUserId,
        'p_role_ids': warehouseRoleIds,
      },
    );
  }

  Future<List<AppNotificationSummary>> fetchNotifications() async {
    return _fetchNotifications();
  }

  Future<List<AppNotificationSummary>> _fetchNotifications() async {
    final String profileId = _requireCurrentUser().id;

    final List<Map<String, dynamic>> rows = await _selectRows(
      'Notifications',
      columns:
          'id, title, message, status, notification_type, warehouse_id, warehouse_role_id',
      apply: (dynamic query) => query
          .eq('recipient_user_id', profileId)
          .order('created_at', ascending: false),
    );

    if (rows.isEmpty) {
      return const <AppNotificationSummary>[];
    }

    final List<Map<String, dynamic>> notifications = rows;
    final Set<String> warehouseIds = notifications
        .map((Map<String, dynamic> row) => row['warehouse_id'] as String?)
        .whereType<String>()
        .toSet();
    final Set<String> warehouseRoleIds = notifications
        .map((Map<String, dynamic> row) => row['warehouse_role_id'] as String?)
        .whereType<String>()
        .toSet();

    final Map<String, Map<String, dynamic>> warehousesById = {};
    if (warehouseIds.isNotEmpty) {
      final List<Map<String, dynamic>> warehouseRows =
          await _selectRowsByInFilterChunks(
            'Warehouses',
            column: 'id',
            values: warehouseIds,
            columns: 'id, code, name',
          );
      for (final Map<String, dynamic> row in warehouseRows) {
        warehousesById[row['id'] as String] = row;
      }
    }

    final Map<String, Map<String, dynamic>> rolesById = {};
    if (warehouseRoleIds.isNotEmpty) {
      final List<Map<String, dynamic>> roleRows =
          await _selectRowsByInFilterChunks(
            'roles',
            column: 'id',
            values: warehouseRoleIds,
            columns: 'id, name',
          );
      for (final Map<String, dynamic> row in roleRows) {
        rolesById[row['id'] as String] = row;
      }
    }

    return notifications.map((Map<String, dynamic> row) {
      final Map<String, dynamic>? warehouse =
          warehousesById[row['warehouse_id'] as String?];
      final Map<String, dynamic>? role =
          rolesById[row['warehouse_role_id'] as String?];

      return AppNotificationSummary(
        id: row['id'] as String,
        title: row['title'] as String? ?? 'Notification',
        message: row['message'] as String? ?? '',
        status: row['status'] as String? ?? 'unread',
        notificationType: row['notification_type'] as String? ?? 'system',
        warehouseId: row['warehouse_id'] as String?,
        warehouseName: warehouse?['name'] as String?,
        warehouseCode: warehouse?['code'] as String?,
        warehouseRoleId: row['warehouse_role_id'] as String?,
        warehouseRoleName: role?['name'] as String?,
      );
    }).toList();
  }

  Future<List<Map<String, dynamic>>> _fetchWarehouseDeviceRows({
    required String warehouseId,
  }) async {
    try {
      return _selectRows(
        'warehouse_devices',
        columns: 'id',
        apply: (dynamic query) =>
            query.eq('warehouse_id', warehouseId).eq('status', 'active'),
      );
    } on PostgrestException {
      return const <Map<String, dynamic>>[];
    }
  }

  WarehouseLineJobRecord _warehouseLineJobFromRow(Map<String, dynamic> row) {
    final Map<String, dynamic>? order = _normalizeRelatedMap(
      row['production_orders'],
    );
    final Map<String, dynamic>? detail = _normalizeRelatedMap(
      row['production_order_details'],
    );
    final Map<String, dynamic>? variant = _normalizeRelatedMap(
      detail?['product_variants'],
    );
    final Map<String, dynamic>? product = _normalizeRelatedMap(
      variant?['products'],
    );
    final Map<String, dynamic>? fabricType = _normalizeRelatedMap(
      variant?['fabric_types'],
    );
    final Map<String, dynamic>? colorRow = _normalizeRelatedMap(
      fabricType?['colors'],
    );
    final Map<String, dynamic>? sizeRow = _normalizeRelatedMap(
      variant?['sizes'],
    );

    final String? sku = variant?['sku'] as String?;
    final String? color = colorRow?['name'] as String?;
    final String? size = sizeRow?['prefix'] as String?;
    final String? productName = product?['product_name'] as String?;

    return WarehouseLineJobRecord(
      id: row['id'] as String,
      warehouseId: row['warehouse_id'] as String? ?? '',
      warehouseLineId: row['warehouse_line_id'] as String? ?? '',
      productionOrderId: row['production_order_id'] as String? ?? '',
      productionOrderDetailId:
          row['production_order_detail_id'] as String? ?? '',
      poNumber: order?['po_number'] as String? ?? 'Unknown PO',
      customerName: order?['customer_name'] as String? ?? 'Unknown customer',
      dueDate: _parseDateTime(order?['due_date']),
      lineNumber: detail?['line_number'] as int? ?? 0,
      quantity: row['quantity'] as int? ?? 0,
      sku: sku,
      productName: productName,
      productCode: product?['product_code'] as String?,
      variantLabel: [
        productName,
        if (color != null || size != null)
          '${color ?? 'N/A'} / ${size ?? 'N/A'}',
        if (sku != null) sku,
      ].join(' • '),
      stageCode: row['stage_code'] as String?,
      stageName: row['stage_name'] as String?,
      stageStatus: row['stage_status'] as String?,
      startedAt: _parseDateTime(row['started_at']),
      completedAt: _parseDateTime(row['completed_at']),
      status: row['status'] as String? ?? 'active',
    );
  }

  Map<String, dynamic>? _normalizeRelatedMap(dynamic value) {
    if (value is List<dynamic>) {
      if (value.isEmpty) {
        return null;
      }
      return value.first as Map<String, dynamic>?;
    }

    return value as Map<String, dynamic>?;
  }

  Future<void> acceptWarehouseInvite({required String notificationId}) async {
    final String profileId = _requireCurrentUser().id;

    final Map<String, dynamic> notification = await _supabaseClient
        .from('Notifications')
        .select(
          'id, warehouse_id, warehouse_role_id, status, notification_type, recipient_user_id',
        )
        .eq('id', notificationId)
        .eq('recipient_user_id', profileId)
        .single();

    if (notification['notification_type'] != 'warehouse_invite') {
      throw StateError('This notification is not a warehouse invite.');
    }

    final String? warehouseId = notification['warehouse_id'] as String?;
    final String? warehouseRoleId =
        notification['warehouse_role_id'] as String?;
    if (warehouseId == null || warehouseRoleId == null) {
      throw StateError('Invite details are incomplete.');
    }

    await _supabaseClient
        .from('WarehouseUsers')
        .update(<String, dynamic>{
          'status': 'active',
          'joined_at': DateTime.now().toIso8601String(),
        })
        .eq('warehouse_id', warehouseId)
        .eq('user_id', profileId);

    final Map<String, dynamic>? existingAssignment = await _supabaseClient
        .from('user_roles')
        .select('id, is_active')
        .eq('user_id', profileId)
        .eq('role_id', warehouseRoleId)
        .maybeSingle();

    if (existingAssignment == null) {
      await _supabaseClient.from('user_roles').insert(<String, dynamic>{
        'user_id': profileId,
        'role_id': warehouseRoleId,
        'is_active': true,
      });
    } else if (existingAssignment['is_active'] != true) {
      await _supabaseClient
          .from('user_roles')
          .update(<String, dynamic>{'is_active': true})
          .eq('id', existingAssignment['id'] as String);
    }

    await _supabaseClient
        .from('Notifications')
        .update(<String, dynamic>{
          'status': 'accepted',
          'responded_at': DateTime.now().toIso8601String(),
          'read_at': DateTime.now().toIso8601String(),
        })
        .eq('id', notificationId)
        .eq('recipient_user_id', profileId);
  }

  Future<void> declineWarehouseInvite({required String notificationId}) async {
    final String profileId = _requireCurrentUser().id;

    final Map<String, dynamic> notification = await _supabaseClient
        .from('Notifications')
        .select('warehouse_id, recipient_user_id, notification_type')
        .eq('id', notificationId)
        .eq('recipient_user_id', profileId)
        .single();

    final String? warehouseId = notification['warehouse_id'] as String?;
    if (notification['notification_type'] == 'warehouse_invite' &&
        warehouseId != null) {
      await _supabaseClient
          .from('WarehouseUsers')
          .update(<String, dynamic>{'status': 'inactive'})
          .eq('warehouse_id', warehouseId)
          .eq('user_id', profileId);
    }

    await _supabaseClient
        .from('Notifications')
        .update(<String, dynamic>{
          'status': 'declined',
          'responded_at': DateTime.now().toIso8601String(),
          'read_at': DateTime.now().toIso8601String(),
        })
        .eq('id', notificationId)
        .eq('recipient_user_id', profileId);
  }

  // Future<String _requireCurrentUser() async .id{
  //   final User user = _requireCurrentUser();
  //   final Map<String, dynamic>? profile = await _supabaseClient
  //       .from('Users')
  //       .select('id')
  //       .eq('auth_id', user.id)
  //       .maybeSingle();

  //   final String? profileId = profile?['id'] as String?;
  //   if (profileId == null) {
  //     throw const AuthException('No user profile found for the current account.');
  //   }

  //   return profileId;
  // }

  Future<String> _loadDisplayName(String profileId) async {
    final Map<String, dynamic>? profile = await _supabaseClient
        .from('Users')
        .select('first_name, middle_name, last_name')
        .eq('id', profileId)
        .maybeSingle();

    if (profile == null) {
      return 'Assigned user';
    }

    final String firstName = (profile['first_name'] as String?)?.trim() ?? '';
    final String middleName = (profile['middle_name'] as String?)?.trim() ?? '';
    final String lastName = (profile['last_name'] as String?)?.trim() ?? '';
    final String displayName = <String>[
      firstName,
      middleName,
      lastName,
    ].where((String value) => value.isNotEmpty).join(' ').trim();

    return displayName.isEmpty ? 'Assigned user' : displayName;
  }

  Future<Map<String, String>> _fetchVariantLabelsById(
    List<String> variantIds,
  ) async {
    if (variantIds.isEmpty) {
      return <String, String>{};
    }

    final List<Map<String, dynamic>> response =
        await _selectRowsByInFilterChunks(
          'product_variants',
          column: 'id',
          values: variantIds,
          columns: 'id, sku, unit, fabric_types(colors(name)), sizes(prefix)',
        );

    return <String, String>{
      for (final Map<String, dynamic> row in response)
        row['id'] as String: <String>[
          row['sku'] as String? ?? '',
          _normalizeRelatedMap(
                    _normalizeRelatedMap(row['fabric_types'])?['colors'],
                  )?['name']
                  as String? ??
              '',
          _normalizeRelatedMap(row['sizes'])?['prefix'] as String? ?? '',
          row['unit'] as String? ?? '',
        ].where((String value) => value.trim().isNotEmpty).join(' / '),
    };
  }

  WarehouseZoneType _parseZoneType(String? value) {
    return switch (value) {
      'pick_zone' => WarehouseZoneType.pickZone,
      'bulk_zone' => WarehouseZoneType.bulkZone,
      _ => WarehouseZoneType.openBin,
    };
  }

  DateTime? _parseDateTime(dynamic value) {
    if (value is! String || value.isEmpty) {
      return null;
    }

    return DateTime.tryParse(value);
  }

  String? _nullableValue(String? value) {
    final String normalized = value?.trim() ?? '';
    return normalized.isEmpty ? null : normalized;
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

  Future<void> _executeWarehouseRpc({
    required String functionName,
    required Map<String, dynamic> params,
  }) async {
    await _executeWarehouseRpcForMessage(
      functionName: functionName,
      params: params,
    );
  }

  Future<String> _executeWarehouseRpcForMessage({
    required String functionName,
    required Map<String, dynamic> params,
  }) async {
    final dynamic rawResponse = await _supabaseClient.rpc(
      functionName,
      params: params,
    );
    final Map<String, dynamic> response = Map<String, dynamic>.from(
      rawResponse as Map,
    );
    final bool success = response['success'] as bool? ?? false;
    final String message =
        response['message'] as String? ?? 'Warehouse request failed.';

    if (!success) {
      throw StateError(message);
    }

    return message;
  }

  User _requireCurrentUser() {
    final User? user = _supabaseClient.auth.currentUser;

    if (user == null) {
      throw const AuthException('No authenticated user found.');
    }

    return user;
  }

  Future<List<WarehouseBinEventLogRecord>> fetchBinEventLog({
    required String binId,
    int limit = 50,
  }) async {
    final List<Map<String, dynamic>> rows = await _selectRows(
      'warehouse_inventory_events',
      columns:
          'id, event_type, quantity, from_zone_type, from_label, to_zone_type, '
          'to_label, product_variant_id, note, created_at',
      apply: (dynamic query) => query
          .or('from_bin_id.eq.$binId,to_bin_id.eq.$binId')
          .order('created_at', ascending: false)
          .limit(limit),
    );

    final Set<String> variantIds = rows
        .map((Map<String, dynamic> row) => row['product_variant_id'] as String?)
        .whereType<String>()
        .where((String value) => value.isNotEmpty)
        .toSet();
    final Map<String, String> variantLabelsById = await _fetchVariantLabelsById(
      variantIds.toList(),
    );

    return rows
        .map(
          (Map<String, dynamic> row) => WarehouseBinEventLogRecord(
            id: row['id'] as String,
            eventType: row['event_type'] as String? ?? '',
            quantity: row['quantity'] as int? ?? 0,
            fromZoneType: row['from_zone_type'] as String?,
            fromLabel: row['from_label'] as String?,
            toZoneType: row['to_zone_type'] as String?,
            toLabel: row['to_label'] as String?,
            productVariantLabel: row['product_variant_id'] == null
                ? null
                : variantLabelsById[row['product_variant_id'] as String],
            note: row['note'] as String?,
            createdAt: _parseDateTime(row['created_at']),
          ),
        )
        .toList(growable: false);
  }

  Future<List<WarehouseBulkEntryRecord>> fetchBulkEntriesForBin({
    required String binId,
  }) async {
    final List<Map<String, dynamic>> rows = await _selectRows(
      'warehouse_bulk_entries',
      columns:
          'id, bulk_bin_id, product_variant_id, entry_code, quantity, status, created_at',
      apply: (dynamic query) => query
          .eq('bulk_bin_id', binId)
          .neq('status', 'deleted')
          .order('created_at', ascending: false),
    );

    final Set<String> variantIds = rows
        .map((Map<String, dynamic> row) => row['product_variant_id'] as String?)
        .whereType<String>()
        .where((String value) => value.isNotEmpty)
        .toSet();
    final Map<String, String> variantLabelsById = await _fetchVariantLabelsById(
      variantIds.toList(),
    );
    final Map<String, String> variantSkusById = await _fetchVariantSkusById(
      variantIds.toList(),
    );

    return rows
        .where((Map<String, dynamic> row) => (row['status'] as String? ?? 'active') == 'active')
        .map(
          (Map<String, dynamic> row) => WarehouseBulkEntryRecord(
            id: row['id'] as String,
            entryCode: row['entry_code'] as String? ?? 'Bulk Entry',
            quantity: row['quantity'] as int? ?? 0,
            status: row['status'] as String? ?? 'active',
            productVariantId: row['product_variant_id'] as String? ?? '',
            productVariantSku:
                variantSkusById[row['product_variant_id'] as String? ?? ''],
            productVariantLabel:
                variantLabelsById[row['product_variant_id'] as String? ?? ''],
            createdAt: _parseDateTime(row['created_at']),
          ),
        )
        .toList(growable: false);
  }

  Future<Map<String, String>> _fetchVariantSkusById(
    List<String> variantIds,
  ) async {
    if (variantIds.isEmpty) {
      return <String, String>{};
    }

    final List<Map<String, dynamic>> response =
        await _selectRowsByInFilterChunks(
          'product_variants',
          column: 'id',
          values: variantIds,
          columns: 'id, sku',
        );

    return <String, String>{
      for (final Map<String, dynamic> row in response)
        row['id'] as String: row['sku'] as String? ?? '',
    };
  }
}
