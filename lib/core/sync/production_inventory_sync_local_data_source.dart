import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart'
    as db;
import 'package:production_inventory_system/core/sync/production_inventory_sync_snapshot.dart';

class ProductionInventorySyncLocalDataSource {
  const ProductionInventorySyncLocalDataSource({
    required db.AppLocalDatabase database,
  }) : _database = database;

  final db.AppLocalDatabase _database;

  Future<DateTime?> loadWarehousePullCheckpoint({
    required String accountId,
    required String warehouseId,
  }) {
    return _database.loadSyncCheckpoint(
      accountId: accountId,
      checkpointKey: 'production_inventory_full_pull',
      warehouseId: warehouseId,
    );
  }

  Future<void> replaceWarehouseSnapshot({
    required String accountId,
    required String warehouseId,
    required ProductionInventorySyncSnapshot snapshot,
    required DateTime syncedAt,
    void Function(String tableName)? onTableSaving,
    bool replaceExisting = true,
  }) async {
    onTableSaving?.call('product_categories');
    final List<db.ProductCategoriesCompanion> productCategoryRows = snapshot
        .productCategories
        .map(
          (Map<String, dynamic> row) => db.ProductCategoriesCompanion.insert(
            id: _stringValue(row['id']),
            name: _stringValue(row['name']),
            normalizedName: Value(_nullableString(row['normalized_name'])),
            createdAt: Value(_dateTimeValue(row['created_at'])),
            updatedAt: Value(_dateTimeValue(row['updated_at'])),
            createdBy: Value(_nullableString(row['created_by'])),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('products');
    final List<db.ProductsCompanion> productRows = snapshot.products
        .map(
          (Map<String, dynamic> row) => db.ProductsCompanion.insert(
            id: _stringValue(row['id']),
            productCode: _stringValue(row['product_code']),
            productName: _stringValue(row['product_name']),
            category: Value(_nullableString(row['category'])),
            brand: Value(_nullableString(row['brand'])),
            description: Value(_nullableString(row['description'])),
            isActive: Value(_boolValue(row['is_active'], fallback: true)),
            createdAt: Value(_dateTimeValue(row['created_at'])),
            updatedAt: Value(_dateTimeValue(row['updated_at'])),
            createdBy: Value(_nullableString(row['created_by'])),
            warehouseId: const Value(null),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('product_variants');
    final List<db.ProductVariantsCompanion> productVariantRows = snapshot
        .productVariants
        .map(
          (Map<String, dynamic> row) => db.ProductVariantsCompanion.insert(
            id: _stringValue(row['id']),
            productId: _stringValue(row['product_id']),
            sku: _stringValue(row['sku']),
            color: _variantColor(row),
            size: _variantSize(row),
            unit: Value(_stringValue(row['unit'], fallback: 'pcs')),
            costPrice: Value(_doubleValue(row['cost_price'])),
            sellingPrice: Value(_doubleValue(row['selling_price'])),
            reorderLevel: Value(_intValue(row['reorder_level'])),
            isActive: Value(_boolValue(row['is_active'], fallback: true)),
            createdAt: Value(_dateTimeValue(row['created_at'])),
            updatedAt: Value(_dateTimeValue(row['updated_at'])),
            createdBy: Value(_nullableString(row['created_by'])),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('product_category_panels');
    final List<db.ProductCategoryPanelsCompanion> productCategoryPanelRows =
        snapshot.productCategoryPanels
            .map(
              (Map<String, dynamic> row) =>
                  db.ProductCategoryPanelsCompanion.insert(
                    id: _stringValue(row['id']),
                    productCategoryId: _stringValue(row['product_category_id']),
                    panelCode: _stringValue(row['panel_code']),
                    panelName: _stringValue(row['panel_name']),
                    sortOrder: _intValue(row['sort_order']),
                    isRequired: Value(
                      _boolValue(row['is_required'], fallback: false),
                    ),
                    createdAt: Value(_dateTimeValue(row['created_at'])),
                    updatedAt: Value(_dateTimeValue(row['updated_at'])),
                    createdBy: Value(_nullableString(row['created_by'])),
                    isSynced: const Value(true),
                    syncAction: const Value(null),
                    localUpdatedAt: Value(syncedAt),
                    lastSyncedAt: Value(syncedAt),
                  ),
            )
            .toList(growable: false);
    onTableSaving?.call('sizes');
    final List<db.SizesCompanion> sizeRows = snapshot.sizes
        .map(
          (Map<String, dynamic> row) => db.SizesCompanion.insert(
            id: _stringValue(row['id']),
            name: _stringValue(row['name']),
            isActive: Value(_boolValue(row['is_active'], fallback: true)),
            prefix: _stringValue(row['prefix']),
            sortOrder: Value(_intValue(row['sort_order'])),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('colors');
    final List<db.ColorsCompanion> colorRows = snapshot.colors
        .map(
          (Map<String, dynamic> row) => db.ColorsCompanion.insert(
            id: _stringValue(row['id']),
            name: _stringValue(row['name']),
            isActive: Value(_boolValue(row['is_active'], fallback: true)),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('fabrics');
    final List<db.FabricsCompanion> fabricRows = snapshot.fabrics
        .map(
          (Map<String, dynamic> row) => db.FabricsCompanion.insert(
            id: _stringValue(row['id']),
            name: _stringValue(row['name']),
            gsm: Value(_doubleValue(row['gsm'])),
            note: Value(_nullableString(row['note'])),
            isActive: Value(_boolValue(row['is_active'], fallback: true)),
            createdAt: Value(_dateTimeValue(row['created_at'])),
            updatedAt: Value(_dateTimeValue(row['updated_at'])),
            createdBy: Value(_nullableString(row['created_by'])),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('fabric_types');
    final List<db.FabricTypesCompanion> fabricTypeRows = snapshot.fabricTypes
        .map(
          (Map<String, dynamic> row) => db.FabricTypesCompanion.insert(
            id: _stringValue(row['id']),
            fabricId: _stringValue(row['fabric_id']),
            colorId: _stringValue(row['color_id']),
            quantity: Value(_doubleValue(row['quantity'])),
            quantityWarning: Value(_doubleValue(row['quantity_warning'])),
            note: Value(_nullableString(row['note'])),
            isActive: Value(_boolValue(row['is_active'], fallback: true)),
            createdAt: Value(_dateTimeValue(row['created_at'])),
            updatedAt: Value(_dateTimeValue(row['updated_at'])),
            createdBy: Value(_nullableString(row['created_by'])),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('inventory_stock');
    final List<db.InventoryStockEntriesCompanion> inventoryStockRows = snapshot
        .inventoryStockEntries
        .map(
          (
            Map<String, dynamic> row,
          ) => db.InventoryStockEntriesCompanion.insert(
            id: _stringValue(
              row['id'],
              fallback:
                  '${_stringValue(row['warehouse_id'])}_${_stringValue(row['variant_id'])}',
            ),
            variantId: _stringValue(row['variant_id']),
            warehouseId: _stringValue(row['warehouse_id']),
            quantityOnHand: Value(_intValue(row['quantity_on_hand'])),
            createdAt: Value(_dateTimeValue(row['created_at'])),
            updatedAt: Value(_dateTimeValue(row['updated_at'])),
            updatedBy: Value(_nullableString(row['updated_by'])),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('production_stages');
    final List<db.ProductionStagesCompanion> productionStageRows = snapshot
        .productionStages
        .map(
          (Map<String, dynamic> row) => db.ProductionStagesCompanion.insert(
            id: _stringValue(row['id']),
            code: _stringValue(row['code']),
            name: _stringValue(row['name']),
            description: Value(_nullableString(row['description'])),
            isActive: Value(_boolValue(row['is_active'], fallback: true)),
            createdAt: Value(_dateTimeValue(row['created_at'])),
            updatedAt: Value(_dateTimeValue(row['updated_at'])),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('product_production_stages');
    final List<db.ProductProductionStagesCompanion> productProductionStageRows =
        snapshot.productProductionStages
            .map(
              (Map<String, dynamic> row) =>
                  db.ProductProductionStagesCompanion.insert(
                    id: _stringValue(row['id']),
                    productId: _stringValue(row['product_id']),
                    stageId: _stringValue(row['stage_id']),
                    sortOrder: _intValue(row['sort_order']),
                    isRequired: Value(
                      _boolValue(row['is_required'], fallback: true),
                    ),
                    createdAt: Value(_dateTimeValue(row['created_at'])),
                    updatedAt: Value(_dateTimeValue(row['updated_at'])),
                    createdBy: Value(_nullableString(row['created_by'])),
                    isSynced: const Value(true),
                    syncAction: const Value(null),
                    localUpdatedAt: Value(syncedAt),
                    lastSyncedAt: Value(syncedAt),
                  ),
            )
            .toList(growable: false);
    onTableSaving?.call('production_orders');
    final List<db.ProductionOrdersCompanion> productionOrderRows = snapshot
        .productionOrders
        .map(
          (Map<String, dynamic> row) => db.ProductionOrdersCompanion.insert(
            id: _stringValue(row['id']),
            poNumber: _stringValue(row['po_number']),
            customerReference: Value(
              _nullableString(row['customer_reference']),
            ),
            customerName: _stringValue(row['customer_name']),
            priority: Value(_stringValue(row['priority'], fallback: 'Normal')),
            status: Value(_stringValue(row['status'], fallback: 'draft')),
            dueDate: _dateTimeValue(row['due_date']) ?? syncedAt,
            notes: Value(_nullableString(row['notes'])),
            totalQuantity: Value(_intValue(row['total_quantity'])),
            createdAt: Value(_dateTimeValue(row['created_at'])),
            updatedAt: Value(_dateTimeValue(row['updated_at'])),
            createdBy: Value(_nullableString(row['created_by'])),
            assignedStage: Value(_nullableString(row['assigned_stage'])),
            warehouseId: Value(_nullableString(row['warehouse_id'])),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('production_order_details');
    final List<db.ProductionOrderDetailsCompanion>
    productionOrderDetailRows = snapshot.productionOrderDetails
        .map(
          (
            Map<String, dynamic> row,
          ) => db.ProductionOrderDetailsCompanion.insert(
            id: _stringValue(row['id']),
            productionOrderId: _stringValue(row['production_order_id']),
            lineNumber: _intValue(row['line_number']),
            productVariantId: _stringValue(row['product_variant_id']),
            requestedQuantity: Value(
              _intValue(row['requested_quantity'] ?? row['quantity']),
            ),
            notes: Value(_nullableString(row['notes'])),
            createdAt: Value(_dateTimeValue(row['created_at'])),
            updatedAt: Value(_dateTimeValue(row['updated_at'])),
            createdBy: Value(_nullableString(row['created_by'])),
            assignedStage: Value(
              _nullableString(row['assigned_stage'] ?? row['start_stage']),
            ),
            stageStatus: Value(_nullableString(row['stage_status'])),
            warehouseLineId: Value(_nullableString(row['warehouse_line_id'])),
            currentStageId: Value(_nullableString(row['current_stage_id'])),
            currentStageCode: Value(_nullableString(row['current_stage_code'])),
            currentStageStatus: Value(
              _nullableString(row['current_stage_status']),
            ),
            isClosedShort: Value(
              _boolValue(row['is_closed_short'], fallback: false),
            ),
            closedShortAt: Value(_dateTimeValue(row['closed_short_at'])),
            closedShortBy: Value(_nullableString(row['closed_short_by'])),
            packedQuantity: Value(_intValue(row['packed_quantity'])),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('warehouse_lines');
    final List<db.WarehouseLinesCompanion> warehouseLineRows = snapshot
        .warehouseLines
        .map(
          (Map<String, dynamic> row) => db.WarehouseLinesCompanion.insert(
            id: _stringValue(row['id']),
            warehouseId: _stringValue(row['warehouse_id']),
            name: _stringValue(row['name']),
            productionStageId: Value(
              _nullableString(row['production_stage_id']),
            ),
            createdAt: Value(_dateTimeValue(row['created_at'])),
            updatedAt: Value(_dateTimeValue(row['updated_at'])),
            createdBy: Value(_nullableString(row['created_by'])),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('production_items');
    final List<db.ProductionItemsCompanion> productionItemRows = snapshot
        .productionItems
        .map(
          (Map<String, dynamic> row) => db.ProductionItemsCompanion.insert(
            id: _stringValue(row['id']),
            productionOrderId: _stringValue(row['production_order_id']),
            productionOrderDetailId: _stringValue(
              row['production_order_detail_id'],
            ),
            productVariantId: _stringValue(row['product_variant_id']),
            unitNumber: _intValue(row['unit_number']),
            currentStageId: Value(_nullableString(row['current_stage_id'])),
            currentStageCode: Value(_nullableString(row['current_stage_code'])),
            currentStageName: Value(_nullableString(row['current_stage_name'])),
            warehouseLineId: Value(_nullableString(row['warehouse_line_id'])),
            status: Value(_stringValue(row['status'], fallback: 'pending')),
            isHold: Value(_boolValue(row['is_hold'], fallback: false)),
            holdReason: Value(_nullableString(row['hold_reason'])),
            heldAt: Value(_dateTimeValue(row['held_at'])),
            completedAt: Value(_dateTimeValue(row['completed_at'])),
            createdAt: Value(_dateTimeValue(row['created_at'])),
            updatedAt: Value(_dateTimeValue(row['updated_at'])),
            createdBy: Value(_nullableString(row['created_by'])),
            warehouseId: Value(_nullableString(row['warehouse_id'])),
            currentStageSortOrder: Value(
              row['current_stage_sort_order'] == null
                  ? null
                  : _intValue(row['current_stage_sort_order']),
            ),
            serialCode: Value(_nullableString(row['serial_code'])),
            isRedo: Value(_boolValue(row['is_redo'], fallback: false)),
            redoCount: Value(_intValue(row['redo_count'])),
            lastQcResult: Value(_nullableString(row['last_qc_result'])),
            rejectedAt: Value(_dateTimeValue(row['rejected_at'])),
            isStain: Value(_boolValue(row['is_stain'], fallback: false)),
            stainReason: Value(_nullableString(row['stain_reason'])),
            stainTaggedAt: Value(_dateTimeValue(row['stain_tagged_at'])),
            redoReturnTargetStageId: Value(
              _nullableString(row['redo_return_target_stage_id']),
            ),
            redoReturnTargetStageCode: Value(
              _nullableString(row['redo_return_target_stage_code']),
            ),
            redoReturnTargetStageName: Value(
              _nullableString(row['redo_return_target_stage_name']),
            ),
            redoReturnTargetStageSortOrder: Value(
              row['redo_return_target_stage_sort_order'] == null
                  ? null
                  : _intValue(row['redo_return_target_stage_sort_order']),
            ),
            rejectReason: Value(_nullableString(row['reject_reason'])),
            rejectedStageId: Value(_nullableString(row['rejected_stage_id'])),
            rejectedStageCode: Value(
              _nullableString(row['rejected_stage_code']),
            ),
            rejectedStageName: Value(
              _nullableString(row['rejected_stage_name']),
            ),
            rejectedBy: Value(_nullableString(row['rejected_by'])),
            rejectionStatus: Value(_nullableString(row['rejection_status'])),
            rejectionResolutionNote: Value(
              _nullableString(row['rejection_resolution_note']),
            ),
            sourceProductionItemId: Value(
              _nullableString(row['source_production_item_id']),
            ),
            inventoryOrigin: Value(
              _stringValue(row['inventory_origin'], fallback: 'production'),
            ),
            manualInventoryNote: Value(
              _nullableString(row['manual_inventory_note']),
            ),
            manualInventoryAddedBy: Value(
              _nullableString(row['manual_inventory_added_by']),
            ),
            manualInventoryAddedAt: Value(
              _dateTimeValue(row['manual_inventory_added_at']),
            ),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('production_packing_temp_bins');
    final List<db.ProductionPackingTempBinsCompanion>
    productionPackingTempBinRows = snapshot.productionPackingTempBins
        .map(
          (Map<String, dynamic> row) =>
              db.ProductionPackingTempBinsCompanion.insert(
                id: _stringValue(row['id']),
                warehouseId: _stringValue(row['warehouse_id']),
                productionOrderId: Value(
                  _nullableString(row['production_order_id']),
                ),
                productionOrderDetailId: _stringValue(
                  row['production_order_detail_id'],
                ),
                productVariantId: _stringValue(row['product_variant_id']),
                tempBinCode: _stringValue(row['temp_bin_code']),
                quantity: Value(_intValue(row['quantity'])),
                status: Value(_stringValue(row['status'], fallback: 'active')),
                lastScannedAt: Value(_dateTimeValue(row['last_scanned_at'])),
                lastScannedBy: Value(_nullableString(row['last_scanned_by'])),
                transferredOpenBinId: Value(
                  _nullableString(row['transferred_open_bin_id']),
                ),
                transferredAt: Value(_dateTimeValue(row['transferred_at'])),
                createdAt: Value(_dateTimeValue(row['created_at'])),
                updatedAt: Value(_dateTimeValue(row['updated_at'])),
                isSynced: const Value(true),
                syncAction: const Value(null),
                localUpdatedAt: Value(syncedAt),
                lastSyncedAt: Value(syncedAt),
              ),
        )
        .toList(growable: false);
    final List<String> productionItemIds = snapshot.productionItems
        .map((Map<String, dynamic> row) => _nullableString(row['id']))
        .whereType<String>()
        .toList(growable: false);
    onTableSaving?.call('warehouse_line_jobs');
    final List<db.WarehouseLineJobsCompanion> warehouseLineJobRows = snapshot
        .warehouseLineJobs
        .map(
          (Map<String, dynamic> row) => db.WarehouseLineJobsCompanion.insert(
            id: _stringValue(row['id']),
            warehouseId: _stringValue(row['warehouse_id']),
            warehouseLineId: _stringValue(row['warehouse_line_id']),
            productionOrderId: _stringValue(row['production_order_id']),
            productionOrderDetailId: _stringValue(
              row['production_order_detail_id'],
            ),
            stageCode: Value(_nullableString(row['stage_code'])),
            stageName: Value(_nullableString(row['stage_name'])),
            stageStatus: Value(_nullableString(row['stage_status'])),
            quantity: Value(_intValue(row['quantity'])),
            startedAt: Value(_dateTimeValue(row['started_at'])),
            completedAt: Value(_dateTimeValue(row['completed_at'])),
            status: Value(_stringValue(row['status'], fallback: 'active')),
            createdAt: Value(_dateTimeValue(row['created_at'])),
            updatedAt: Value(_dateTimeValue(row['updated_at'])),
            createdBy: Value(_nullableString(row['created_by'])),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('production_item_stage_events');
    final List<db.ProductionItemStageEventsCompanion>
    productionItemStageEventRows = snapshot.productionItemStageEvents
        .map(
          (Map<String, dynamic> row) =>
              db.ProductionItemStageEventsCompanion.insert(
                id: _stringValue(row['id']),
                productionItemId: _stringValue(row['production_item_id']),
                productionOrderId: _stringValue(row['production_order_id']),
                productionOrderDetailId: _stringValue(
                  row['production_order_detail_id'],
                ),
                warehouseId: Value(_nullableString(row['warehouse_id'])),
                warehouseLineId: Value(
                  _nullableString(row['warehouse_line_id']),
                ),
                fromStageId: Value(_nullableString(row['from_stage_id'])),
                fromStageCode: Value(_nullableString(row['from_stage_code'])),
                fromStageName: Value(_nullableString(row['from_stage_name'])),
                toStageId: Value(_nullableString(row['to_stage_id'])),
                toStageCode: Value(_nullableString(row['to_stage_code'])),
                toStageName: Value(_nullableString(row['to_stage_name'])),
                eventType: _stringValue(row['event_type']),
                eventResult: Value(_nullableString(row['event_result'])),
                reason: Value(_nullableString(row['reason'])),
                metadata: Value(_stringifiedMetadata(row['metadata'])),
                actorUserId: Value(_nullableString(row['actor_user_id'])),
                createdAt: Value(_dateTimeValue(row['created_at'])),
                isSynced: const Value(true),
                syncAction: const Value(null),
                localUpdatedAt: Value(syncedAt),
                lastSyncedAt: Value(syncedAt),
              ),
        )
        .toList(growable: false);
    onTableSaving?.call('production_item_rejected_panels');
    final List<db.ProductionItemRejectedPanelsCompanion>
    productionItemRejectedPanelRows = snapshot.productionItemRejectedPanels
        .map(
          (Map<String, dynamic> row) =>
              db.ProductionItemRejectedPanelsCompanion.insert(
                id: _stringValue(row['id']),
                productionItemId: _stringValue(row['production_item_id']),
                productCategoryPanelId: Value(
                  _nullableString(row['product_category_panel_id']),
                ),
                panelCode: _stringValue(row['panel_code']),
                panelName: _stringValue(row['panel_name']),
                problemNote: Value(_nullableString(row['problem_note'])),
                severity: Value(_nullableString(row['severity'])),
                createdAt: Value(_dateTimeValue(row['created_at'])),
                createdBy: Value(_nullableString(row['created_by'])),
                isSynced: const Value(true),
                syncAction: const Value(null),
                localUpdatedAt: Value(syncedAt),
                lastSyncedAt: Value(syncedAt),
              ),
        )
        .toList(growable: false);
    onTableSaving?.call('production_item_panel_repairs');
    final List<db.ProductionItemPanelRepairsCompanion>
    productionItemPanelRepairRows = snapshot.productionItemPanelRepairs
        .map(
          (Map<String, dynamic> row) =>
              db.ProductionItemPanelRepairsCompanion.insert(
                id: _stringValue(row['id']),
                recoveredProductionItemId: _stringValue(
                  row['recovered_production_item_id'],
                ),
                donorProductionItemId: _stringValue(
                  row['donor_production_item_id'],
                ),
                productCategoryPanelId: Value(
                  _nullableString(row['product_category_panel_id']),
                ),
                panelKey: _stringValue(row['panel_key']),
                panelCode: _stringValue(row['panel_code']),
                panelName: _stringValue(row['panel_name']),
                createdAt: Value(_dateTimeValue(row['created_at'])),
                createdBy: Value(_nullableString(row['created_by'])),
                isSynced: const Value(true),
                syncAction: const Value(null),
                localUpdatedAt: Value(syncedAt),
                lastSyncedAt: Value(syncedAt),
              ),
        )
        .toList(growable: false);
    onTableSaving?.call('warehouse_open_bin_groups');
    final List<db.WarehouseStorageZoneGroupsCompanion>
    warehouseStorageZoneGroupRows = snapshot.warehouseStorageZoneGroups
        .map(
          (Map<String, dynamic> row) =>
              db.WarehouseStorageZoneGroupsCompanion.insert(
                id: _stringValue(row['id']),
                warehouseId: _stringValue(row['warehouse_id']),
                zoneType: _stringValue(row['zone_type']),
                name: _stringValue(row['name']),
                labelPrefix: Value(_nullableString(row['label_prefix'])),
                rowsCount: Value(_intValue(row['rows_count'])),
                columnsCount: Value(_intValue(row['columns_count'])),
                createdAt: Value(_dateTimeValue(row['created_at'])),
                updatedAt: Value(_dateTimeValue(row['updated_at'])),
                createdBy: Value(_nullableString(row['created_by'])),
                isSynced: const Value(true),
                syncAction: const Value(null),
                localUpdatedAt: Value(syncedAt),
                lastSyncedAt: Value(syncedAt),
              ),
        )
        .toList(growable: false);
    onTableSaving?.call('warehouse_open_bins');
    final List<db.WarehouseStorageBinsCompanion> warehouseStorageBinRows =
        snapshot.warehouseStorageBins
            .map(
              (
                Map<String, dynamic> row,
              ) => db.WarehouseStorageBinsCompanion.insert(
                id: _stringValue(row['id']),
                warehouseId: _stringValue(row['warehouse_id']),
                groupId: _stringValue(row['group_id']),
                rowIndex: Value(_intValue(row['row_index'])),
                columnIndex: Value(_intValue(row['column_index'])),
                cellLabel: _stringValue(row['cell_label']),
                binCode: _stringValue(row['bin_code']),
                isActive: Value(_boolValue(row['is_active'], fallback: true)),
                packedItemCount: Value(_intValue(row['packed_item_count'])),
                maxItemCount: Value(_intValue(row['max_item_count'])),
                currentProductVariantId: Value(
                  _nullableString(row['current_product_variant_id']),
                ),
                currentProductionOrderDetailId: Value(
                  _nullableString(row['current_production_order_detail_id']),
                ),
                note: Value(_nullableString(row['note'])),
                createdAt: Value(_dateTimeValue(row['created_at'])),
                updatedAt: Value(_dateTimeValue(row['updated_at'])),
                isSynced: const Value(true),
                syncAction: const Value(null),
                localUpdatedAt: Value(syncedAt),
                lastSyncedAt: Value(syncedAt),
              ),
            )
            .toList(growable: false);
    onTableSaving?.call('warehouse_bulk_entries');
    final List<db.WarehouseBulkEntriesCompanion>
    warehouseBulkEntryRows = snapshot.warehouseBulkEntries
        .map(
          (Map<String, dynamic> row) => db.WarehouseBulkEntriesCompanion.insert(
            id: _stringValue(row['id']),
            warehouseId: _stringValue(row['warehouse_id']),
            bulkBinId: _stringValue(row['bulk_bin_id']),
            sourceOpenBinId: Value(_nullableString(row['source_open_bin_id'])),
            productVariantId: _stringValue(row['product_variant_id']),
            productionOrderDetailId: Value(
              _nullableString(row['production_order_detail_id']),
            ),
            entryCode: _stringValue(row['entry_code']),
            quantity: Value(_intValue(row['quantity'])),
            status: Value(_stringValue(row['status'], fallback: 'active')),
            note: Value(_nullableString(row['note'])),
            createdAt: Value(_dateTimeValue(row['created_at'])),
            updatedAt: Value(_dateTimeValue(row['updated_at'])),
            createdBy: Value(_nullableString(row['created_by'])),
            isSynced: const Value(true),
            syncAction: const Value(null),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        )
        .toList(growable: false);
    onTableSaving?.call('warehouse_inventory_events');
    final List<db.WarehouseInventoryEventsCompanion>
    warehouseInventoryEventRows = snapshot.warehouseInventoryEvents
        .map(
          (Map<String, dynamic> row) =>
              db.WarehouseInventoryEventsCompanion.insert(
                id: _stringValue(row['id']),
                warehouseId: _stringValue(row['warehouse_id']),
                eventType: _stringValue(row['event_type']),
                quantity: Value(_intValue(row['quantity'])),
                productionOrderId: Value(
                  _nullableString(row['production_order_id']),
                ),
                fromZoneType: Value(_nullableString(row['from_zone_type'])),
                fromTempBinId: Value(_nullableString(row['from_temp_bin_id'])),
                fromBinId: Value(_nullableString(row['from_bin_id'])),
                fromLabel: Value(_nullableString(row['from_label'])),
                toZoneType: Value(_nullableString(row['to_zone_type'])),
                toBinId: Value(_nullableString(row['to_bin_id'])),
                toBulkEntryId: Value(_nullableString(row['to_bulk_entry_id'])),
                toLabel: Value(_nullableString(row['to_label'])),
                productVariantId: Value(
                  _nullableString(row['product_variant_id']),
                ),
                productionOrderDetailId: Value(
                  _nullableString(row['production_order_detail_id']),
                ),
                productionItemIdsJson: Value(
                  _nullableString(row['production_item_ids_json']) ??
                      _nullableString(row['production_item_ids']),
                ),
                metadataJson: Value(
                  _nullableString(row['metadata_json']) ??
                      _nullableString(row['metadata']),
                ),
                note: Value(_nullableString(row['note'])),
                createdAt: Value(_dateTimeValue(row['created_at'])),
                createdBy: Value(_nullableString(row['created_by'])),
                isSynced: const Value(true),
                syncAction: const Value(null),
                localUpdatedAt: Value(syncedAt),
                lastSyncedAt: Value(syncedAt),
              ),
        )
        .toList(growable: false);

    await _database.transaction(() async {
      if (replaceExisting) {
        await (_database.delete(_database.inventoryStockEntries)..where(
              (db.$InventoryStockEntriesTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .go();

        await (_database.delete(_database.productionItemStageEvents)..where(
              (db.$ProductionItemStageEventsTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .go();
        await (_database.delete(_database.productionPackingTempBins)..where(
              (db.$ProductionPackingTempBinsTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .go();
        if (productionItemIds.isNotEmpty) {
          await (_database.delete(_database.productionItemPanelRepairs)..where(
                (db.$ProductionItemPanelRepairsTable table) =>
                    table.recoveredProductionItemId.isIn(productionItemIds) |
                    table.donorProductionItemId.isIn(productionItemIds),
              ))
              .go();
          await (_database.delete(_database.productionItemRejectedPanels)
                ..where(
                  (db.$ProductionItemRejectedPanelsTable table) =>
                      table.productionItemId.isIn(productionItemIds),
                ))
              .go();
        }
        await (_database.delete(_database.warehouseLineJobs)..where(
              (db.$WarehouseLineJobsTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .go();
        await (_database.delete(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .go();

        final List<db.ProductionOrder> existingOrders =
            await (_database.select(_database.productionOrders)..where(
                  (db.$ProductionOrdersTable table) =>
                      table.warehouseId.equals(warehouseId),
                ))
                .get();
        final List<String> existingOrderIds = existingOrders
            .map((db.ProductionOrder row) => row.id)
            .toList(growable: false);
        if (existingOrderIds.isNotEmpty) {
          await (_database.delete(_database.productionOrderDetails)..where(
                (db.$ProductionOrderDetailsTable table) =>
                    table.productionOrderId.isIn(existingOrderIds),
              ))
              .go();
        }
        await (_database.delete(_database.productionOrders)..where(
              (db.$ProductionOrdersTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .go();
        await (_database.delete(_database.warehouseLines)..where(
              (db.$WarehouseLinesTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .go();

        await _database.delete(_database.productCategoryPanels).go();
        await _database.delete(_database.fabricTypes).go();
        await _database.delete(_database.fabrics).go();
        await _database.delete(_database.colors).go();
        await _database.delete(_database.sizes).go();
        await _database.delete(_database.productCategories).go();
        await _database.delete(_database.productProductionStages).go();
        await _database.delete(_database.productVariants).go();
        await _database.delete(_database.products).go();
        await _database.delete(_database.productionStages).go();
      }

      await _database.batch((Batch batch) {
        if (replaceExisting) {
          batch.insertAll(_database.productCategories, productCategoryRows);
          batch.insertAll(_database.productionStages, productionStageRows);
          batch.insertAll(_database.products, productRows);
          batch.insertAll(_database.productVariants, productVariantRows);
          batch.insertAll(
            _database.productCategoryPanels,
            productCategoryPanelRows,
          );
          batch.insertAll(_database.sizes, sizeRows);
          batch.insertAll(_database.colors, colorRows);
          batch.insertAll(_database.fabrics, fabricRows);
          batch.insertAll(_database.fabricTypes, fabricTypeRows);
          batch.insertAll(_database.inventoryStockEntries, inventoryStockRows);
          batch.insertAll(
            _database.productProductionStages,
            productProductionStageRows,
          );
          batch.insertAll(_database.productionOrders, productionOrderRows);
          batch.insertAll(
            _database.productionOrderDetails,
            productionOrderDetailRows,
          );
          batch.insertAll(_database.warehouseLines, warehouseLineRows);
          batch.insertAll(_database.productionItems, productionItemRows);
          batch.insertAll(
            _database.productionPackingTempBins,
            productionPackingTempBinRows,
          );
          batch.insertAll(_database.warehouseLineJobs, warehouseLineJobRows);
          batch.insertAll(
            _database.productionItemStageEvents,
            productionItemStageEventRows,
          );
          batch.insertAll(
            _database.productionItemRejectedPanels,
            productionItemRejectedPanelRows,
          );
          batch.insertAll(
            _database.productionItemPanelRepairs,
            productionItemPanelRepairRows,
          );
        } else {
          batch.insertAllOnConflictUpdate(
            _database.productCategories,
            productCategoryRows,
          );
          batch.insertAllOnConflictUpdate(
            _database.productionStages,
            productionStageRows,
          );
          batch.insertAllOnConflictUpdate(_database.products, productRows);
          batch.insertAllOnConflictUpdate(
            _database.productVariants,
            productVariantRows,
          );
          batch.insertAllOnConflictUpdate(
            _database.productCategoryPanels,
            productCategoryPanelRows,
          );
          batch.insertAllOnConflictUpdate(_database.sizes, sizeRows);
          batch.insertAllOnConflictUpdate(_database.colors, colorRows);
          batch.insertAllOnConflictUpdate(_database.fabrics, fabricRows);
          batch.insertAllOnConflictUpdate(
            _database.fabricTypes,
            fabricTypeRows,
          );
          batch.insertAllOnConflictUpdate(
            _database.inventoryStockEntries,
            inventoryStockRows,
          );
          batch.insertAllOnConflictUpdate(
            _database.productProductionStages,
            productProductionStageRows,
          );
          batch.insertAllOnConflictUpdate(
            _database.productionOrders,
            productionOrderRows,
          );
          batch.insertAllOnConflictUpdate(
            _database.productionOrderDetails,
            productionOrderDetailRows,
          );
          batch.insertAllOnConflictUpdate(
            _database.warehouseLines,
            warehouseLineRows,
          );
          batch.insertAllOnConflictUpdate(
            _database.productionItems,
            productionItemRows,
          );
          batch.insertAllOnConflictUpdate(
            _database.productionPackingTempBins,
            productionPackingTempBinRows,
          );
          batch.insertAllOnConflictUpdate(
            _database.warehouseLineJobs,
            warehouseLineJobRows,
          );
          batch.insertAllOnConflictUpdate(
            _database.productionItemStageEvents,
            productionItemStageEventRows,
          );
          batch.insertAllOnConflictUpdate(
            _database.productionItemRejectedPanels,
            productionItemRejectedPanelRows,
          );
          batch.insertAllOnConflictUpdate(
            _database.productionItemPanelRepairs,
            productionItemPanelRepairRows,
          );
        }
      });

      await _mergeWarehouseStorageZoneGroups(
        warehouseId: warehouseId,
        remoteRows: warehouseStorageZoneGroupRows,
        pruneMissingSyncedRows: replaceExisting,
      );
      await _mergeWarehouseStorageBins(
        warehouseId: warehouseId,
        remoteRows: warehouseStorageBinRows,
        pruneMissingSyncedRows: replaceExisting,
      );
      await _mergeWarehouseBulkEntries(
        warehouseId: warehouseId,
        remoteRows: warehouseBulkEntryRows,
        pruneMissingSyncedRows: replaceExisting,
      );
      await _mergeWarehouseInventoryEvents(
        warehouseId: warehouseId,
        remoteRows: warehouseInventoryEventRows,
        pruneMissingSyncedRows: replaceExisting,
      );

      await _database.saveSyncCheckpoint(
        accountId: accountId,
        checkpointKey: 'production_inventory_full_pull',
        warehouseId: warehouseId,
        lastSyncedAt: syncedAt,
      );
    });
  }

  Future<void> mergeWarehouseChanges({
    required String accountId,
    required String warehouseId,
    required ProductionInventorySyncSnapshot snapshot,
    required DateTime syncedAt,
    void Function(String tableName)? onTableSaving,
  }) {
    return replaceWarehouseSnapshot(
      accountId: accountId,
      warehouseId: warehouseId,
      snapshot: snapshot,
      syncedAt: syncedAt,
      onTableSaving: onTableSaving,
      replaceExisting: false,
    );
  }

  String _stringValue(dynamic value, {String fallback = ''}) {
    final String normalized = value?.toString() ?? fallback;
    return normalized;
  }

  String? _nullableString(dynamic value) {
    final String normalized = value?.toString().trim() ?? '';
    return normalized.isEmpty ? null : normalized;
  }

  int _intValue(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  double _doubleValue(dynamic value) {
    if (value is double) {
      return value;
    }
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  bool _boolValue(dynamic value, {required bool fallback}) {
    if (value is bool) {
      return value;
    }
    if (value is num) {
      return value != 0;
    }
    final String normalized = value?.toString().trim().toLowerCase() ?? '';
    if (normalized == 'true' || normalized == '1') {
      return true;
    }
    if (normalized == 'false' || normalized == '0') {
      return false;
    }
    return fallback;
  }

  DateTime? _dateTimeValue(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is DateTime) {
      return value;
    }
    return DateTime.tryParse(value.toString());
  }

  Future<void> _mergeWarehouseStorageZoneGroups({
    required String warehouseId,
    required List<db.WarehouseStorageZoneGroupsCompanion> remoteRows,
    bool pruneMissingSyncedRows = true,
  }) async {
    final Set<String> dirtyIds =
        await (_database.select(_database.warehouseStorageZoneGroups)..where(
              (db.$WarehouseStorageZoneGroupsTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.isSynced.equals(false),
            ))
            .get()
            .then(
              (List<db.WarehouseStorageZoneGroup> rows) => rows
                  .map((db.WarehouseStorageZoneGroup row) => row.id)
                  .toSet(),
            );
    final Set<String> remoteIds = remoteRows
        .map((db.WarehouseStorageZoneGroupsCompanion row) => row.id.value)
        .toSet();

    for (final db.WarehouseStorageZoneGroupsCompanion row in remoteRows) {
      if (dirtyIds.contains(row.id.value)) {
        continue;
      }
      await _database
          .into(_database.warehouseStorageZoneGroups)
          .insertOnConflictUpdate(row);
    }

    if (!pruneMissingSyncedRows) {
      return;
    }

    final deleteStatement =
        _database.delete(_database.warehouseStorageZoneGroups)..where(
          (db.$WarehouseStorageZoneGroupsTable table) =>
              table.warehouseId.equals(warehouseId) &
              table.isSynced.equals(true) &
              (remoteIds.isEmpty
                  ? const Constant(true)
                  : table.id.isNotIn(remoteIds)),
        );
    await deleteStatement.go();
  }

  Future<void> _mergeWarehouseStorageBins({
    required String warehouseId,
    required List<db.WarehouseStorageBinsCompanion> remoteRows,
    bool pruneMissingSyncedRows = true,
  }) async {
    final Set<String> dirtyIds =
        await (_database.select(_database.warehouseStorageBins)..where(
              (db.$WarehouseStorageBinsTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.isSynced.equals(false),
            ))
            .get()
            .then(
              (List<db.WarehouseStorageBin> rows) =>
                  rows.map((db.WarehouseStorageBin row) => row.id).toSet(),
            );
    final Set<String> remoteIds = remoteRows
        .map((db.WarehouseStorageBinsCompanion row) => row.id.value)
        .toSet();

    for (final db.WarehouseStorageBinsCompanion row in remoteRows) {
      if (dirtyIds.contains(row.id.value)) {
        continue;
      }
      await _database
          .into(_database.warehouseStorageBins)
          .insertOnConflictUpdate(row);
    }

    if (!pruneMissingSyncedRows) {
      return;
    }

    final deleteStatement = _database.delete(_database.warehouseStorageBins)
      ..where(
        (db.$WarehouseStorageBinsTable table) =>
            table.warehouseId.equals(warehouseId) &
            table.isSynced.equals(true) &
            (remoteIds.isEmpty
                ? const Constant(true)
                : table.id.isNotIn(remoteIds)),
      );
    await deleteStatement.go();
  }

  Future<void> _mergeWarehouseBulkEntries({
    required String warehouseId,
    required List<db.WarehouseBulkEntriesCompanion> remoteRows,
    bool pruneMissingSyncedRows = true,
  }) async {
    final Set<String> dirtyIds =
        await (_database.select(_database.warehouseBulkEntries)..where(
              (db.$WarehouseBulkEntriesTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.isSynced.equals(false),
            ))
            .get()
            .then(
              (List<db.WarehouseBulkEntry> rows) =>
                  rows.map((db.WarehouseBulkEntry row) => row.id).toSet(),
            );
    final Set<String> remoteIds = remoteRows
        .map((db.WarehouseBulkEntriesCompanion row) => row.id.value)
        .toSet();

    for (final db.WarehouseBulkEntriesCompanion row in remoteRows) {
      if (dirtyIds.contains(row.id.value)) {
        continue;
      }
      await _database
          .into(_database.warehouseBulkEntries)
          .insertOnConflictUpdate(row);
    }

    if (!pruneMissingSyncedRows) {
      return;
    }

    final deleteStatement = _database.delete(_database.warehouseBulkEntries)
      ..where(
        (db.$WarehouseBulkEntriesTable table) =>
            table.warehouseId.equals(warehouseId) &
            table.isSynced.equals(true) &
            (remoteIds.isEmpty
                ? const Constant(true)
                : table.id.isNotIn(remoteIds)),
      );
    await deleteStatement.go();
  }

  Future<void> _mergeWarehouseInventoryEvents({
    required String warehouseId,
    required List<db.WarehouseInventoryEventsCompanion> remoteRows,
    bool pruneMissingSyncedRows = true,
  }) async {
    final Set<String> dirtyIds =
        await (_database.select(_database.warehouseInventoryEvents)..where(
              (db.$WarehouseInventoryEventsTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.isSynced.equals(false),
            ))
            .get()
            .then(
              (List<db.WarehouseInventoryEvent> rows) =>
                  rows.map((db.WarehouseInventoryEvent row) => row.id).toSet(),
            );
    final Set<String> remoteIds = remoteRows
        .map((db.WarehouseInventoryEventsCompanion row) => row.id.value)
        .toSet();

    for (final db.WarehouseInventoryEventsCompanion row in remoteRows) {
      if (dirtyIds.contains(row.id.value)) {
        continue;
      }
      await _database
          .into(_database.warehouseInventoryEvents)
          .insertOnConflictUpdate(row);
    }

    if (!pruneMissingSyncedRows) {
      return;
    }

    final deleteStatement = _database.delete(_database.warehouseInventoryEvents)
      ..where(
        (db.$WarehouseInventoryEventsTable table) =>
            table.warehouseId.equals(warehouseId) &
            table.isSynced.equals(true) &
            (remoteIds.isEmpty
                ? const Constant(true)
                : table.id.isNotIn(remoteIds)),
      );
    await deleteStatement.go();
  }

  String _variantColor(Map<String, dynamic> row) {
    final dynamic fabricTypeRelation = row['fabric_types'];
    if (fabricTypeRelation is Map<String, dynamic>) {
      final dynamic colorRelation = fabricTypeRelation['colors'];
      if (colorRelation is Map<String, dynamic>) {
        final String? colorName = _nullableString(colorRelation['name']);
        if (colorName != null) {
          return colorName;
        }
      }
    }
    return _stringValue(row['color']);
  }

  String _variantSize(Map<String, dynamic> row) {
    final dynamic sizeRelation = row['sizes'];
    if (sizeRelation is Map<String, dynamic>) {
      final String? prefix = _nullableString(sizeRelation['prefix']);
      if (prefix != null) {
        return prefix;
      }
      final String? name = _nullableString(sizeRelation['name']);
      if (name != null) {
        return name;
      }
    }
    return _stringValue(row['size']);
  }

  String _stringifiedMetadata(dynamic value) {
    if (value == null) {
      return '{}';
    }
    if (value is String) {
      return value;
    }
    return jsonEncode(value);
  }
}
