import 'package:production_system_online/features/transfer/1_domain/models/transfer_domain_rules.dart';
import 'package:production_system_online/features/transfer/0_data/models/transfer_models.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_summary.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TransferRemoteDataSource {
  const TransferRemoteDataSource({required SupabaseClient supabaseClient})
    : _supabaseClient = supabaseClient;

  final SupabaseClient _supabaseClient;

  Future<List<WarehouseSummary>> fetchWarehouses() async {
    final List<dynamic> rows = await _supabaseClient
        .from('Warehouses')
        .select('id, name, location, status, created_at, updated_at')
        .eq('status', 'active')
        .order('name');

    return rows
        .cast<Map<String, dynamic>>()
        .map(WarehouseSummary.fromMap)
        .toList();
  }

  Future<List<TransferRequestSummary>> fetchTransfers({
    required String warehouseId,
    String? status,
    String? search,
    String? fromWarehouseId,
    String? toWarehouseId,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    dynamic query = _supabaseClient
        .from('transfer_requests')
        .select(
          'id, request_code, from_warehouse_id, to_warehouse_id, status, created_at, updated_at',
        )
        .or('from_warehouse_id.eq.$warehouseId,to_warehouse_id.eq.$warehouseId')
        .order('created_at', ascending: false);

    if (status != null && status.isNotEmpty) {
      query = query.eq('status', status);
    }

    if (search != null && search.trim().isNotEmpty) {
      query = query.ilike('request_code', '%${search.trim()}%');
    }
    if (fromWarehouseId != null && fromWarehouseId.isNotEmpty) {
      query = query.eq('from_warehouse_id', fromWarehouseId);
    }
    if (toWarehouseId != null && toWarehouseId.isNotEmpty) {
      query = query.eq('to_warehouse_id', toWarehouseId);
    }
    if (dateFrom != null) {
      query = query.gte('created_at', dateFrom.toIso8601String());
    }
    if (dateTo != null) {
      query = query.lte('created_at', dateTo.toIso8601String());
    }

    final List<dynamic> rows = await query;
    final List<Map<String, dynamic>> transferRows = rows
        .cast<Map<String, dynamic>>();
    if (transferRows.isEmpty) {
      return const <TransferRequestSummary>[];
    }

    final Set<String> warehouseIds = <String>{};
    for (final Map<String, dynamic> row in transferRows) {
      warehouseIds.add(row['from_warehouse_id'] as String? ?? '');
      warehouseIds.add(row['to_warehouse_id'] as String? ?? '');
    }

    final List<dynamic> warehouseRows = await _supabaseClient
        .from('Warehouses')
        .select('id, name')
        .inFilter(
          'id',
          warehouseIds.where((String id) => id.isNotEmpty).toList(),
        );

    final Map<String, String> warehouseNames = <String, String>{
      for (final Map<String, dynamic> row
          in warehouseRows.cast<Map<String, dynamic>>())
        row['id'] as String: row['name'] as String? ?? '',
    };

    return transferRows.map((Map<String, dynamic> row) {
      return TransferRequestSummary.fromMap(<String, dynamic>{
        ...row,
        'from_warehouse_name': warehouseNames[row['from_warehouse_id']] ?? '',
        'to_warehouse_name': warehouseNames[row['to_warehouse_id']] ?? '',
      });
    }).toList();
  }

  Future<TransferRequestDetail> fetchTransferDetail({
    required String transferId,
  }) async {
    final Map<String, dynamic> transfer = await _supabaseClient
        .from('transfer_requests')
        .select(
          'id, request_code, from_warehouse_id, to_warehouse_id, status, notes',
        )
        .eq('id', transferId)
        .single();

    final List<dynamic> itemRows = await _supabaseClient
        .from('transfer_request_items')
        .select(
          'id, transfer_request_id, product_variant_id, sku, item_name, uom, qty_requested, qty_approved, qty_dispatched, qty_received',
        )
        .eq('transfer_request_id', transferId)
        .order('sku');

    final List<dynamic> eventRows = await _supabaseClient
        .from('transfer_request_events')
        .select(
          'id, transfer_request_id, event_type, event_title, event_detail, actor_name, created_at',
        )
        .eq('transfer_request_id', transferId)
        .order('created_at', ascending: false);

    final List<Map<String, dynamic>> warehouseRows =
        (await _supabaseClient.from('Warehouses').select('id, name').inFilter(
          'id',
          <String>[
            transfer['from_warehouse_id'] as String,
            transfer['to_warehouse_id'] as String,
          ],
        )).cast<Map<String, dynamic>>();

    final Map<String, String> warehouseNames = <String, String>{
      for (final Map<String, dynamic> row in warehouseRows)
        row['id'] as String: row['name'] as String? ?? '',
    };

    final String fromWarehouseId = transfer['from_warehouse_id'] as String;
    final List<TransferRequestItem> items = <TransferRequestItem>[];
    for (final Map<String, dynamic> row
        in itemRows.cast<Map<String, dynamic>>()) {
      final String variantId = row['product_variant_id'] as String;
      final int reserved = await _rpcInt(
        'transfer_request_reserved_qty',
        <String, dynamic>{
          'p_from_warehouse_id': fromWarehouseId,
          'p_product_variant_id': variantId,
        },
      );
      final int onHand = await _fetchOnHand(fromWarehouseId, variantId);
      items.add(
        TransferRequestItem.fromMap(<String, dynamic>{
          ...row,
          'reserved_for_transfer': reserved,
          'on_hand_in_bulk_and_pick': onHand,
        }),
      );
    }

    return TransferRequestDetail(
      id: transfer['id'] as String,
      requestCode: transfer['request_code'] as String? ?? '',
      fromWarehouseId: fromWarehouseId,
      toWarehouseId: transfer['to_warehouse_id'] as String,
      fromWarehouseName: warehouseNames[fromWarehouseId] ?? '',
      toWarehouseName:
          warehouseNames[transfer['to_warehouse_id'] as String] ?? '',
      status: transfer['status'] as String? ?? 'open',
      notes: transfer['notes'] as String?,
      items: items,
      events: eventRows
          .cast<Map<String, dynamic>>()
          .map(TransferRequestEvent.fromMap)
          .toList(),
    );
  }

  Future<TransferRequestSummary?> findTransferByRequestCode(
    String requestCode,
  ) async {
    final Map<String, dynamic>? row = await _supabaseClient
        .from('transfer_requests')
        .select(
          'id, request_code, from_warehouse_id, to_warehouse_id, status, created_at, updated_at',
        )
        .eq('request_code', requestCode)
        .maybeSingle();
    if (row == null) {
      return null;
    }

    final List<Map<String, dynamic>> warehouseRows =
        (await _supabaseClient.from('Warehouses').select('id, name').inFilter(
          'id',
          <String>[
            row['from_warehouse_id'] as String,
            row['to_warehouse_id'] as String,
          ],
        )).cast<Map<String, dynamic>>();
    final Map<String, String> warehouseNames = <String, String>{
      for (final Map<String, dynamic> warehouse in warehouseRows)
        warehouse['id'] as String: warehouse['name'] as String? ?? '',
    };

    return TransferRequestSummary.fromMap(<String, dynamic>{
      ...row,
      'from_warehouse_name': warehouseNames[row['from_warehouse_id']] ?? '',
      'to_warehouse_name': warehouseNames[row['to_warehouse_id']] ?? '',
    });
  }

  Future<String> saveTransfer({
    required String fromWarehouseId,
    required String toWarehouseId,
    required String? transferId,
    required String? notes,
    required List<TransferRequestItem> items,
  }) async {
    final dynamic response = await _supabaseClient.rpc(
      'transfer_request_save',
      params: <String, dynamic>{
        'p_transfer_request_id': transferId,
        'p_from_warehouse_id': fromWarehouseId,
        'p_to_warehouse_id': toWarehouseId,
        'p_notes': notes,
        'p_items': items
            .map((TransferRequestItem item) => item.toSaveMap())
            .toList(),
        'p_actor_user_id': _supabaseClient.auth.currentUser?.id,
        'p_actor_name': _supabaseClient.auth.currentUser?.email,
      },
    );

    return response as String;
  }

  Future<void> approveTransfer({
    required String transferId,
    required Map<String, int> approvedByItemId,
  }) async {
    await _supabaseClient.rpc(
      'transfer_request_approve',
      params: <String, dynamic>{
        'p_transfer_request_id': transferId,
        'p_items': approvedByItemId.entries
            .map(
              (MapEntry<String, int> entry) => <String, dynamic>{
                'item_id': entry.key,
                'approved_qty': entry.value,
              },
            )
            .toList(),
        'p_actor_user_id': _supabaseClient.auth.currentUser?.id,
        'p_actor_name': _supabaseClient.auth.currentUser?.email,
      },
    );
  }

  Future<void> transitionTransfer({
    required String transferId,
    required String toStatus,
    String? cancellationNote,
  }) async {
    await _supabaseClient.rpc(
      'transfer_request_transition',
      params: <String, dynamic>{
        'p_transfer_request_id': transferId,
        'p_to_status': toStatus,
        'p_actor_user_id': _supabaseClient.auth.currentUser?.id,
        'p_actor_name': _supabaseClient.auth.currentUser?.email,
        'p_cancellation_note': cancellationNote,
      },
    );
  }

  Future<void> deleteTransfer({required String transferId}) async {
    await _supabaseClient.rpc(
      'transfer_request_delete',
      params: <String, dynamic>{
        'p_transfer_request_id': transferId,
        'p_actor_user_id': _supabaseClient.auth.currentUser?.id,
        'p_actor_name': _supabaseClient.auth.currentUser?.email,
      },
    );
  }

  Future<List<InventoryTransferMovementRecord>> fetchTransferMovements({
    required String warehouseId,
    String? movementType,
  }) async {
    dynamic query = _supabaseClient
        .from('inventory_transfer_movements')
        .select(
          'id, transfer_request_id, warehouse_id, movement_type, moved_at, sku, item_name, quantity',
        )
        .eq('warehouse_id', warehouseId)
        .order('moved_at', ascending: false);

    if (movementType != null && movementType.isNotEmpty) {
      query = query.eq('movement_type', movementType);
    }

    final List<dynamic> rows = await query;
    final List<Map<String, dynamic>> movementRows = rows
        .cast<Map<String, dynamic>>();
    if (movementRows.isEmpty) {
      return const <InventoryTransferMovementRecord>[];
    }

    final Map<String, dynamic>? warehouse = await _supabaseClient
        .from('Warehouses')
        .select('id, name')
        .eq('id', warehouseId)
        .maybeSingle();

    return movementRows.map((Map<String, dynamic> row) {
      return InventoryTransferMovementRecord.fromMap(<String, dynamic>{
        ...row,
        'warehouse_name': warehouse?['name'] as String? ?? '',
      });
    }).toList();
  }

  Future<int> _fetchOnHand(String warehouseId, String variantId) async {
    final List<dynamic> rows = await _supabaseClient
        .from('inventory_stock')
        .select('quantity_on_hand')
        .eq('warehouse_id', warehouseId)
        .eq('variant_id', variantId);
    int quantity = 0;
    for (final Map<String, dynamic> row in rows.cast<Map<String, dynamic>>()) {
      quantity += (row['quantity_on_hand'] as num?)?.toInt() ?? 0;
    }
    return quantity;
  }

  Future<int> _rpcInt(String functionName, Map<String, dynamic> params) async {
    final dynamic response = await _supabaseClient.rpc(
      functionName,
      params: params,
    );
    if (response is int) {
      return response;
    }
    if (response is num) {
      return response.toInt();
    }
    return int.tryParse('$response') ?? 0;
  }

  Future<List<TransferSourceItem>> fetchTransferSourceItems({
    required String warehouseId,
    String? search,
  }) async {
    final List<dynamic> stockRows = await _supabaseClient
        .from('inventory_stock')
        .select('variant_id, quantity_on_hand')
        .eq('warehouse_id', warehouseId)
        .gt('quantity_on_hand', 0);

    if (stockRows.isEmpty) {
      return const <TransferSourceItem>[];
    }

    final Set<String> variantIds = stockRows
        .cast<Map<String, dynamic>>()
        .map((Map<String, dynamic> row) => row['variant_id'] as String)
        .toSet();

    final List<dynamic> variantRows = await _supabaseClient
        .from('product_variants')
        .select(
          'id, sku, unit, color, size, products!inner(id, product_name)',
        )
        .inFilter('id', variantIds.toList())
        .eq('is_active', true);

    final String normalizedSearch = search?.trim().toLowerCase() ?? '';
    final List<TransferSourceItem> items = <TransferSourceItem>[];

    for (final Map<String, dynamic> variant
        in variantRows.cast<Map<String, dynamic>>()) {
      final String variantId = variant['id'] as String;
      final int onHand = await _fetchOnHand(warehouseId, variantId);
      final int reserved = await _fetchReservedTransferQuantity(
        fromWarehouseId: warehouseId,
        productVariantId: variantId,
      );
      final int available = TransferDomainRules.computeAvailableToTransfer(
        onHandInBulkAndPick: onHand,
        reservedForTransfer: reserved,
      );
      if (available <= 0) {
        continue;
      }

      final dynamic productData = variant['products'];
      final String productName = productData is Map<String, dynamic>
          ? productData['product_name'] as String? ?? ''
          : '';
      final String sku = variant['sku'] as String? ?? '';
      final String itemName = productName.trim().isNotEmpty ? productName : sku;
      final String searchIndex =
          '$sku $itemName ${variant['color']} ${variant['size']}'.toLowerCase();
      if (normalizedSearch.isNotEmpty && !searchIndex.contains(normalizedSearch)) {
        continue;
      }

      items.add(
        TransferSourceItem(
          productVariantId: variantId,
          sku: sku,
          itemName: itemName,
          uom: variant['unit'] as String?,
          availableToTransfer: available,
          onHandInBulkAndPick: onHand,
          reservedForTransfer: reserved,
        ),
      );
    }

    items.sort((TransferSourceItem left, TransferSourceItem right) {
      final int bySku = left.sku.toLowerCase().compareTo(right.sku.toLowerCase());
      if (bySku != 0) {
        return bySku;
      }
      return left.itemName.toLowerCase().compareTo(right.itemName.toLowerCase());
    });
    return items;
  }

  Future<int> _fetchReservedTransferQuantity({
    required String fromWarehouseId,
    required String productVariantId,
  }) async {
    final List<dynamic> rows = await _supabaseClient
        .from('transfer_request_items')
        .select('qty_approved, transfer_requests!inner(status, from_warehouse_id)')
        .eq('product_variant_id', productVariantId)
        .eq('transfer_requests.from_warehouse_id', fromWarehouseId)
        .inFilter('transfer_requests.status', <String>[
          'pending_approval',
          'approved',
          'dispatched',
        ]);

    int reserved = 0;
    for (final Map<String, dynamic> row in rows.cast<Map<String, dynamic>>()) {
      reserved += (row['qty_approved'] as num?)?.toInt() ?? 0;
    }
    return reserved;
  }
}
