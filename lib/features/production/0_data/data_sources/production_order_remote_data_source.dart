import 'package:flutter/foundation.dart';
import 'package:production_system_online/features/production/0_data/models/production_cutting_job.dart';
import 'package:production_system_online/features/production/0_data/models/production_item_timeline_event.dart';
import 'package:production_system_online/features/production/0_data/models/production_item_stage_summary.dart';
import 'package:production_system_online/features/production/0_data/models/production_order_detail.dart';
import 'package:production_system_online/features/production/0_data/models/production_order_summary.dart';
import 'package:production_system_online/features/production/0_data/models/production_order_upsert_input.dart';
import 'package:production_system_online/features/production/0_data/models/production_packing_temp_bin.dart';
import 'package:production_system_online/features/production/0_data/models/production_product_stage_flow_option.dart';
import 'package:production_system_online/features/production/0_data/models/production_rejected_item.dart';
import 'package:production_system_online/features/production/0_data/models/production_stage_rejection_panel.dart';
import 'package:production_system_online/features/production/0_data/models/production_unit_item.dart';
import 'package:production_system_online/features/production/0_data/models/production_line_assignment_payload.dart';
import 'package:production_system_online/features/production/0_data/models/production_stage_queue_item.dart';
import 'package:production_system_online/features/production/0_data/models/warehouse_line_record.dart';
import 'package:production_system_online/features/production/1_domain/entities/production_stage_board_snapshot.dart';
import 'package:production_system_online/features/production/0_data/models/warehouse_line.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProductionOrderRemoteDataSource {
  const ProductionOrderRemoteDataSource({
    required SupabaseClient supabaseClient,
  }) : _supabaseClient = supabaseClient;

  final SupabaseClient _supabaseClient;

  Future<ProductionStageBoardSnapshot> fetchProductionStageBoardSummary({
    required String warehouseId,
    required String stage,
  }) async {
    final String functionName = _stageWorkspaceSummaryFunctionName(stage);
    final Map<String, dynamic> params = <String, dynamic>{
      'p_warehouse_id': warehouseId,
      'p_stage': stage,
    };

    _logRpcCall(functionName, params);
    final Map<String, dynamic> response = await _rpcMap(
      functionName,
      params: params,
    );
    _logRpcSuccess(functionName, response);

    final bool canView = response['canView'] as bool? ?? false;
    if (!canView) {
      return const ProductionStageBoardSnapshot(
        orders: <ProductionOrderDetail>[],
        itemsByDetailId: <String, List<ProductionUnitItem>>{},
        warehouseLines: <WarehouseLine>[],
        warehouseLineRecords: <WarehouseLineRecord>[],
        canViewProductionOrders: false,
        canUpdateProductionOrders: false,
      );
    }

    final List<ProductionOrderDetail> orders =
        (response['orders'] as List<dynamic>? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>()
            .map((Map<String, dynamic> row) {
              final List<ProductionOrderLineDetail> lines =
                  (row['lines'] as List<dynamic>? ?? const <dynamic>[])
                      .cast<Map<String, dynamic>>()
                      .map(ProductionOrderLineDetail.fromMap)
                      .toList(growable: false);
              return ProductionOrderDetail.fromMap(row, lines: lines);
            })
            .toList(growable: false);

    debugPrint(
      '[ProductionOrderRemoteDataSource] $functionName parsed orders=${orders.length} '
      'lines=${orders.fold<int>(0, (int total, ProductionOrderDetail order) => total + order.lines.length)} '
      'rawOrdersType=${response['orders']?.runtimeType}',
    );

    final List<WarehouseLine> warehouseLines =
        (response['warehouseLines'] as List<dynamic>? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>()
            .map((Map<String, dynamic> row) {
              return WarehouseLine(
                isDeleted: false,
                isSynced: true,
                syncAction: null,
                localUpdatedAt: DateTime.now(),
                lastSyncedAt: null,
                id: row['id'] as String,
                warehouseId: row['warehouse_id'] as String,
                name: row['name'] as String? ?? '',
                productionStageId: row['production_stage_id'] as String?,
                createdAt: _parseDateTime(row['created_at']),
                updatedAt: _parseDateTime(row['updated_at']),
                createdBy: row['created_by'] as String?,
              );
            })
            .toList(growable: false);

    final List<WarehouseLineRecord> warehouseLineRecords =
        (response['warehouseLineRecords'] as List<dynamic>? ??
                const <dynamic>[])
            .cast<Map<String, dynamic>>()
            .map(WarehouseLineRecord.fromRpcMap)
            .toList(growable: false);

    return ProductionStageBoardSnapshot(
      orders: orders,
      itemsByDetailId: const <String, List<ProductionUnitItem>>{},
      stageSummariesByDetailId: const <String, ProductionItemStageSummary>{},
      warehouseLines: warehouseLines,
      warehouseLineRecords: warehouseLineRecords,
      canViewProductionOrders: canView,
      canUpdateProductionOrders: response['canUpdate'] as bool? ?? false,
    );
  }

  Future<List<ProductionOrderSummary>> fetchProductionOrders({
    required String warehouseId,
  }) async {
    final Map<String, dynamic> response = await _rpcMap(
      'production_get_orders',
      params: <String, dynamic>{
        'p_warehouse_id': warehouseId,
        'p_page': 1,
        'p_page_size': 50,
      },
    );

    final List<dynamic> records =
        response['records'] as List<dynamic>? ?? const <dynamic>[];
    final List<Map<String, dynamic>> scopedRecords = records
        .cast<Map<String, dynamic>>()
        .where(
          (Map<String, dynamic> row) =>
              _extractWarehouseId(row).isNotEmpty &&
              _extractWarehouseId(row) == warehouseId,
        )
        .toList(growable: false);

    return scopedRecords.map((Map<String, dynamic> row) {
      return ProductionOrderSummary.fromMap(<String, dynamic>{
        'id': row['id'],
        'po_number': row['poNumber'],
        'customer_name': row['customerName'],
        'priority': row['priority'],
        'status': row['status'],
        'due_date': row['dueDate'],
        'total_quantity': row['totalQuantity'],
        'created_at': row['createdAt'],
      });
    }).toList();
  }

  Future<ProductionOrderDetail> fetchProductionOrderById({
    required String orderId,
  }) async {
    final Map<String, dynamic> order = await _supabaseClient
        .from('production_orders')
        .select(
          'id, po_number, customer_reference, customer_name, priority, status, due_date, notes, total_quantity',
        )
        .eq('id', orderId)
        .single();

    final List<dynamic> lineResponse = await _supabaseClient.rpc(
      'production_get_order_details',
      params: <String, dynamic>{
        'p_order_ids': <String>[orderId],
      },
    );

    final List<ProductionOrderLineDetail> lines = lineResponse
        .cast<Map<String, dynamic>>()
        .map(_productionOrderLineDetailFromRpc)
        .toList();

    return ProductionOrderDetail.fromMap(order, lines: lines);
  }

  Future<List<ProductionOrderDetail>> fetchProductionOrdersWithDetails({
    required String warehouseId,
  }) async {
    final Map<String, dynamic> ordersResponse = await _rpcMap(
      'production_get_orders',
      params: <String, dynamic>{
        'p_warehouse_id': warehouseId,
        'p_page': 1,
        'p_page_size': 50,
      },
    );

    final List<Map<String, dynamic>> orderRows =
        (ordersResponse['records'] as List<dynamic>? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>()
            .where(
              (Map<String, dynamic> row) =>
                  _extractWarehouseId(row).isNotEmpty &&
                  _extractWarehouseId(row) == warehouseId,
            )
            .toList(growable: false);
    if (orderRows.isEmpty) {
      return const <ProductionOrderDetail>[];
    }

    final List<String> orderIds = orderRows
        .map((Map<String, dynamic> row) => row['id'] as String)
        .toList();

    final List<dynamic> detailResponse = await _supabaseClient.rpc(
      'production_get_order_details',
      params: <String, dynamic>{'p_order_ids': orderIds},
    );

    final Map<String, List<ProductionOrderLineDetail>> linesByOrderId =
        <String, List<ProductionOrderLineDetail>>{};
    for (final Map<String, dynamic> row
        in detailResponse.cast<Map<String, dynamic>>()) {
      final ProductionOrderLineDetail line = _productionOrderLineDetailFromRpc(
        row,
      );
      final String orderId = row['productionOrderId'] as String? ?? '';
      final List<ProductionOrderLineDetail> orderLines = linesByOrderId
          .putIfAbsent(orderId, () => <ProductionOrderLineDetail>[]);
      orderLines.add(line);
    }

    for (final List<ProductionOrderLineDetail> lines in linesByOrderId.values) {
      lines.sort(
        (ProductionOrderLineDetail left, ProductionOrderLineDetail right) =>
            left.lineNumber.compareTo(right.lineNumber),
      );
    }

    return orderRows.map((Map<String, dynamic> row) {
      final String orderId = row['id'] as String;
      return ProductionOrderDetail.fromMap(<String, dynamic>{
        'id': row['id'],
        'po_number': row['poNumber'],
        'customer_reference': row['customerReference'],
        'customer_name': row['customerName'],
        'priority': row['priority'],
        'status': row['status'],
        'due_date': row['dueDate'],
        'notes': row['notes'],
        'total_quantity': row['totalQuantity'],
      }, lines: linesByOrderId[orderId] ?? const <ProductionOrderLineDetail>[]);
    }).toList();
  }

  Future<List<ProductionUnitItem>> fetchProductionItemsForDetails({
    required List<String> detailIds,
  }) async {
    if (detailIds.isEmpty) {
      return const <ProductionUnitItem>[];
    }

    const String functionName = 'production_get_order_detail_items';
    final Map<String, dynamic> params = <String, dynamic>{
      'p_detail_ids': detailIds,
    };
    _logRpcCall(functionName, params);
    if (detailIds.length > 25) {
      debugPrint(
        '[ProductionOrderRemoteDataSource] BULK detail item fetch '
        'count=${detailIds.length}\n${StackTrace.current}',
      );
    }

    try {
      final dynamic rawResponse = await _supabaseClient.rpc(
        functionName,
        params: params,
      );
      if (rawResponse is! List<dynamic>) {
        throw StateError(
          'Expected a list from $functionName but received ${rawResponse.runtimeType}.',
        );
      }

      final List<Map<String, dynamic>> rows = rawResponse
          .cast<Map<dynamic, dynamic>>()
          .map((Map<dynamic, dynamic> row) {
            return Map<String, dynamic>.from(row);
          })
          .toList(growable: false);
      debugPrint(
        '[ProductionOrderRemoteDataSource] $functionName row_count=${rows.length}'
        '${rows.isNotEmpty ? ' sample_keys=${rows.first.keys.toList()}' : ''}',
      );

      return rows
          .map((Map<String, dynamic> row) {
            try {
              return ProductionUnitItem(
                id: _readRpcString(row, <String>['id']),
                productionOrderDetailId: _readRpcString(row, <String>[
                  'productionOrderDetailId',
                  'production_order_detail_id',
                ]),
                unitNumber: _readRpcInt(row, <String>[
                  'unitNumber',
                  'unit_number',
                ]),
                serialCode: _readRpcNullableString(row, <String>[
                  'serialCode',
                  'serial_code',
                ]),
                status: _readRpcString(row, <String>[
                  'status',
                ], fallback: 'pending'),
                isHold: _readRpcBool(row, <String>['isHold', 'is_hold']),
                holdReason: _readRpcNullableString(row, <String>[
                  'holdReason',
                  'hold_reason',
                ]),
                currentStageId: _readRpcNullableString(row, <String>[
                  'currentStageId',
                  'current_stage_id',
                ]),
                currentStageCode: _readRpcNullableString(row, <String>[
                  'currentStageCode',
                  'current_stage_code',
                ]),
                currentStageName: _readRpcNullableString(row, <String>[
                  'currentStageName',
                  'current_stage_name',
                ]),
                warehouseLineId: _readRpcNullableString(row, <String>[
                  'warehouseLineId',
                  'warehouse_line_id',
                ]),
                isStain: _readRpcBool(row, <String>['isStain', 'is_stain']),
                isRedo: _readRpcBool(row, <String>['isRedo', 'is_redo']),
              );
            } catch (error) {
              debugPrint(
                '[ProductionOrderRemoteDataSource] production_get_order_detail_items '
                'mapping failure row=$row error=$error',
              );
              rethrow;
            }
          })
          .toList(growable: false);
    } catch (error) {
      _logRpcFailure(functionName, params, error);
      rethrow;
    }
  }

  Future<List<ProductionUnitItem>> fetchProductionItemsForDetail({
    required String detailId,
  }) {
    return fetchProductionItemsForDetails(detailIds: <String>[detailId]);
  }

  Future<List<ProductionItemStageSummary>> fetchProductionItemStageSummaries({
    required String warehouseId,
  }) async {
    final List<dynamic> response = await _supabaseClient
        .from('production_item_stage_summary')
        .select('*')
        .eq('warehouse_id', warehouseId);
    return response
        .cast<Map<String, dynamic>>()
        .map(ProductionItemStageSummary.fromMap)
        .toList(growable: false);
  }

  Future<List<ProductionStageRejectionPanel>> fetchStageRejectionPanels({
    required String productVariantId,
  }) async {
    final Map<String, dynamic>? variant = await _supabaseClient
        .from('product_variants')
        .select('products(category)')
        .eq('id', productVariantId)
        .maybeSingle();
    final Map<String, dynamic> product =
        variant?['products'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final String categoryName = product['category'] as String? ?? '';
    if (categoryName.trim().isEmpty) {
      return const <ProductionStageRejectionPanel>[];
    }

    final Map<String, dynamic>? category = await _supabaseClient
        .from('product_categories')
        .select('id')
        .eq('name', categoryName.trim())
        .maybeSingle();
    final String? categoryId = category?['id'] as String?;
    if (categoryId == null) {
      return const <ProductionStageRejectionPanel>[];
    }

    final List<dynamic> panelRows = await _supabaseClient
        .from('product_category_panels')
        .select('id, panel_code, panel_name, is_required')
        .eq('product_category_id', categoryId)
        .order('is_required', ascending: false)
        .order('panel_name');

    return panelRows
        .cast<Map<String, dynamic>>()
        .map(ProductionStageRejectionPanel.fromMap)
        .toList(growable: false);
  }

  Future<List<WarehouseLine>> fetchWarehouseLinesForStage({
    required String warehouseId,
    required String stage,
  }) async {
    final List<dynamic> stageRows = await _supabaseClient
        .from('production_stages')
        .select('id, code, name');

    final String normalizedStage = _normalizeProductionStageValue(stage);
    final Map<String, dynamic>? stageRow = stageRows
        .cast<Map<String, dynamic>>()
        .cast<Map<String, dynamic>?>()
        .firstWhere((Map<String, dynamic>? row) {
          if (row == null) {
            return false;
          }
          final String code = row['code'] as String? ?? '';
          final String name = row['name'] as String? ?? '';
          return _normalizeProductionStageValue(code) == normalizedStage ||
              _normalizeProductionStageValue(name) == normalizedStage;
        }, orElse: () => null);

    final String? stageId = stageRow?['id'] as String?;
    if (stageId == null) {
      return const <WarehouseLine>[];
    }

    final List<dynamic> response = await _supabaseClient
        .from('warehouse_lines')
        .select('id, warehouse_id, name, created_at, updated_at, created_by')
        .eq('warehouse_id', warehouseId)
        .or('production_stage_id.eq.$stageId,production_stage_id.is.null')
        .order('name');

    return response.cast<Map<String, dynamic>>().map((
      Map<String, dynamic> row,
    ) {
      return WarehouseLine(
        isDeleted: false,
        isSynced: true,
        syncAction: null,
        localUpdatedAt: DateTime.now(),
        lastSyncedAt: null,
        id: row['id'] as String,
        warehouseId: row['warehouse_id'] as String,
        name: row['name'] as String? ?? '',
        productionStageId: row['production_stage_id'] as String?,
        createdAt: _parseDateTime(row['created_at']),
        updatedAt: _parseDateTime(row['updated_at']),
        createdBy: row['created_by'] as String?,
      );
    }).toList();
  }

  Future<List<WarehouseLineRecord>> getWarehouseLines({
    required List<String> warehouseIds,
  }) async {
    if (warehouseIds.isEmpty) {
      return const <WarehouseLineRecord>[];
    }

    final List<String> normalizedWarehouseIds = warehouseIds
        .map((String id) => id.trim())
        .where((String id) => id.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (normalizedWarehouseIds.isEmpty) {
      return const <WarehouseLineRecord>[];
    }

    try {
      final List<dynamic> lineRows = await _supabaseClient
          .from('warehouse_lines')
          .select(
            'id, warehouse_id, name, created_at, updated_at, created_by, '
            'production_stage_id, production_stages(id, code, name)',
          )
          .inFilter('warehouse_id', normalizedWarehouseIds)
          .order('name');

      final List<String> lineIds = lineRows
          .cast<Map<String, dynamic>>()
          .map((Map<String, dynamic> row) => row['id'] as String?)
          .whereType<String>()
          .toList(growable: false);

      final List<dynamic> activeDetailRows = lineIds.isEmpty
          ? const <dynamic>[]
          : await _supabaseClient
                .from('production_order_details')
                .select('warehouse_line_id')
                .inFilter('warehouse_line_id', lineIds)
                .inFilter('stage_status', <String>[
                  'cutting',
                  'embroidering',
                  'sewing',
                  'qc',
                  'printing',
                  'packing',
                ]);

      final Set<String> activeLineIds = activeDetailRows
          .cast<Map<String, dynamic>>()
          .map(
            (Map<String, dynamic> row) => row['warehouse_line_id'] as String?,
          )
          .whereType<String>()
          .toSet();

      return lineRows
          .cast<Map<String, dynamic>>()
          .map((Map<String, dynamic> row) {
            final dynamic stageData = row['production_stages'];
            final Map<String, dynamic>? stage = stageData is List<dynamic>
                ? (stageData.isEmpty
                      ? null
                      : stageData.first as Map<String, dynamic>)
                : stageData as Map<String, dynamic>?;
            final String id = row['id'] as String? ?? '';

            return WarehouseLineRecord(
              id: id,
              warehouseId: row['warehouse_id'] as String? ?? '',
              name: row['name'] as String? ?? 'Warehouse Line',
              productionStageId: row['production_stage_id'] as String?,
              stageCode: stage?['code'] as String?,
              stageName: stage?['name'] as String?,
              createdAt:
                  _parseDateTime(row['created_at']) ??
                  DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
              updatedAt:
                  _parseDateTime(row['updated_at']) ??
                  DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
              createdBy: row['created_by'] as String?,
              isWorking: activeLineIds.contains(id),
            );
          })
          .toList(growable: false);
    } catch (error) {
      debugPrint(
        '[ProductionOrderRemoteDataSource] getWarehouseLines direct query failed '
        'for warehouseIds=$normalizedWarehouseIds error=$error',
      );
      rethrow;
    }
  }

  Future<List<ProductionStageQueueItem>> getStageQueue({
    required String warehouseId,
    required String stageCode,
  }) async {
    final List<ProductionOrderDetail> orders =
        await fetchProductionOrdersWithDetails(warehouseId: warehouseId);
    if (orders.isEmpty) {
      return const <ProductionStageQueueItem>[];
    }

    final List<String> detailIds = orders
        .expand((ProductionOrderDetail order) => order.lines)
        .map((ProductionOrderLineDetail line) => line.id)
        .toList(growable: false);
    final List<ProductionUnitItem> items = await fetchProductionItemsForDetails(
      detailIds: detailIds,
    );
    final Map<String, List<ProductionUnitItem>> itemsByDetailId =
        <String, List<ProductionUnitItem>>{};
    for (final ProductionUnitItem item in items) {
      itemsByDetailId
          .putIfAbsent(
            item.productionOrderDetailId,
            () => <ProductionUnitItem>[],
          )
          .add(item);
    }

    final String normalizedStage = _normalizeProductionStageValue(stageCode);
    final List<ProductionStageQueueItem> queue = <ProductionStageQueueItem>[];
    for (final ProductionOrderDetail order in orders) {
      for (final ProductionOrderLineDetail line in order.lines) {
        final String lineStage = _normalizeProductionStageValue(
          line.assignedStage ?? line.stageStatus,
        );
        if (lineStage != normalizedStage) {
          continue;
        }
        final List<ProductionUnitItem> lineItems =
            itemsByDetailId[line.id] ?? const <ProductionUnitItem>[];
        final List<ProductionUnitItem> activeStageItems = lineItems
            .where((ProductionUnitItem item) {
              return _normalizeProductionStageValue(
                        item.currentStageCode ?? '',
                      ) ==
                      normalizedStage &&
                  !_isRejectedQueueItemStatus(item.status);
            })
            .toList(growable: false);
        if (normalizedStage != 'cutting' && activeStageItems.isEmpty) {
          continue;
        }
        final String queueType =
            activeStageItems.any((ProductionUnitItem item) => item.isRedo)
            ? 'redo'
            : 'normal';
        final String? stageId = activeStageItems.isNotEmpty
            ? activeStageItems.first.currentStageId
            : null;
        queue.add(
          ProductionStageQueueItem(
            warehouseId: warehouseId,
            stageId: stageId,
            warehouseLineId: line.warehouseLineId,
            productionOrderDetailId: line.id,
            queueType: queueType,
            stageCode: normalizedStage,
          ),
        );
      }
    }
    return queue;
  }

  bool _isRejectedQueueItemStatus(String status) {
    return status.trim().toLowerCase() == 'rejected';
  }

  Future<void> assignProductionOrderDetailLine({
    required ProductionLineAssignmentPayload payload,
  }) {
    return assignWarehouseLineToDetail(
      detailId: payload.productionOrderDetailId,
      warehouseLineId: payload.warehouseLineId,
      stageCode: payload.stageCode,
      queueType: payload.queueType,
      stageStatus: payload.stageStatus,
      contextWarehouseId: payload.contextWarehouseId,
    );
  }

  String _normalizeProductionStageValue(String? value) {
    final String normalized = value?.trim().toLowerCase() ?? '';
    switch (normalized) {
      case 'qc':
      case 'qc alerts':
      case 'quality check':
      case 'quality_check':
      case 'quality control':
        return 'qc';
      case 'embro':
      case 'embroidery':
      case 'embroidering':
      case 'embroidered':
        return 'embroidery';
      default:
        return normalized;
    }
  }

  String _stageWorkspaceSummaryFunctionName(String stage) {
    return _normalizeProductionStageValue(stage) == 'cutting'
        ? 'production_get_cutting_workspace_summary'
        : 'production_get_stage_workspace_summary';
  }

  Future<bool> productionOrderNumberExists({
    required String warehouseId,
    required String poNumber,
    String? excludeOrderId,
  }) async {
    final String normalizedPoNumber = poNumber.trim();
    if (normalizedPoNumber.isEmpty) {
      return false;
    }

    final Map<String, dynamic> params = <String, dynamic>{
      'p_warehouse_id': warehouseId,
      'p_po_number': normalizedPoNumber,
      'p_exclude_order_id': excludeOrderId,
    };
    debugPrint(
      '[ProductionOrderCreate][Remote] RPC production_order_number_exists '
      'params=$params',
    );

    final dynamic response;
    try {
      response = await _supabaseClient.rpc(
        'production_order_number_exists',
        params: params,
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[ProductionOrderCreate][Remote] duplicate RPC failed '
        'po=$normalizedPoNumber error=$error\n$stackTrace',
      );
      rethrow;
    }

    if (response is bool) {
      debugPrint(
        '[ProductionOrderCreate][Remote] duplicate RPC success '
        'po=$normalizedPoNumber exists=$response',
      );
      return response;
    }

    throw StateError(
      'Unexpected response from production_order_number_exists.',
    );
  }

  Future<String> createProductionOrder({
    required ProductionOrderUpsertInput input,
  }) async {
    debugPrint(
      '[ProductionOrderCreate][Remote] RPC production_upsert_order '
      'warehouse=${input.warehouseId} po=${input.poNumber} lines=${input.lines.length}',
    );
    final Map<String, dynamic> response = await _rpcMap(
      'production_upsert_order',
      params: _buildOrderRpcParams(input),
    );

    _ensureRpcSuccess(response);
    final String? orderId = response['orderId'] as String?;
    if (orderId == null || orderId.trim().isEmpty) {
      throw StateError('Production order was saved but no order id was returned.');
    }
    debugPrint(
      '[ProductionOrderCreate][Remote] RPC production_upsert_order success '
      'po=${input.poNumber} orderId=$orderId',
    );
    return orderId;
  }

  Future<void> updateProductionOrder({
    required String orderId,
    required ProductionOrderUpsertInput input,
  }) async {
    debugPrint(
      '[ProductionOrderCreate][Remote] RPC production_upsert_order update '
      'orderId=$orderId warehouse=${input.warehouseId} po=${input.poNumber}',
    );
    final Map<String, dynamic> response = await _rpcMap(
      'production_upsert_order',
      params: _buildOrderRpcParams(input, orderId: orderId),
    );

    _ensureRpcSuccess(response);
  }

  Future<void> deleteProductionOrder({
    required String orderId,
    required String contextWarehouseId,
  }) async {
    final Map<String, dynamic> response = await _rpcMap(
      'production_delete_order',
      params: <String, dynamic>{
        'p_order_id': orderId,
        'p_context_warehouse_id': contextWarehouseId,
      },
    );

    _ensureRpcSuccess(response);
  }

  Future<void> assignOrderToStage({
    required String orderId,
    required String stage,
    required String contextWarehouseId,
  }) async {
    _logRpcCall('production_start_stage_lines', <String, dynamic>{
      'p_order_id': orderId,
      'p_stage': stage,
      'p_context_warehouse_id': contextWarehouseId,
    });
    final Map<String, dynamic> response = await _rpcMap(
      'production_start_stage_lines',
      params: <String, dynamic>{
        'p_order_id': orderId,
        'p_stage': stage,
        'p_context_warehouse_id': contextWarehouseId,
      },
    );

    _logRpcSuccess('production_start_stage_lines', response);
    _ensureRpcSuccess(response);
  }

  Future<void> assignOrderLinesToStage({
    required String orderId,
    required String stage,
    required List<String> lineIds,
    required String contextWarehouseId,
  }) async {
    if (lineIds.isEmpty) {
      return;
    }

    _logRpcCall('production_start_stage_lines', <String, dynamic>{
      'p_order_id': orderId,
      'p_stage': stage,
      'p_line_ids': lineIds,
      'p_context_warehouse_id': contextWarehouseId,
    });
    final Map<String, dynamic> response = await _rpcMap(
      'production_start_stage_lines',
      params: <String, dynamic>{
        'p_order_id': orderId,
        'p_stage': stage,
        'p_line_ids': lineIds,
        'p_context_warehouse_id': contextWarehouseId,
      },
    );

    _logRpcSuccess('production_start_stage_lines', response);
    _ensureRpcSuccess(response);
  }

  Future<void> completeOrderStage({
    required String orderId,
    required String stage,
  }) async {
    final List<dynamic> lineResponse = await _supabaseClient.rpc(
      'production_get_order_details',
      params: <String, dynamic>{
        'p_order_ids': <String>[orderId],
      },
    );

    final List<String> lineIds = lineResponse
        .cast<Map<String, dynamic>>()
        .where(
          (Map<String, dynamic> row) =>
              (row['assignedStage'] as String?) == stage,
        )
        .map((Map<String, dynamic> row) => row['id'] as String)
        .toList();

    await _completeProductionStageDetails(lineIds: lineIds, stage: stage);
  }

  Future<void> completeOrderLinesStage({
    required String orderId,
    required String stage,
    required List<String> lineIds,
    int? completedQuantity,
    List<String>? productionItemIds,
    String? nextWarehouseLineId,
    String queueType = 'normal',
  }) async {
    if (lineIds.isEmpty) {
      return;
    }

    await _completeProductionStageDetails(
      lineIds: lineIds,
      stage: stage,
      completedQuantity: completedQuantity,
      productionItemIds: productionItemIds,
      nextWarehouseLineId: nextWarehouseLineId,
      queueType: queueType,
    );
  }

  Future<void> assignWarehouseLineToDetail({
    required String detailId,
    required String warehouseLineId,
    required String stageCode,
    required String queueType,
    required String stageStatus,
    required String contextWarehouseId,
  }) async {
    final Map<String, dynamic> response = await _rpcMap(
      'production_assign_order_detail_line',
      params: <String, dynamic>{
        'p_production_order_detail_id': detailId,
        'p_warehouse_line_id': warehouseLineId,
        'p_stage_code': stageCode,
        'p_queue_type': queueType,
        'p_stage_status': stageStatus,
      },
    );

    _ensureRpcSuccess(response);
  }

  Future<String> startCuttingDetails({
    required List<String> productionOrderDetailIds,
    required String warehouseLineId,
    required String stageCode,
    required num cpiNumber,
  }) async {
    final Map<String, dynamic> params = <String, dynamic>{
      'p_production_order_detail_ids': productionOrderDetailIds,
      'p_warehouse_line_id': warehouseLineId,
      'p_stage_code': stageCode,
      'p_cpi_number': cpiNumber,
    };
    _logRpcCall('production_start_cutting_details_detail_only', params);
    final Map<String, dynamic> response = await _rpcMap(
      'production_start_cutting_details_detail_only',
      params: params,
    );
    _logRpcSuccess('production_start_cutting_details_detail_only', response);
    _ensureRpcSuccess(response);
    return response['message'] as String? ??
        'Cutting detail started successfully.';
  }

  Future<List<ProductionCuttingJob>> fetchCuttingJobs({
    required String warehouseId,
  }) async {
    final List<Map<String, dynamic>> rows;
    try {
      final List<dynamic> response = await _supabaseClient
          .from('warehouse_line_jobs')
          .select('''
            id,
            warehouse_id,
            warehouse_line_id,
            production_order_id,
            production_order_detail_id,
            stage_code,
            stage_name,
            stage_status,
            quantity,
            started_at,
            completed_at,
            status,
            warehouse_lines(name),
            production_orders(po_number, customer_name, due_date),
            production_order_details(
              line_number,
              requested_quantity,
              is_closed_short,
              product_variants(
                sku,
                unit,
                fabric_types(
                  fabrics(name),
                  colors(name)
                ),
                sizes(prefix),
                products(product_name, product_code)
              )
            )
          ''')
          .eq('warehouse_id', warehouseId)
          .order('started_at', ascending: false);
      rows = response.cast<Map<String, dynamic>>();
    } catch (error) {
      _logRpcFailure('warehouse_line_jobs.select', <String, dynamic>{
        'warehouse_id': warehouseId,
      }, error);
      throw StateError('Cutting job history is not available.');
    }

    final List<Map<String, dynamic>> cuttingRows = rows
        .where(_isCuttingJobRow)
        .toList(growable: false);
    if (cuttingRows.isEmpty) {
      return const <ProductionCuttingJob>[];
    }

    final List<String> detailIds = cuttingRows
        .map(
          (Map<String, dynamic> row) =>
              row['production_order_detail_id'] as String? ?? '',
        )
        .where((String id) => id.isNotEmpty)
        .toSet()
        .toList();
    final Map<String, int> generatedCounts = await _fetchGeneratedItemCounts(
      detailIds: detailIds,
    );

    final List<String> jobIds = cuttingRows
        .map((Map<String, dynamic> row) => row['id'] as String? ?? '')
        .where((String id) => id.isNotEmpty)
        .toList();
    final Map<String, _CuttingRollSummary> rollSummaries =
        await _fetchCuttingRollSummaries(jobIds: jobIds);

    return cuttingRows
        .map((Map<String, dynamic> row) {
          final String detailId =
              row['production_order_detail_id'] as String? ?? '';
          final String jobId = row['id'] as String? ?? '';
          final _CuttingRollSummary? rollSummary = rollSummaries[jobId];
          return ProductionCuttingJob.fromMap(
            row,
            generatedItemCount: generatedCounts[detailId] ?? 0,
            rollCount: rollSummary?.rollCount ?? 0,
            cpiNumber: rollSummary?.cpiNumber,
          );
        })
        .where((ProductionCuttingJob job) => job.shouldShowInCuttingJobs)
        .toList(growable: false);
  }

  Future<String> completeCuttingItem({
    required String productionOrderDetailId,
    required int completedQuantity,
  }) async {
    final Map<String, dynamic> response = await _rpcMap(
      'production_complete_cutting_item',
      params: <String, dynamic>{
        'p_production_order_detail_id': productionOrderDetailId,
        'p_completed_quantity': completedQuantity,
      },
    );
    _ensureRpcSuccess(response);
    return _rpcMessage(response, 'Cutting job updated.');
  }

  Future<List<String>> syncOfflineProductionRowsChunk({
    required String tableName,
    required List<Map<String, dynamic>> rows,
    required String warehouseId,
    required String requestId,
    required int chunkIndex,
  }) async {
    if (rows.isEmpty) {
      return const <String>[];
    }
    final Map<String, dynamic> debugPayload = <String, dynamic>{
      'table': tableName,
      'warehouseId': warehouseId,
      'requestId': requestId,
      'chunkIndex': chunkIndex,
      'rowCount': rows.length,
    };
    debugPrint(
      '[ProductionOrderRemoteDataSource] Direct upsert rows $debugPayload',
    );
    final List<Map<String, dynamic>> tombstoneRows = rows
        .where((Map<String, dynamic> row) => row['is_deleted'] == true)
        .toList(growable: false);
    final List<Map<String, dynamic>> upsertRows = rows
        .where((Map<String, dynamic> row) => row['is_deleted'] != true)
        .map(_withoutDeleteMarker)
        .toList(growable: false);

    if (tableName == 'production_items' && tombstoneRows.isNotEmpty) {
      final List<String> productionItemIds = tombstoneRows
          .map((Map<String, dynamic> row) => row['id'] as String?)
          .whereType<String>()
          .where((String id) => id.trim().isNotEmpty)
          .toList(growable: false);
      if (productionItemIds.isNotEmpty) {
        await _supabaseClient
            .from('production_item_stage_events')
            .delete()
            .inFilter('production_item_id', productionItemIds);
        await _supabaseClient
            .from('production_items')
            .delete()
            .inFilter('id', productionItemIds);
      }
    } else if (tableName == 'production_item_stage_events' &&
        tombstoneRows.isNotEmpty) {
      final List<String> eventIds = tombstoneRows
          .map((Map<String, dynamic> row) => row['id'] as String?)
          .whereType<String>()
          .where((String id) => id.trim().isNotEmpty)
          .toList(growable: false);
      if (eventIds.isNotEmpty) {
        await _supabaseClient
            .from('production_item_stage_events')
            .delete()
            .inFilter('id', eventIds);
      }
    } else if (tableName == 'warehouse_open_bins' && tombstoneRows.isNotEmpty) {
      final List<String> binIds = tombstoneRows
          .map((Map<String, dynamic> row) => row['id'] as String?)
          .whereType<String>()
          .where((String id) => id.trim().isNotEmpty)
          .toList(growable: false);
      if (binIds.isNotEmpty) {
        await _supabaseClient
            .from('warehouse_open_bins')
            .delete()
            .inFilter('id', binIds);
      }
    }

    if (upsertRows.isNotEmpty) {
      await _supabaseClient
          .from(tableName)
          .upsert(upsertRows, onConflict: 'id');
    }
    return rows
        .map((Map<String, dynamic> row) => row['id'] as String?)
        .whereType<String>()
        .where((String id) => id.trim().isNotEmpty)
        .toList(growable: false);
  }

  Map<String, dynamic> _withoutDeleteMarker(Map<String, dynamic> row) {
    final Map<String, dynamic> sanitized = Map<String, dynamic>.from(row);
    sanitized.remove('is_deleted');
    return sanitized;
  }

  Future<String> closeCuttingJobShort({
    required String productionOrderDetailId,
  }) async {
    final Map<String, dynamic> response = await _invokeFirstSuccessfulRpcMap(
      'production_close_cutting_job',
      candidateParams: <Map<String, dynamic>>[
        <String, dynamic>{'productionOrderDetailId': productionOrderDetailId},
        <String, dynamic>{
          'production_order_detail_id': productionOrderDetailId,
        },
        <String, dynamic>{
          'p_production_order_detail_id': productionOrderDetailId,
        },
      ],
    );
    _ensureRpcSuccess(response);
    return _rpcMessage(response, 'Cutting job closed short.');
  }

  Future<List<ProductionRejectedItem>> fetchRejectedItems({
    required String warehouseId,
  }) async {
    final dynamic response = await _supabaseClient.rpc(
      'production_get_rejected_items',
      params: <String, dynamic>{'p_warehouse_id': warehouseId},
    );
    return _mapList(
      response,
    ).map(ProductionRejectedItem.fromMap).toList(growable: false);
  }

  Future<String> resizeRejectedItem({
    required String productionItemId,
    required String targetProductVariantId,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) async {
    final Map<String, dynamic> response = await _rpcMap(
      'production_resize_rejected_item',
      params: <String, dynamic>{
        'p_production_item_id': productionItemId,
        'p_target_product_variant_id': targetProductVariantId,
        'p_return_stage_id': returnStageId,
        'p_required_stage_ids': requiredStageIds,
      },
    );
    _ensureRpcSuccess(response);
    return _rpcMessage(response, 'Rejected item resized.');
  }

  Future<String> recutRejectedItem({
    required String productionItemId,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) async {
    final Map<String, dynamic> response = await _rpcMap(
      'production_recut_rejected_item',
      params: <String, dynamic>{
        'p_production_item_id': productionItemId,
        'p_return_stage_id': returnStageId,
        'p_required_stage_ids': requiredStageIds,
      },
    );
    _ensureRpcSuccess(response);
    return _rpcMessage(response, 'Rejected item returned for recut.');
  }

  Future<String> combineRejectedItems({
    required String primaryProductionItemId,
    required String donorProductionItemId,
    required List<String> donorPanelKeys,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) async {
    final Map<String, dynamic> response = await _rpcMap(
      'production_combine_rejected_items',
      params: <String, dynamic>{
        'p_primary_production_item_id': primaryProductionItemId,
        'p_donor_production_item_id': donorProductionItemId,
        'p_donor_panel_keys': donorPanelKeys,
        'p_return_stage_id': returnStageId,
        'p_required_stage_ids': requiredStageIds,
      },
    );
    _ensureRpcSuccess(response);
    return _rpcMessage(response, 'Rejected items combined.');
  }

  Future<String> scrapRejectedItem({
    required String productionItemId,
    required String reason,
  }) async {
    final Map<String, dynamic> response = await _rpcMap(
      'production_scrap_rejected_item',
      params: <String, dynamic>{
        'p_production_item_id': productionItemId,
        'p_reason': reason,
      },
    );
    _ensureRpcSuccess(response);
    return _rpcMessage(response, 'Rejected item scrapped.');
  }

  bool _isCuttingJobRow(Map<String, dynamic> row) {
    final String stageCode = row['stage_code']?.toString().toLowerCase() ?? '';
    final String stageName = row['stage_name']?.toString().toLowerCase() ?? '';
    final String stageStatus =
        row['stage_status']?.toString().toLowerCase() ?? '';
    return stageCode.contains('cutting') ||
        stageName.contains('cutting') ||
        stageStatus == 'cutting' ||
        stageStatus == 'cutted';
  }

  Future<Map<String, int>> _fetchGeneratedItemCounts({
    required List<String> detailIds,
  }) async {
    if (detailIds.isEmpty) {
      return const <String, int>{};
    }

    try {
      final List<dynamic> response = await _supabaseClient
          .from('production_items')
          .select('production_order_detail_id')
          .inFilter('production_order_detail_id', detailIds);
      final Map<String, int> counts = <String, int>{};
      for (final Map<String, dynamic> row
          in response.cast<Map<String, dynamic>>()) {
        final String detailId =
            row['production_order_detail_id'] as String? ?? '';
        if (detailId.isNotEmpty) {
          counts[detailId] = (counts[detailId] ?? 0) + 1;
        }
      }
      return counts;
    } catch (error) {
      _logRpcFailure('production_items.count_by_detail', <String, dynamic>{
        'detail_ids': detailIds,
      }, error);
      return const <String, int>{};
    }
  }

  Future<Map<String, _CuttingRollSummary>> _fetchCuttingRollSummaries({
    required List<String> jobIds,
  }) async {
    if (jobIds.isEmpty) {
      return const <String, _CuttingRollSummary>{};
    }

    try {
      final List<dynamic> response = await _supabaseClient
          .from('cutting_fabric_allocations')
          .select(
            'warehouse_line_job_id, fabric_roll_id, fabric_rolls(cpi_number)',
          )
          .inFilter('warehouse_line_job_id', jobIds);
      final Map<String, Set<String>> rollIdsByJob = <String, Set<String>>{};
      final Map<String, num?> cpiByJob = <String, num?>{};

      for (final Map<String, dynamic> row
          in response.cast<Map<String, dynamic>>()) {
        final String jobId = row['warehouse_line_job_id'] as String? ?? '';
        if (jobId.isEmpty) {
          continue;
        }
        final String rollId = row['fabric_roll_id'] as String? ?? '';
        if (rollId.isNotEmpty) {
          rollIdsByJob.putIfAbsent(jobId, () => <String>{}).add(rollId);
        }
        final dynamic rollRelation = row['fabric_rolls'];
        final Map<String, dynamic> roll = rollRelation is Map<String, dynamic>
            ? rollRelation
            : rollRelation is List<dynamic> && rollRelation.isNotEmpty
            ? rollRelation.first as Map<String, dynamic>
            : <String, dynamic>{};
        cpiByJob[jobId] ??= roll['cpi_number'] as num?;
      }

      return <String, _CuttingRollSummary>{
        for (final String jobId in jobIds)
          jobId: _CuttingRollSummary(
            rollCount: rollIdsByJob[jobId]?.length ?? 0,
            cpiNumber: cpiByJob[jobId],
          ),
      };
    } catch (error) {
      _logRpcFailure('cutting_fabric_allocations.select', <String, dynamic>{
        'job_ids': jobIds,
      }, error);
      return const <String, _CuttingRollSummary>{};
    }
  }

  Future<void> holdProductionItem({
    required ProductionUnitItem item,
    required String reason,
  }) async {
    final String itemIdentifier = item.serialCode?.trim().isNotEmpty ?? false
        ? item.serialCode!.trim()
        : item.id;
    final Map<String, dynamic> response = await _invokeFirstSuccessfulRpcMap(
      'production_hold_item',
      candidateParams: <Map<String, dynamic>>[
        <String, dynamic>{
          'p_hold_reason': reason,
          'p_item_identifier': itemIdentifier,
          'p_production_order_detail_id': item.productionOrderDetailId,
        },
        <String, dynamic>{'p_item_id': item.id, 'p_hold_reason': reason},
        <String, dynamic>{
          'p_production_unit_item_id': item.id,
          'p_hold_reason': reason,
        },
        <String, dynamic>{'p_unit_item_id': item.id, 'p_hold_reason': reason},
        <String, dynamic>{'p_item_id': item.id, 'p_reason': reason},
        <String, dynamic>{
          'p_production_unit_item_id': item.id,
          'p_reason': reason,
        },
        <String, dynamic>{'p_unit_item_id': item.id, 'p_reason': reason},
      ],
    );

    _ensureRpcSuccess(response);
  }

  Future<void> sendProductionItemToStain({
    required ProductionUnitItem item,
    required String reason,
  }) async {
    final String itemIdentifier = item.serialCode?.trim().isNotEmpty ?? false
        ? item.serialCode!.trim()
        : item.id;
    final Map<String, dynamic> response = await _invokeFirstSuccessfulRpcMap(
      'production_send_item_to_stain',
      candidateParams: <Map<String, dynamic>>[
        <String, dynamic>{
          'p_reason': reason,
          'p_item_identifier': itemIdentifier,
          'p_production_order_detail_id': item.productionOrderDetailId,
        },
        <String, dynamic>{
          'p_stain_reason': reason,
          'p_item_identifier': itemIdentifier,
          'p_production_order_detail_id': item.productionOrderDetailId,
        },
        <String, dynamic>{'p_item_id': item.id, 'p_stain_reason': reason},
        <String, dynamic>{
          'p_production_unit_item_id': item.id,
          'p_stain_reason': reason,
        },
        <String, dynamic>{'p_unit_item_id': item.id, 'p_stain_reason': reason},
        <String, dynamic>{'p_item_id': item.id, 'p_reason': reason},
        <String, dynamic>{
          'p_production_unit_item_id': item.id,
          'p_reason': reason,
        },
        <String, dynamic>{'p_unit_item_id': item.id, 'p_reason': reason},
      ],
    );

    _ensureRpcSuccess(response);
  }

  Future<void> inspectProductionQcItem({
    required ProductionUnitItem item,
    required String resolution,
    String? returnStageId,
  }) async {
    final Map<String, dynamic> params = <String, dynamic>{
      'p_production_order_detail_id': item.productionOrderDetailId,
      'p_item_identifier': item.id,
      'p_resolution': resolution,
      if (returnStageId != null && returnStageId.trim().isNotEmpty)
        'p_return_stage_id': returnStageId.trim(),
    };
    _logRpcCall('production_inspect_qc_item', params);
    final Map<String, dynamic> response = await _rpcMap(
      'production_inspect_qc_item',
      params: params,
    );
    _logRpcSuccess('production_inspect_qc_item', response);
    _ensureRpcSuccess(response);
  }

  Future<void> completeRedoProductionItem({
    required ProductionUnitItem item,
  }) async {
    final Map<String, dynamic> params = <String, dynamic>{
      'p_production_item_id': item.id,
    };
    _logRpcCall('production_complete_redo_item', params);
    final Map<String, dynamic> response = await _rpcMap(
      'production_complete_redo_item',
      params: params,
    );
    _logRpcSuccess('production_complete_redo_item', response);
    _ensureRpcSuccess(response);
  }

  Future<String> rejectProductionStageItem({
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String reason,
    required List<RejectedPanelDraft> rejectedPanels,
  }) async {
    final Map<String, dynamic> params = <String, dynamic>{
      'p_production_order_detail_id': productionOrderDetailId,
      'p_item_identifier': itemIdentifier,
      'p_reason': reason.trim(),
      'p_rejected_panels': rejectedPanels
          .map((RejectedPanelDraft panel) => panel.toRpcJson())
          .toList(growable: false),
    };
    _logRpcCall('production_reject_stage_item', params);
    final Map<String, dynamic> response = await _rpcMap(
      'production_reject_stage_item',
      params: params,
    );
    _logRpcSuccess('production_reject_stage_item', response);
    _ensureRpcSuccess(response);
    return _rpcMessage(response, 'Item was moved to rejected review.');
  }

  Future<void> passRemainingQcStage({
    required String productionOrderDetailId,
  }) async {
    final Map<String, dynamic> params = <String, dynamic>{
      'p_production_order_detail_id': productionOrderDetailId,
    };
    _logRpcCall('production_pass_remaining_qc_stage', params);
    final Map<String, dynamic> response = await _rpcMap(
      'production_pass_remaining_qc_stage',
      params: params,
    );
    _logRpcSuccess('production_pass_remaining_qc_stage', response);
    _ensureRpcSuccess(response);
  }

  Future<void> resolveHeldItem({
    required String productionItemId,
    required String resolution,
    String? reason,
  }) async {
    final Map<String, dynamic> params = <String, dynamic>{
      'p_production_item_id': productionItemId,
      'p_resolution': resolution,
      if (reason != null && reason.trim().isNotEmpty) 'p_reason': reason.trim(),
    };
    _logRpcCall('production_resolve_held_item', params);
    final Map<String, dynamic> response = await _rpcMap(
      'production_resolve_held_item',
      params: params,
    );
    _logRpcSuccess('production_resolve_held_item', response);
    _ensureRpcSuccess(response);
  }

  Future<void> packProductionItemIntoOpenBin({
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String openBinId,
  }) async {
    final Map<String, dynamic> params = <String, dynamic>{
      'p_production_order_detail_id': productionOrderDetailId,
      'p_item_identifier': itemIdentifier,
      'p_open_bin_id': openBinId,
    };
    _logRpcCall('production_pack_item_into_open_bin', params);
    final Map<String, dynamic> response = await _rpcMap(
      'production_pack_item_into_open_bin',
      params: params,
    );
    _logRpcSuccess('production_pack_item_into_open_bin', response);
    _ensureRpcSuccess(response);
  }

  Future<ProductionPackingTempBinSummary> stagePackingItemInTempBin({
    required String productionOrderDetailId,
    required String itemIdentifier,
  }) async {
    final Map<String, dynamic> params = <String, dynamic>{
      'p_production_order_detail_id': productionOrderDetailId,
      'p_item_identifier': itemIdentifier,
    };
    _logRpcCall('production_stage_item_in_packing_temp_bin', params);
    final Map<String, dynamic> response = await _rpcMap(
      'production_stage_item_in_packing_temp_bin',
      params: params,
    );
    _logRpcSuccess('production_stage_item_in_packing_temp_bin', response);
    _ensureRpcSuccess(response);
    final Map<String, dynamic> data =
        response['data'] as Map<String, dynamic>? ?? <String, dynamic>{};
    return ProductionPackingTempBinSummary.fromMap(data);
  }

  Future<ProductionPackingTempBinSummary?> getActivePackingTempBin({
    required String productionOrderDetailId,
  }) async {
    final Map<String, dynamic> params = <String, dynamic>{
      'p_production_order_detail_id': productionOrderDetailId,
    };
    _logRpcCall('production_get_active_packing_temp_bin', params);
    final Map<String, dynamic> response = await _rpcMap(
      'production_get_active_packing_temp_bin',
      params: params,
    );
    _logRpcSuccess('production_get_active_packing_temp_bin', response);
    final bool success = response['success'] as bool? ?? true;
    if (!success) {
      _ensureRpcSuccess(response);
    }
    final Map<String, dynamic>? data =
        response['data'] as Map<String, dynamic>?;
    if (data == null || data.isEmpty) {
      return null;
    }
    return ProductionPackingTempBinSummary.fromMap(data);
  }

  Future<List<ProductionPackingTempBinItemRecord>> getPackingTempBinItems({
    required String warehouseId,
  }) async {
    final List<dynamic> response = await _supabaseClient.rpc(
      'production_get_packing_temp_bin_items',
      params: <String, dynamic>{'p_warehouse_id': warehouseId},
    );

    return response
        .cast<Map<String, dynamic>>()
        .map(ProductionPackingTempBinItemRecord.fromMap)
        .toList(growable: false);
  }

  Future<String> transferPackingTempBinToOpenBin({
    required String tempBinId,
    required String openBinId,
  }) async {
    final Map<String, dynamic> params = <String, dynamic>{
      'p_temp_bin_id': tempBinId,
      'p_open_bin_id': openBinId,
    };
    _logRpcCall('production_transfer_packing_temp_bin_to_open_bin', params);
    final Map<String, dynamic> response = await _rpcMap(
      'production_transfer_packing_temp_bin_to_open_bin',
      params: params,
    );
    _logRpcSuccess(
      'production_transfer_packing_temp_bin_to_open_bin',
      response,
    );
    _ensureRpcSuccess(response);
    return response['message'] as String? ?? 'Temp bin moved to open bin.';
  }

  Future<List<ProductionItemTimelineEvent>> fetchProductionItemTimeline({
    required String productionItemId,
  }) async {
    final dynamic response = await _supabaseClient.rpc(
      'production_get_item_timeline',
      params: <String, dynamic>{'p_production_item_id': productionItemId},
    );

    final List<dynamic> rows = switch (response) {
      List<dynamic> list => list,
      Map<String, dynamic> map =>
        (map['records'] as List<dynamic>?) ??
            (map['events'] as List<dynamic>?) ??
            const <dynamic>[],
      _ => const <dynamic>[],
    };

    return rows
        .cast<Map<String, dynamic>>()
        .map(
          (Map<String, dynamic> row) => ProductionItemTimelineEvent(
            id: row['id'] as String? ?? '',
            fromStageCode: row['from_stage_code'] as String?,
            fromStageName: row['from_stage_name'] as String?,
            toStageCode: row['to_stage_code'] as String?,
            toStageName: row['to_stage_name'] as String?,
            eventType: row['event_type'] as String? ?? '',
            eventResult: row['event_result'] as String?,
            reason: row['reason'] as String?,
            createdAt: row['created_at'] == null
                ? null
                : DateTime.tryParse(row['created_at'].toString()),
          ),
        )
        .toList(growable: false);
  }

  Future<String?> fetchAssignedWarehouseLineIdForDetail({
    required String detailId,
  }) async {
    final Map<String, dynamic>? response = await _supabaseClient
        .from('production_order_details')
        .select('warehouse_line_id')
        .eq('id', detailId)
        .maybeSingle();
    return response?['warehouse_line_id'] as String?;
  }

  Future<void> releaseWarehouseLineFromDetail({
    required String detailId,
    required String warehouseLineId,
    required String contextWarehouseId,
  }) async {
    final Map<String, dynamic> response = await _invokeFirstSuccessfulRpcMap(
      'production_release_warehouse_line',
      candidateParams: <Map<String, dynamic>>[
        <String, dynamic>{
          'p_production_order_detail_id': detailId,
          'p_warehouse_line_id': warehouseLineId,
          'p_context_warehouse_id': contextWarehouseId,
        },
        <String, dynamic>{
          'p_detail_id': detailId,
          'p_warehouse_line_id': warehouseLineId,
          'p_warehouse_id': contextWarehouseId,
        },
      ],
    );
    _ensureRpcSuccess(response);
  }

  Future<void> returnProductionItemFromStain({
    required String productionItemId,
  }) async {
    final Map<String, dynamic> response = await _rpcMap(
      'production_return_item_from_stain',
      params: <String, dynamic>{'p_production_item_id': productionItemId},
    );
    _ensureRpcSuccess(response);
  }

  Future<void> rejectProductionItemFromStain({
    required String productionItemId,
    String? reason,
  }) async {
    final Map<String, dynamic> response = await _rpcMap(
      'production_reject_item_from_stain',
      params: <String, dynamic>{
        'p_production_item_id': productionItemId,
        if (reason != null && reason.trim().isNotEmpty) 'p_reason': reason.trim(),
      },
    );
    _ensureRpcSuccess(response);
  }

  Map<String, dynamic> _buildOrderRpcParams(
    ProductionOrderUpsertInput input, {
    String? orderId,
  }) {
    return <String, dynamic>{
      'p_order_id': orderId,
      'p_context_warehouse_id': input.warehouseId,
      'p_warehouse_id': input.warehouseId,
      'p_po_number': input.poNumber.trim(),
      'p_customer_reference': _nullableValue(input.customerReference),
      'p_customer_name': input.customerName.trim(),
      'p_priority': input.priority,
      'p_status': input.status,
      'p_due_date':
          '${input.dueDate.year.toString().padLeft(4, '0')}-'
          '${input.dueDate.month.toString().padLeft(2, '0')}-'
          '${input.dueDate.day.toString().padLeft(2, '0')}',
      'p_notes': _nullableValue(input.notes),
      'p_lines': input.lines
          .asMap()
          .entries
          .map(
            (MapEntry<int, ProductionOrderLineUpsertInput> entry) =>
                <String, dynamic>{
                  'lineNumber': entry.key + 1,
                  'productVariantId': entry.value.productVariantId,
                  'quantity': entry.value.quantity,
                  'notes': _nullableValue(entry.value.notes),
                },
          )
          .toList(),
    };
  }

  String? _nullableValue(String? value) {
    final String trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  String _extractWarehouseId(Map<String, dynamic> row) {
    final dynamic camel = row['warehouseId'];
    if (camel is String && camel.trim().isNotEmpty) {
      return camel.trim();
    }
    final dynamic snake = row['warehouse_id'];
    if (snake is String && snake.trim().isNotEmpty) {
      return snake.trim();
    }
    return '';
  }

  String _readRpcString(
    Map<String, dynamic> row,
    List<String> keys, {
    String fallback = '',
  }) {
    final String? value = _readRpcNullableString(row, keys);
    return value ?? fallback;
  }

  String? _readRpcNullableString(Map<String, dynamic> row, List<String> keys) {
    for (final String key in keys) {
      final dynamic value = row[key];
      if (value is String) {
        final String trimmed = value.trim();
        if (trimmed.isNotEmpty) {
          return trimmed;
        }
      }
    }
    return null;
  }

  int _readRpcInt(Map<String, dynamic> row, List<String> keys) {
    for (final String key in keys) {
      final dynamic value = row[key];
      if (value is int) {
        return value;
      }
      if (value is num) {
        return value.toInt();
      }
      if (value is String) {
        final int? parsed = int.tryParse(value);
        if (parsed != null) {
          return parsed;
        }
      }
    }
    return 0;
  }

  bool _readRpcBool(Map<String, dynamic> row, List<String> keys) {
    for (final String key in keys) {
      final dynamic value = row[key];
      if (value is bool) {
        return value;
      }
      if (value is num) {
        return value != 0;
      }
      if (value is String) {
        final String normalized = value.trim().toLowerCase();
        if (normalized == 'true' || normalized == 't' || normalized == '1') {
          return true;
        }
        if (normalized == 'false' || normalized == 'f' || normalized == '0') {
          return false;
        }
      }
    }
    return false;
  }

  DateTime? _parseDateTime(dynamic value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value);
    }

    return value is DateTime ? value : null;
  }

  ProductionOrderLineDetail _productionOrderLineDetailFromRpc(
    Map<String, dynamic> row,
  ) {
    return ProductionOrderLineDetail.fromMap(<String, dynamic>{
      'id': row['id'],
      'line_number': row['lineNumber'],
      'product_variant_id': row['variantId'],
      'warehouse_id': row['warehouseId'] ?? row['warehouse_id'],
      'production_stage_id':
          row['productionStageId'] ??
          row['production_stage_id'] ??
          row['stageId'] ??
          row['stage_id'],
      'fabric_id': row['fabricId'] ?? row['fabric_id'],
      'fabric_name': row['fabricName'] ?? row['fabric_name'],
      'warehouse_line_id': row['warehouseLineId'],
      'assigned_stage': row['assignedStage'],
      'stage_status': row['stageStatus'],
      'next_stage_assigned_line_id': row['nextStageAssignedLineId'],
      'next_stage_assigned_line_name': row['nextStageAssignedLineName'],
      'next_stage_assigned_quantity': row['nextStageAssignedQuantity'],
      'next_stage_name': row['nextStageName'],
      'quantity': row['quantity'],
      'requested_quantity': row['requestedQuantity'] ?? row['quantity'],
      'actual_quantity': row['actualQuantity'],
      'packed_quantity': row['packedQuantity'] ?? row['actualQuantity'],
      'generated_item_count': row['generatedItemCount'],
      'held_quantity': row['heldQuantity'],
      'total_quantity': row['totalQuantity'] ?? row['quantity'],
      'notes': row['notes'],
      'product_variants': <String, dynamic>{
        'id': row['variantId'],
        'sku': row['sku'],
        'color': row['color'],
        'size': row['size'],
        'unit': row['unit'],
        'products': <String, dynamic>{
          'product_code': row['productCode'],
          'product_name': row['productName'],
        },
      },
    });
  }

  Future<Map<String, dynamic>> _rpcMap(
    String functionName, {
    Map<String, dynamic>? params,
  }) async {
    try {
      final dynamic response = await _supabaseClient.rpc(
        functionName,
        params: params,
      );
      if (response is Map<String, dynamic>) {
        return response;
      }

      throw StateError('Unexpected response from $functionName.');
    } catch (error) {
      _logRpcFailure(functionName, params, error);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _invokeFirstSuccessfulRpcMap(
    String functionName, {
    required List<Map<String, dynamic>> candidateParams,
  }) async {
    Object? lastError;

    for (final Map<String, dynamic> params in candidateParams) {
      try {
        return await _rpcMap(functionName, params: params);
      } catch (error) {
        lastError = error;
      }
    }

    throw StateError(
      'Unable to call $functionName with the supported parameter shapes.'
      '${lastError == null ? '' : ' Last error: $lastError'}',
    );
  }

  Future<void> _completeProductionStageDetails({
    required List<String> lineIds,
    required String stage,
    String queueType = 'normal',
    int? completedQuantity,
    List<String>? productionItemIds,
    String? nextWarehouseLineId,
  }) async {
    final String normalizedStage = _normalizeProductionStageValue(stage);
    final bool shouldClearWarehouseLine =
        normalizedStage == 'embroidery' || normalizedStage == 'sewing';
    final String? normalizedNextWarehouseLineId =
        nextWarehouseLineId?.trim().isEmpty ?? true
        ? null
        : nextWarehouseLineId!.trim();
    for (final String lineId in lineIds) {
      final Map<String, dynamic> params = <String, dynamic>{
        'p_production_order_detail_id': lineId,
        'p_queue_type': queueType,
      };
      if (completedQuantity != null) {
        params['p_completed_quantity'] = completedQuantity;
      }
      if (productionItemIds != null && productionItemIds.isNotEmpty) {
        params['p_production_item_ids'] = productionItemIds;
      }
      if (normalizedNextWarehouseLineId != null) {
        params['p_next_warehouse_line_id'] = normalizedNextWarehouseLineId;
      } else if (shouldClearWarehouseLine) {
        params['p_next_warehouse_line_id'] = null;
      }
      _logRpcCall('production_complete_stage', params);
      final Map<String, dynamic> response = await _rpcMap(
        'production_complete_stage',
        params: params,
      );
      _logRpcSuccess('production_complete_stage', response);
      _ensureRpcSuccess(response);
    }
  }

  void _ensureRpcSuccess(Map<String, dynamic> response) {
    final bool isSuccess = response['success'] as bool? ?? false;
    if (isSuccess) {
      return;
    }

    final String message =
        response['message'] as String? ?? 'Supabase action failed.';
    throw StateError(message);
  }

  String _rpcMessage(Map<String, dynamic> response, String fallback) {
    return response['message'] as String? ?? fallback;
  }

  List<Map<String, dynamic>> _mapList(dynamic response) {
    if (response is List<dynamic>) {
      return response.cast<Map<String, dynamic>>();
    }
    if (response is Map<String, dynamic>) {
      final dynamic records = response['records'] ?? response['data'];
      if (records is List<dynamic>) {
        return records.cast<Map<String, dynamic>>();
      }
    }
    return const <Map<String, dynamic>>[];
  }

  void _logRpcCall(String functionName, Map<String, dynamic> params) {
    debugPrint(
      '[ProductionOrderRemoteDataSource] RPC call: $functionName params=$params',
    );
  }

  void _logRpcSuccess(String functionName, Map<String, dynamic> response) {
    debugPrint(
      '[ProductionOrderRemoteDataSource] RPC success: $functionName response=$response',
    );
  }

  void _logRpcFailure(
    String functionName,
    Map<String, dynamic>? params,
    Object error,
  ) {
    debugPrint(
      '[ProductionOrderRemoteDataSource] RPC failure: $functionName params=$params error=$error',
    );
  }

  Future<List<ProductionProductStageFlowOption>> fetchProductStageFlowOptions({
    required String productId,
  }) async {
    final List<dynamic> flowRows = await _supabaseClient
        .from('product_production_stages')
        .select(
          'stage_id, sort_order, is_required, production_stages(id, code, name, is_active)',
        )
        .eq('product_id', productId)
        .order('sort_order');

    final List<ProductionProductStageFlowOption> options =
        <ProductionProductStageFlowOption>[];
    for (final Map<String, dynamic> row
        in flowRows.cast<Map<String, dynamic>>()) {
      final dynamic stageData = row['production_stages'];
      if (stageData is! Map<String, dynamic>) {
        continue;
      }
      final bool isActive = stageData['is_active'] as bool? ?? false;
      if (!isActive) {
        continue;
      }
      options.add(
        ProductionProductStageFlowOption(
          id: row['stage_id'] as String,
          code: stageData['code'] as String? ?? '',
          name: stageData['name'] as String? ?? 'Stage',
          sortOrder: row['sort_order'] as int? ?? 0,
          isRequired: row['is_required'] as bool? ?? false,
          isActive: isActive,
        ),
      );
    }
    return options;
  }

  Future<List<ProductionResizeVariantOption>> fetchActiveProductVariants({
    required String productId,
  }) async {
    final List<dynamic> rows = await _supabaseClient
        .from('product_variants')
        .select('id, sku, color, unit, is_active, sizes(prefix, name)')
        .eq('product_id', productId)
        .eq('is_active', true)
        .order('sku');

    return rows.cast<Map<String, dynamic>>().map((
      Map<String, dynamic> row,
    ) {
      final dynamic sizeData = row['sizes'];
      final String? sizePrefix = sizeData is Map<String, dynamic>
          ? sizeData['prefix'] as String?
          : null;
      final String? sizeName = sizeData is Map<String, dynamic>
          ? sizeData['name'] as String?
          : null;
      return ProductionResizeVariantOption(
        id: row['id'] as String,
        sku: row['sku'] as String? ?? '',
        color: row['color'] as String? ?? '',
        sizePrefix: sizePrefix,
        sizeName: sizeName ?? row['unit'] as String?,
      );
    }).toList(growable: false);
  }
}

class _CuttingRollSummary {
  const _CuttingRollSummary({required this.rollCount, required this.cpiNumber});

  final int rollCount;
  final num? cpiNumber;
}
