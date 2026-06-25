import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart'
    as db;
import 'package:production_inventory_system/features/production/0_data/models/production_cutting_job.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_item_timeline_event.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_item_stage_summary.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_order_detail.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_order_summary.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_order_upsert_input.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_packing_temp_bin.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_rejected_item.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_stage_rejection_panel.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_stage_queue_item.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_sync_queue_entry.dart';
import 'package:production_inventory_system/features/production/0_data/data_sources/production_order_remote_data_source.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_unit_item.dart';
import 'package:production_inventory_system/features/production/0_data/models/warehouse_line_record.dart';
import 'package:production_inventory_system/features/production/1_domain/entities/production_stage_board_snapshot.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_line_job_record.dart';

class ProductionOrderLocalDataSource {
  const ProductionOrderLocalDataSource({required db.AppLocalDatabase database})
    : _database = database;

  final db.AppLocalDatabase _database;
  static const String actionCompleteOrderLinesStage =
      'complete_order_lines_stage';
  static const String actionAssignWarehouseLine = 'assign_warehouse_line';
  static const String actionReleaseWarehouseLine = 'release_warehouse_line';
  static const String actionHoldProductionItem = 'hold_production_item';
  static const String actionSendProductionItemToStain =
      'send_production_item_to_stain';
  static const String actionReturnProductionItemFromStain =
      'return_production_item_from_stain';
  static const String actionRejectProductionItemFromStain =
      'reject_production_item_from_stain';
  static const String actionInspectProductionQcItem =
      'inspect_production_qc_item';
  static const String actionCompleteRedoProductionItem =
      'complete_redo_production_item';
  static const String actionRejectProductionStageItem =
      'reject_production_stage_item';
  static const String actionResizeRejectedItem = 'resize_rejected_item';
  static const String actionRecutRejectedItem = 'recut_rejected_item';
  static const String actionCombineRejectedItems = 'combine_rejected_items';
  static const String actionScrapRejectedItem = 'scrap_rejected_item';
  static const String actionPassRemainingQcStage = 'pass_remaining_qc_stage';
  static const String actionResolveHeldItem = 'resolve_held_item';
  static const String actionPackProductionItemIntoOpenBin =
      'pack_production_item_into_open_bin';
  static const String actionStagePackingItemInTempBin =
      'stage_packing_item_in_temp_bin';
  static const String actionStartCuttingDetails = 'start_cutting_details';
  static const String actionCompleteCuttingItem = 'complete_cutting_item';
  static const String actionCloseCuttingJobShort = 'close_cutting_job_short';
  static const String actionCreateProductionOrder = 'create_production_order';
  static const String actionTransferPackingTempBinToOpenBin =
      'transfer_packing_temp_bin_to_open_bin';
  static const List<String> _localFirstProductionActions = <String>[
    actionStartCuttingDetails,
    actionCompleteCuttingItem,
    actionCloseCuttingJobShort,
    actionCompleteOrderLinesStage,
    actionAssignWarehouseLine,
    actionCreateProductionOrder,
    actionHoldProductionItem,
    actionSendProductionItemToStain,
    actionInspectProductionQcItem,
    actionCompleteRedoProductionItem,
    actionRejectProductionStageItem,
    actionResizeRejectedItem,
    actionRecutRejectedItem,
    actionCombineRejectedItems,
    actionScrapRejectedItem,
    actionPassRemainingQcStage,
    actionResolveHeldItem,
    actionStagePackingItemInTempBin,
    actionTransferPackingTempBinToOpenBin,
  ];
  static const int _dirtyRowSyncChunkRowLimit = 100;
  static const int _dirtyRowSyncChunkByteLimit = 256000;

  Future<bool> productionOrderNumberExistsLocal({
    required String warehouseId,
    required String poNumber,
    String? excludeOrderId,
  }) async {
    final String normalizedPoNumber = poNumber.trim().toLowerCase();
    if (normalizedPoNumber.isEmpty) {
      return false;
    }

    final List<db.ProductionOrder> rows =
        await (_database.select(_database.productionOrders)..where(
              (db.$ProductionOrdersTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .get();
    return rows.any((db.ProductionOrder row) {
      if (excludeOrderId != null && row.id == excludeOrderId) {
        return false;
      }
      return row.poNumber.trim().toLowerCase() == normalizedPoNumber;
    });
  }

  Future<String> createProductionOrderLocal({
    required String accountId,
    required ProductionOrderUpsertInput input,
  }) async {
    final DateTime now = DateTime.now();
    final String orderId = _localUuid();
    final int totalQuantity = input.lines.fold<int>(
      0,
      (int total, ProductionOrderLineUpsertInput line) => total + line.quantity,
    );

    await _database.transaction(() async {
      await _database
          .into(_database.productionOrders)
          .insert(
            db.ProductionOrdersCompanion.insert(
              id: orderId,
              poNumber: input.poNumber.trim(),
              customerName: input.customerName.trim(),
              dueDate: input.dueDate,
              customerReference: Value(
                input.customerReference?.trim().isEmpty == true
                    ? null
                    : input.customerReference?.trim(),
              ),
              priority: Value(input.priority),
              status: Value(input.status),
              notes: Value(
                input.notes?.trim().isEmpty == true
                    ? null
                    : input.notes?.trim(),
              ),
              totalQuantity: Value(totalQuantity),
              createdAt: Value(now),
              updatedAt: Value(now),
              createdBy: Value(accountId),
              warehouseId: Value(input.warehouseId),
              isSynced: const Value(false),
              syncAction: const Value(actionCreateProductionOrder),
              localUpdatedAt: Value(now),
            ),
          );

      for (int index = 0; index < input.lines.length; index += 1) {
        final ProductionOrderLineUpsertInput line = input.lines[index];
        await _database
            .into(_database.productionOrderDetails)
            .insert(
              db.ProductionOrderDetailsCompanion.insert(
                id: _localUuid(),
                productionOrderId: orderId,
                lineNumber: index + 1,
                productVariantId: line.productVariantId,
                requestedQuantity: Value(line.quantity),
                notes: Value(
                  line.notes?.trim().isEmpty == true
                      ? null
                      : line.notes?.trim(),
                ),
                createdAt: Value(now),
                updatedAt: Value(now),
                createdBy: Value(accountId),
                currentStageCode: const Value(null),
                currentStageStatus: const Value(null),
                isSynced: const Value(false),
                syncAction: const Value(actionCreateProductionOrder),
                localUpdatedAt: Value(now),
              ),
            );
      }
    });

    return orderId;
  }

  Future<void> replaceOfflineSnapshot({
    required String accountId,
    required String warehouseId,
    required List<ProductionOrderDetail> orders,
    required List<ProductionUnitItem> items,
    required List<WarehouseLineRecord> warehouseLineRecords,
    required List<WarehouseLineJobRecord> warehouseLineJobs,
    required DateTime syncedAt,
  }) async {
    final Map<String, String> detailOrderIds = <String, String>{};
    final Map<String, String> detailVariantIds = <String, String>{};
    final Map<String, _VariantSnapshot> variantsById =
        <String, _VariantSnapshot>{};
    final Map<String, _StageSnapshot> stagesById = <String, _StageSnapshot>{};

    final List<db.ProductionOrdersCompanion> orderRows =
        <db.ProductionOrdersCompanion>[];
    final List<db.ProductionOrderDetailsCompanion> detailRows =
        <db.ProductionOrderDetailsCompanion>[];

    for (final ProductionOrderDetail order in orders) {
      orderRows.add(
        db.ProductionOrdersCompanion.insert(
          id: order.id,
          poNumber: order.poNumber,
          customerName: order.customerName,
          dueDate: order.dueDate,
          customerReference: Value(order.customerReference),
          priority: Value(order.priority),
          status: Value(order.status),
          notes: Value(order.notes),
          totalQuantity: Value(order.totalQuantity),
          warehouseId: Value(warehouseId),
          isSynced: const Value(true),
          syncAction: const Value(null),
          updatedAt: Value(syncedAt),
          localUpdatedAt: Value(syncedAt),
          lastSyncedAt: Value(syncedAt),
        ),
      );

      for (final ProductionOrderLineDetail line in order.lines) {
        detailOrderIds[line.id] = order.id;
        detailVariantIds[line.id] = line.productVariantId;
        variantsById[line.productVariantId] =
            (variantsById[line.productVariantId] ??
                    const _VariantSnapshot.empty())
                .merge(_VariantSnapshot.fromLine(line));
        if (line.productionStageId != null &&
            line.productionStageId!.trim().isNotEmpty) {
          stagesById[line.productionStageId!] = _StageSnapshot(
            id: line.productionStageId!,
            code: _normalizeStageValue(
              line.stageStatus ?? line.assignedStage ?? '',
            ),
            name: line.assignedStage ?? line.stageStatus ?? '',
          );
        }

        detailRows.add(
          db.ProductionOrderDetailsCompanion.insert(
            id: line.id,
            productionOrderId: order.id,
            lineNumber: line.lineNumber,
            productVariantId: line.productVariantId,
            requestedQuantity: Value(line.requestedQuantity),
            notes: Value(line.notes),
            warehouseLineId: Value(line.warehouseLineId),
            assignedStage: Value(line.assignedStage),
            stageStatus: Value(line.stageStatus),
            currentStageId: Value(line.productionStageId),
            currentStageCode: Value(
              _normalizeStageValue(
                line.stageStatus ?? line.assignedStage ?? '',
              ),
            ),
            currentStageStatus: Value(line.stageStatus),
            packedQuantity: Value(line.packedQuantity),
            isSynced: const Value(true),
            syncAction: const Value(null),
            updatedAt: Value(syncedAt),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          ),
        );
      }
    }

    final List<db.ProductionItemsCompanion> itemRows =
        <db.ProductionItemsCompanion>[];
    for (final ProductionUnitItem item in items) {
      itemRows.add(
        db.ProductionItemsCompanion.insert(
          id: item.id,
          productionOrderId: detailOrderIds[item.productionOrderDetailId] ?? '',
          productionOrderDetailId: item.productionOrderDetailId,
          productVariantId:
              detailVariantIds[item.productionOrderDetailId] ?? '',
          unitNumber: item.unitNumber,
          status: Value(item.status),
          isHold: Value(item.isHold),
          holdReason: Value(item.holdReason),
          currentStageId: Value(item.currentStageId),
          currentStageCode: Value(item.currentStageCode),
          currentStageName: Value(item.currentStageName),
          warehouseLineId: Value(item.warehouseLineId),
          createdAt: Value(syncedAt),
          updatedAt: Value(syncedAt),
          warehouseId: Value(warehouseId),
          serialCode: Value(item.serialCode),
          isRedo: Value(item.isRedo),
          isSynced: const Value(true),
          syncAction: const Value(null),
          localUpdatedAt: Value(syncedAt),
          lastSyncedAt: Value(syncedAt),
        ),
      );
    }

    final List<db.WarehouseLinesCompanion> warehouseLineRows =
        warehouseLineRecords
            .map((WarehouseLineRecord record) {
              if (record.productionStageId != null &&
                  record.productionStageId!.trim().isNotEmpty) {
                stagesById[record.productionStageId!] = _StageSnapshot(
                  id: record.productionStageId!,
                  code: _normalizeStageValue(
                    record.stageCode ?? record.stageName ?? '',
                  ),
                  name: record.stageName ?? '',
                );
              }
              return db.WarehouseLinesCompanion.insert(
                id: record.id,
                warehouseId: record.warehouseId,
                name: record.name,
                createdAt: Value(record.createdAt),
                updatedAt: Value(record.updatedAt),
                createdBy: Value(record.createdBy),
                productionStageId: Value(record.productionStageId),
                isSynced: const Value(true),
                syncAction: const Value(null),
                localUpdatedAt: Value(syncedAt),
                lastSyncedAt: Value(syncedAt),
              );
            })
            .toList(growable: false);

    final List<db.WarehouseLineJobsCompanion> warehouseLineJobRows =
        warehouseLineJobs
            .map((WarehouseLineJobRecord record) {
              return db.WarehouseLineJobsCompanion.insert(
                id: record.id,
                warehouseId: record.warehouseId,
                warehouseLineId: record.warehouseLineId,
                productionOrderId: record.productionOrderId,
                productionOrderDetailId: record.productionOrderDetailId,
                stageCode: Value(record.stageCode),
                stageName: Value(record.stageName),
                stageStatus: Value(record.stageStatus),
                quantity: Value(record.quantity),
                startedAt: Value(record.startedAt),
                completedAt: Value(record.completedAt),
                status: Value(record.status),
                createdAt: Value(record.startedAt),
                updatedAt: Value(record.completedAt ?? syncedAt),
                isSynced: const Value(true),
                syncAction: const Value(null),
                localUpdatedAt: Value(syncedAt),
                lastSyncedAt: Value(syncedAt),
              );
            })
            .toList(growable: false);

    final List<db.ProductVariantsCompanion> variantRows = variantsById.values
        .map((_VariantSnapshot variant) {
          return db.ProductVariantsCompanion.insert(
            id: variant.id,
            productId: variant.productId,
            sku: variant.sku,
            color: variant.color,
            size: variant.size,
            unit: Value(variant.unit),
            isSynced: const Value(true),
            syncAction: const Value(null),
            updatedAt: Value(syncedAt),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          );
        })
        .toList(growable: false);

    final List<db.ProductsCompanion> productRows = variantsById.values
        .map((_VariantSnapshot variant) {
          return db.ProductsCompanion.insert(
            id: variant.productId,
            productCode: variant.productCode,
            productName: variant.productName,
            warehouseId: Value(warehouseId),
            isSynced: const Value(true),
            syncAction: const Value(null),
            updatedAt: Value(syncedAt),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          );
        })
        .toList(growable: false);

    final List<db.ProductionStagesCompanion> stageRows = stagesById.values
        .where(
          (_StageSnapshot stage) =>
              stage.id.trim().isNotEmpty && stage.code.trim().isNotEmpty,
        )
        .map((_StageSnapshot stage) {
          return db.ProductionStagesCompanion.insert(
            id: stage.id,
            code: stage.code,
            name: stage.name.isEmpty ? stage.code : stage.name,
            isSynced: const Value(true),
            syncAction: const Value(null),
            updatedAt: Value(syncedAt),
            localUpdatedAt: Value(syncedAt),
            lastSyncedAt: Value(syncedAt),
          );
        })
        .toList(growable: false);

    await _database.transaction(() async {
      final List<db.ProductionOrder> existingOrders =
          await (_database.select(_database.productionOrders)..where(
                (db.$ProductionOrdersTable table) =>
                    table.warehouseId.equals(warehouseId),
              ))
              .get();
      final List<String> existingOrderIds = existingOrders
          .map((db.ProductionOrder order) => order.id)
          .toList(growable: false);

      await (_database.delete(_database.productionItems)..where(
            (db.$ProductionItemsTable table) =>
                table.warehouseId.equals(warehouseId),
          ))
          .go();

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

      await (_database.delete(_database.warehouseLineJobs)..where(
            (db.$WarehouseLineJobsTable table) =>
                table.warehouseId.equals(warehouseId),
          ))
          .go();

      await _database.batch((Batch batch) {
        batch.insertAllOnConflictUpdate(_database.products, productRows);
        batch.insertAllOnConflictUpdate(_database.productVariants, variantRows);
        batch.insertAllOnConflictUpdate(_database.productionStages, stageRows);
        batch.insertAll(_database.productionOrders, orderRows);
        batch.insertAll(_database.productionOrderDetails, detailRows);
        batch.insertAll(_database.productionItems, itemRows);
        batch.insertAll(_database.warehouseLines, warehouseLineRows);
        batch.insertAll(_database.warehouseLineJobs, warehouseLineJobRows);
      });

      await _database.saveSyncCheckpoint(
        accountId: accountId,
        checkpointKey: 'production_phase_2a_snapshot',
        warehouseId: warehouseId,
        lastSyncedAt: syncedAt,
      );
    });
  }

  Future<List<ProductionOrderSummary>> fetchProductionOrders({
    required String warehouseId,
  }) async {
    final List<ProductionOrderDetail> orders =
        await fetchProductionOrdersWithDetails(warehouseId: warehouseId);
    return orders
        .map(
          (ProductionOrderDetail order) => ProductionOrderSummary(
            id: order.id,
            poNumber: order.poNumber,
            customerName: order.customerName,
            priority: order.priority,
            status: order.status,
            dueDate: order.dueDate,
            totalQuantity: order.totalQuantity,
            createdAt: order.dueDate,
          ),
        )
        .toList(growable: false);
  }

  Future<List<ProductionOrderDetail>> fetchProductionOrdersWithDetails({
    required String warehouseId,
  }) async {
    final orderQuery = _database.select(_database.productionOrders)
      ..where(
        (db.$ProductionOrdersTable table) =>
            table.warehouseId.equals(warehouseId),
      )
      ..orderBy(<OrderingTerm Function(db.$ProductionOrdersTable)>[
        (db.$ProductionOrdersTable table) =>
            OrderingTerm.asc(table.localUpdatedAt),
        (db.$ProductionOrdersTable table) => OrderingTerm.asc(table.id),
      ]);
    final List<db.ProductionOrder> orderRows = await orderQuery.get();
    if (orderRows.isEmpty) {
      return const <ProductionOrderDetail>[];
    }

    final List<String> orderIds = orderRows
        .map((db.ProductionOrder order) => order.id)
        .toList(growable: false);

    final List<db.ProductionOrderDetail> detailRows =
        await (_database.select(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.productionOrderId.isIn(orderIds),
            ))
            .get();

    final Set<String> variantIds = detailRows
        .map((db.ProductionOrderDetail detail) => detail.productVariantId)
        .toSet();
    final List<db.ProductVariant> variantRows = variantIds.isEmpty
        ? const <db.ProductVariant>[]
        : await (_database.select(_database.productVariants)..where(
                (db.$ProductVariantsTable table) => table.id.isIn(variantIds),
              ))
              .get();
    final Map<String, db.ProductVariant> variantsById =
        <String, db.ProductVariant>{
          for (final db.ProductVariant variant in variantRows)
            variant.id: variant,
        };

    final Set<String> productIds = variantRows
        .map((db.ProductVariant variant) => variant.productId)
        .toSet();
    final List<db.Product> productRows = productIds.isEmpty
        ? const <db.Product>[]
        : await (_database.select(_database.products)
                ..where((db.$ProductsTable table) => table.id.isIn(productIds)))
              .get();
    final Map<String, db.Product> productsById = <String, db.Product>{
      for (final db.Product product in productRows) product.id: product,
    };

    final List<db.ProductionItem> itemRows =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .get();
    final Map<String, List<db.ProductionItem>> itemsByDetailId =
        <String, List<db.ProductionItem>>{};
    for (final db.ProductionItem item in itemRows) {
      itemsByDetailId
          .putIfAbsent(
            item.productionOrderDetailId,
            () => <db.ProductionItem>[],
          )
          .add(item);
    }

    final Map<String, List<ProductionOrderLineDetail>> linesByOrderId =
        <String, List<ProductionOrderLineDetail>>{};

    for (final db.ProductionOrderDetail detail in detailRows) {
      final db.ProductVariant? variant = variantsById[detail.productVariantId];
      final db.Product? product = variant == null
          ? null
          : productsById[variant.productId];
      final List<db.ProductionItem> detailItems =
          itemsByDetailId[detail.id] ?? const <db.ProductionItem>[];

      linesByOrderId
          .putIfAbsent(
            detail.productionOrderId,
            () => <ProductionOrderLineDetail>[],
          )
          .add(
            ProductionOrderLineDetail(
              id: detail.id,
              lineNumber: detail.lineNumber,
              productVariantId: detail.productVariantId,
              warehouseId: warehouseId,
              productionStageId: detail.currentStageId,
              fabricId: null,
              fabricName: null,
              warehouseLineId: detail.warehouseLineId,
              assignedStage: detail.assignedStage,
              stageStatus: detail.stageStatus,
              nextStageAssignedLineId: null,
              nextStageAssignedLineName: null,
              nextStageAssignedQuantity: 0,
              nextStageName: null,
              requestedQuantity: detail.requestedQuantity,
              actualQuantity: detailItems.length,
              packedQuantity: detail.packedQuantity,
              generatedItemCount: detailItems.length,
              heldQuantity: detailItems
                  .where((db.ProductionItem item) => item.isHold)
                  .length,
              totalQuantity: detail.requestedQuantity,
              productName: product?.productName ?? 'Unnamed Product',
              productCode: product?.productCode ?? '',
              sku: variant?.sku ?? '',
              color: variant?.color ?? '',
              size: variant?.size ?? '',
              unit: variant?.unit ?? 'pcs',
              quantity: detail.requestedQuantity,
              notes: detail.notes,
            ),
          );
    }

    for (final List<ProductionOrderLineDetail> lines in linesByOrderId.values) {
      lines.sort(
        (ProductionOrderLineDetail left, ProductionOrderLineDetail right) =>
            left.lineNumber.compareTo(right.lineNumber),
      );
    }

    orderRows.sort((db.ProductionOrder left, db.ProductionOrder right) {
      final int dueDateComparison = left.dueDate.compareTo(right.dueDate);
      if (dueDateComparison != 0) {
        return dueDateComparison;
      }
      return left.poNumber.compareTo(right.poNumber);
    });

    return orderRows
        .map(
          (db.ProductionOrder order) => ProductionOrderDetail(
            id: order.id,
            poNumber: order.poNumber,
            customerReference: order.customerReference,
            customerName: order.customerName,
            priority: order.priority,
            status: order.status,
            dueDate: order.dueDate,
            notes: order.notes,
            totalQuantity: order.totalQuantity,
            lines:
                linesByOrderId[order.id] ?? const <ProductionOrderLineDetail>[],
          ),
        )
        .toList(growable: false);
  }

  Future<List<ProductionOrderDetail>>
  _fetchProductionOrdersWithDetailsWithoutItems({
    required String warehouseId,
  }) async {
    final orderQuery = _database.select(_database.productionOrders)
      ..where(
        (db.$ProductionOrdersTable table) =>
            table.warehouseId.equals(warehouseId),
      )
      ..orderBy(<OrderingTerm Function(db.$ProductionOrdersTable)>[
        (db.$ProductionOrdersTable table) =>
            OrderingTerm.asc(table.localUpdatedAt),
        (db.$ProductionOrdersTable table) => OrderingTerm.asc(table.id),
      ]);
    final List<db.ProductionOrder> orderRows = await orderQuery.get();
    if (orderRows.isEmpty) {
      return const <ProductionOrderDetail>[];
    }

    final List<String> orderIds = orderRows
        .map((db.ProductionOrder order) => order.id)
        .toList(growable: false);

    final List<db.ProductionOrderDetail> detailRows =
        await (_database.select(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.productionOrderId.isIn(orderIds),
            ))
            .get();

    final Set<String> variantIds = detailRows
        .map((db.ProductionOrderDetail detail) => detail.productVariantId)
        .toSet();
    final List<db.ProductVariant> variantRows = variantIds.isEmpty
        ? const <db.ProductVariant>[]
        : await (_database.select(_database.productVariants)..where(
                (db.$ProductVariantsTable table) => table.id.isIn(variantIds),
              ))
              .get();
    final Map<String, db.ProductVariant> variantsById =
        <String, db.ProductVariant>{
          for (final db.ProductVariant variant in variantRows)
            variant.id: variant,
        };

    final Set<String> productIds = variantRows
        .map((db.ProductVariant variant) => variant.productId)
        .toSet();
    final List<db.Product> productRows = productIds.isEmpty
        ? const <db.Product>[]
        : await (_database.select(_database.products)
                ..where((db.$ProductsTable table) => table.id.isIn(productIds)))
              .get();
    final Map<String, db.Product> productsById = <String, db.Product>{
      for (final db.Product product in productRows) product.id: product,
    };

    final Map<String, List<ProductionOrderLineDetail>> linesByOrderId =
        <String, List<ProductionOrderLineDetail>>{};

    for (final db.ProductionOrderDetail detail in detailRows) {
      final db.ProductVariant? variant = variantsById[detail.productVariantId];
      final db.Product? product = variant == null
          ? null
          : productsById[variant.productId];

      linesByOrderId
          .putIfAbsent(
            detail.productionOrderId,
            () => <ProductionOrderLineDetail>[],
          )
          .add(
            ProductionOrderLineDetail(
              id: detail.id,
              lineNumber: detail.lineNumber,
              productVariantId: detail.productVariantId,
              warehouseId: warehouseId,
              productionStageId: detail.currentStageId,
              fabricId: null,
              fabricName: null,
              warehouseLineId: detail.warehouseLineId,
              assignedStage: detail.assignedStage,
              stageStatus: detail.stageStatus,
              nextStageAssignedLineId: null,
              nextStageAssignedLineName: null,
              nextStageAssignedQuantity: 0,
              nextStageName: null,
              requestedQuantity: detail.requestedQuantity,
              actualQuantity: 0,
              packedQuantity: detail.packedQuantity,
              generatedItemCount: 0,
              heldQuantity: 0,
              totalQuantity: detail.requestedQuantity,
              productName: product?.productName ?? 'Unnamed Product',
              productCode: product?.productCode ?? '',
              sku: variant?.sku ?? '',
              color: variant?.color ?? '',
              size: variant?.size ?? '',
              unit: variant?.unit ?? 'pcs',
              quantity: detail.requestedQuantity,
              notes: detail.notes,
            ),
          );
    }

    for (final List<ProductionOrderLineDetail> lines in linesByOrderId.values) {
      lines.sort(
        (ProductionOrderLineDetail left, ProductionOrderLineDetail right) =>
            left.lineNumber.compareTo(right.lineNumber),
      );
    }

    orderRows.sort((db.ProductionOrder left, db.ProductionOrder right) {
      final int dueDateComparison = left.dueDate.compareTo(right.dueDate);
      if (dueDateComparison != 0) {
        return dueDateComparison;
      }
      return left.poNumber.compareTo(right.poNumber);
    });

    return orderRows
        .map(
          (db.ProductionOrder order) => ProductionOrderDetail(
            id: order.id,
            poNumber: order.poNumber,
            customerReference: order.customerReference,
            customerName: order.customerName,
            priority: order.priority,
            status: order.status,
            dueDate: order.dueDate,
            notes: order.notes,
            totalQuantity: order.totalQuantity,
            lines:
                linesByOrderId[order.id] ?? const <ProductionOrderLineDetail>[],
          ),
        )
        .toList(growable: false);
  }

  Future<ProductionOrderDetail> fetchProductionOrderById({
    required String orderId,
  }) async {
    final db.ProductionOrder? order =
        await (_database.select(_database.productionOrders)..where(
              (db.$ProductionOrdersTable table) => table.id.equals(orderId),
            ))
            .getSingleOrNull();
    if (order == null) {
      throw StateError('Production order is not available offline.');
    }

    final List<ProductionOrderDetail> orders =
        await fetchProductionOrdersWithDetails(
          warehouseId: order.warehouseId ?? '',
        );
    return orders.firstWhere(
      (ProductionOrderDetail item) => item.id == orderId,
      orElse: () =>
          throw StateError('Production order is not available offline.'),
    );
  }

  Future<List<ProductionUnitItem>> fetchProductionItemsForDetails({
    required List<String> detailIds,
  }) async {
    if (detailIds.isEmpty) {
      return const <ProductionUnitItem>[];
    }

    final List<db.ProductionItem> rows =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.productionOrderDetailId.isIn(detailIds) &
                  table.isDeleted.equals(false),
            ))
            .get();

    rows.sort((db.ProductionItem left, db.ProductionItem right) {
      final int detailComparison = left.productionOrderDetailId.compareTo(
        right.productionOrderDetailId,
      );
      if (detailComparison != 0) {
        return detailComparison;
      }
      return left.unitNumber.compareTo(right.unitNumber);
    });

    return rows.map(_mapProductionUnitItem).toList(growable: false);
  }

  Future<List<ProductionUnitItem>> fetchProductionItemsForDetail({
    required String detailId,
  }) {
    return fetchProductionItemsForDetails(detailIds: <String>[detailId]);
  }

  Future<List<ProductionRejectedItem>> fetchRejectedItems({
    required String warehouseId,
  }) async {
    final List<db.ProductionItem> rejectedItemRows =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.status.equals('rejected') &
                  table.isDeleted.equals(false),
            ))
            .get();
    if (rejectedItemRows.isEmpty) {
      return const <ProductionRejectedItem>[];
    }

    final Set<String> detailIds = rejectedItemRows
        .map((db.ProductionItem row) => row.productionOrderDetailId)
        .toSet();
    final Set<String> productionItemIds = rejectedItemRows
        .map((db.ProductionItem row) => row.id)
        .toSet();
    final List<db.ProductionOrderDetail> detailRows =
        await (_database.select(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.id.isIn(detailIds),
            ))
            .get();
    final Map<String, db.ProductionOrderDetail> detailsById =
        <String, db.ProductionOrderDetail>{
          for (final db.ProductionOrderDetail row in detailRows) row.id: row,
        };

    final Set<String> orderIds = detailRows
        .map((db.ProductionOrderDetail row) => row.productionOrderId)
        .toSet();
    final List<db.ProductionOrder> orderRows =
        await (_database.select(_database.productionOrders)..where(
              (db.$ProductionOrdersTable table) => table.id.isIn(orderIds),
            ))
            .get();
    final Map<String, db.ProductionOrder> ordersById =
        <String, db.ProductionOrder>{
          for (final db.ProductionOrder row in orderRows) row.id: row,
        };

    final Set<String> variantIds = detailRows
        .map((db.ProductionOrderDetail row) => row.productVariantId)
        .toSet();
    final List<db.ProductVariant> variantRows =
        await (_database.select(_database.productVariants)..where(
              (db.$ProductVariantsTable table) => table.id.isIn(variantIds),
            ))
            .get();
    final Map<String, db.ProductVariant> variantsById =
        <String, db.ProductVariant>{
          for (final db.ProductVariant row in variantRows) row.id: row,
        };

    final Set<String> productIds = variantRows
        .map((db.ProductVariant row) => row.productId)
        .toSet();
    final List<db.Product> productRows = productIds.isEmpty
        ? const <db.Product>[]
        : await (_database.select(_database.products)
                ..where((db.$ProductsTable table) => table.id.isIn(productIds)))
              .get();
    final Map<String, db.Product> productsById = <String, db.Product>{
      for (final db.Product row in productRows) row.id: row,
    };
    final List<db.ProductionItemRejectedPanel> rejectedPanelRows =
        productionItemIds.isEmpty
        ? const <db.ProductionItemRejectedPanel>[]
        : await (_database.select(_database.productionItemRejectedPanels)
                ..where(
                  (db.$ProductionItemRejectedPanelsTable table) =>
                      table.productionItemId.isIn(productionItemIds),
                ))
              .get();
    final Map<String, List<db.ProductionItemRejectedPanel>>
    rejectedPanelsByItemId = <String, List<db.ProductionItemRejectedPanel>>{};
    for (final db.ProductionItemRejectedPanel row in rejectedPanelRows) {
      rejectedPanelsByItemId
          .putIfAbsent(
            row.productionItemId,
            () => <db.ProductionItemRejectedPanel>[],
          )
          .add(row);
    }
    final List<db.ProductionItemPanelRepair> panelRepairRows =
        productionItemIds.isEmpty
        ? const <db.ProductionItemPanelRepair>[]
        : await (_database.select(_database.productionItemPanelRepairs)..where(
                (db.$ProductionItemPanelRepairsTable table) =>
                    table.donorProductionItemId.isIn(productionItemIds),
              ))
              .get();
    final Map<String, List<db.ProductionItemPanelRepair>>
    panelRepairsByDonorItemId = <String, List<db.ProductionItemPanelRepair>>{};
    for (final db.ProductionItemPanelRepair row in panelRepairRows) {
      panelRepairsByDonorItemId
          .putIfAbsent(
            row.donorProductionItemId,
            () => <db.ProductionItemPanelRepair>[],
          )
          .add(row);
    }

    final List<ProductionRejectedItem> items = rejectedItemRows
        .map((db.ProductionItem row) {
          final db.ProductionOrderDetail? detail =
              detailsById[row.productionOrderDetailId];
          final db.ProductionOrder? order = detail == null
              ? null
              : ordersById[detail.productionOrderId];
          final db.ProductVariant? variant = detail == null
              ? null
              : variantsById[detail.productVariantId];
          final db.Product? product = variant == null
              ? null
              : productsById[variant.productId];
          final String color = variant?.color.trim() ?? '';
          final String size = variant?.size.trim() ?? '';
          final String variantLabel = [
            color,
            size,
          ].where((String value) => value.isNotEmpty).join(' / ');
          final List<String> rejectedPanels =
              (rejectedPanelsByItemId[row.id] ??
                      const <db.ProductionItemRejectedPanel>[])
                  .map((db.ProductionItemRejectedPanel panel) {
                    final String panelName = panel.panelName.trim();
                    if (panelName.isNotEmpty) {
                      return panelName;
                    }
                    return panel.panelCode;
                  })
                  .where((String value) => value.trim().isNotEmpty)
                  .toList(growable: false);
          final List<String> consumedDonorPanelKeys =
              (panelRepairsByDonorItemId[row.id] ??
                      const <db.ProductionItemPanelRepair>[])
                  .map((db.ProductionItemPanelRepair repair) {
                    final String panelKey = repair.panelKey.trim();
                    if (panelKey.isNotEmpty) {
                      return panelKey;
                    }
                    final String panelCode = repair.panelCode.trim();
                    if (panelCode.isNotEmpty) {
                      return panelCode;
                    }
                    return repair.panelName;
                  })
                  .where((String value) => value.trim().isNotEmpty)
                  .toList(growable: false);

          return ProductionRejectedItem(
            id: row.id,
            productionOrderId: row.productionOrderId,
            productionOrderDetailId: row.productionOrderDetailId,
            productId: product?.id,
            productVariantId: row.productVariantId,
            poNumber: order?.poNumber ?? '',
            customerName: order?.customerName ?? '',
            dueDate: order?.dueDate,
            lineNumber: detail?.lineNumber,
            unitNumber: row.unitNumber,
            sku: variant?.sku ?? '',
            productName: product?.productName ?? '',
            productCode: product?.productCode ?? '',
            sizeId: null,
            sizePrefix: size.isEmpty ? null : size,
            sizeName: size.isEmpty ? null : size,
            variantLabel: variantLabel,
            sourceStageCode: row.rejectedStageCode ?? row.currentStageCode,
            sourceStageName: row.rejectedStageName ?? row.currentStageName,
            status: row.status,
            rejectReason: row.rejectReason,
            rejectionStatus: row.rejectionStatus ?? '',
            rejectionResolutionNote: row.rejectionResolutionNote,
            rejectedPanels: rejectedPanels,
            consumedDonorPanelKeys: consumedDonorPanelKeys,
            rejectedAt: row.rejectedAt,
            isSynced: row.isSynced,
          );
        })
        .where((ProductionRejectedItem item) => item.isVisibleOnRejectedPage)
        .toList(growable: false);

    items.sort((ProductionRejectedItem left, ProductionRejectedItem right) {
      final DateTime leftTimestamp =
          left.rejectedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final DateTime rightTimestamp =
          right.rejectedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final int rejectedAtComparison = rightTimestamp.compareTo(leftTimestamp);
      if (rejectedAtComparison != 0) {
        return rejectedAtComparison;
      }
      return left.unitNumber?.compareTo(right.unitNumber ?? 0) ?? 0;
    });
    return items;
  }

  Future<List<ProductionItemTimelineEvent>> fetchProductionItemTimeline({
    required String productionItemId,
  }) async {
    final List<db.ProductionItemStageEvent> eventRows =
        await (_database.select(_database.productionItemStageEvents)
              ..where(
                (db.$ProductionItemStageEventsTable table) =>
                    table.productionItemId.equals(productionItemId) &
                    table.isDeleted.equals(false),
              )
              ..orderBy(
                <OrderingTerm Function(db.$ProductionItemStageEventsTable)>[
                  (db.$ProductionItemStageEventsTable table) =>
                      OrderingTerm.asc(table.createdAt),
                  (db.$ProductionItemStageEventsTable table) =>
                      OrderingTerm.asc(table.id),
                ],
              ))
            .get();

    return eventRows
        .map(
          (db.ProductionItemStageEvent row) => ProductionItemTimelineEvent(
            id: row.id,
            fromStageCode: row.fromStageCode,
            fromStageName: row.fromStageName,
            toStageCode: row.toStageCode,
            toStageName: row.toStageName,
            eventType: row.eventType,
            eventResult: row.eventResult,
            reason: row.reason,
            createdAt: row.createdAt,
          ),
        )
        .toList(growable: false);
  }

  Future<ProductionStageBoardSnapshot> fetchProductionStageBoardSummary({
    required String warehouseId,
    required String stage,
  }) async {
    final String normalizedStage = _normalizeStageValue(stage);
    if (<String>{
      'embroidery',
      'sewing',
      'qc',
      'printing',
    }.contains(normalizedStage)) {
      return _fetchSummaryBackedStageBoardSnapshot(
        warehouseId: warehouseId,
        normalizedStage: normalizedStage,
      );
    }

    final List<ProductionOrderDetail> orders =
        await fetchProductionOrdersWithDetails(warehouseId: warehouseId);
    if (orders.isEmpty) {
      return const ProductionStageBoardSnapshot(
        orders: <ProductionOrderDetail>[],
        itemsByDetailId: <String, List<ProductionUnitItem>>{},
        warehouseLines: <db.WarehouseLine>[],
        warehouseLineRecords: <WarehouseLineRecord>[],
        canViewProductionOrders: true,
        canUpdateProductionOrders: false,
      );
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

    final Set<String> stageIds = await _stageIdsForCode(normalizedStage);
    final List<ProductionOrderDetail> scopedOrders = <ProductionOrderDetail>[];
    for (final ProductionOrderDetail order in orders) {
      final List<ProductionOrderLineDetail> scopedLines = order.lines
          .where((ProductionOrderLineDetail line) {
            final List<ProductionUnitItem> detailItems =
                itemsByDetailId[line.id] ?? const <ProductionUnitItem>[];
            return _detailBelongsToLocalStage(
              line: line,
              detailItems: detailItems,
              normalizedStage: normalizedStage,
              stageIds: stageIds,
            );
          })
          .toList(growable: false);
      if (scopedLines.isNotEmpty) {
        scopedOrders.add(
          ProductionOrderDetail(
            id: order.id,
            poNumber: order.poNumber,
            customerReference: order.customerReference,
            customerName: order.customerName,
            priority: order.priority,
            status: order.status,
            dueDate: order.dueDate,
            notes: order.notes,
            totalQuantity: order.totalQuantity,
            lines: scopedLines,
          ),
        );
      }
    }

    final List<WarehouseLineRecord> warehouseLineRecords =
        await _loadWarehouseLineRecordsForStage(
          warehouseId: warehouseId,
          stage: normalizedStage,
        );

    final List<db.WarehouseLine> warehouseLines = warehouseLineRecords
        .map(
          (WarehouseLineRecord record) => db.WarehouseLine(
            isDeleted: false,
            isSynced: true,
            syncAction: null,
            localUpdatedAt: record.updatedAt,
            lastSyncedAt: record.updatedAt,
            id: record.id,
            warehouseId: record.warehouseId,
            name: record.name,
            createdAt: record.createdAt,
            updatedAt: record.updatedAt,
            createdBy: record.createdBy,
            productionStageId: record.productionStageId,
          ),
        )
        .toList(growable: false);

    final Map<String, List<ProductionUnitItem>> scopedItemsByDetailId =
        <String, List<ProductionUnitItem>>{};
    for (final ProductionOrderDetail order in scopedOrders) {
      for (final ProductionOrderLineDetail line in order.lines) {
        scopedItemsByDetailId[line.id] =
            itemsByDetailId[line.id] ?? const <ProductionUnitItem>[];
      }
    }

    return ProductionStageBoardSnapshot(
      orders: scopedOrders,
      itemsByDetailId: scopedItemsByDetailId,
      stageSummariesByDetailId: const <String, ProductionItemStageSummary>{},
      warehouseLines: warehouseLines,
      warehouseLineRecords: warehouseLineRecords,
      canViewProductionOrders: true,
      canUpdateProductionOrders: false,
    );
  }

  Future<ProductionStageBoardSnapshot> _fetchSummaryBackedStageBoardSnapshot({
    required String warehouseId,
    required String normalizedStage,
  }) async {
    final List<ProductionOrderDetail> orders =
        await _fetchProductionOrdersWithDetailsWithoutItems(
          warehouseId: warehouseId,
        );
    if (orders.isEmpty) {
      return const ProductionStageBoardSnapshot(
        orders: <ProductionOrderDetail>[],
        itemsByDetailId: <String, List<ProductionUnitItem>>{},
        stageSummariesByDetailId: <String, ProductionItemStageSummary>{},
        warehouseLines: <db.WarehouseLine>[],
        warehouseLineRecords: <WarehouseLineRecord>[],
        canViewProductionOrders: true,
        canUpdateProductionOrders: false,
      );
    }

    final Map<String, ProductionItemStageSummary> stageSummariesByDetailId =
        await _loadLocalProductionItemStageSummaries(warehouseId: warehouseId);

    final Set<String> stageIds = await _stageIdsForCode(normalizedStage);
    final List<ProductionOrderDetail> scopedOrders = <ProductionOrderDetail>[];
    for (final ProductionOrderDetail order in orders) {
      final List<ProductionOrderLineDetail> scopedLines = order.lines
          .map((ProductionOrderLineDetail line) {
            final ProductionItemStageSummary? summary =
                stageSummariesByDetailId[line.id];
            return _applyStageSummaryToLine(
              line,
              summary: summary,
              normalizedStage: normalizedStage,
            );
          })
          .where((ProductionOrderLineDetail line) {
            return _detailBelongsToLocalStage(
              line: line,
              detailItems: const <ProductionUnitItem>[],
              normalizedStage: normalizedStage,
              stageIds: stageIds,
            );
          })
          .toList(growable: false);
      if (scopedLines.isNotEmpty) {
        scopedOrders.add(
          ProductionOrderDetail(
            id: order.id,
            poNumber: order.poNumber,
            customerReference: order.customerReference,
            customerName: order.customerName,
            priority: order.priority,
            status: order.status,
            dueDate: order.dueDate,
            notes: order.notes,
            totalQuantity: order.totalQuantity,
            lines: scopedLines,
          ),
        );
      }
    }

    final List<WarehouseLineRecord> warehouseLineRecords =
        await _loadWarehouseLineRecordsForStage(
          warehouseId: warehouseId,
          stage: normalizedStage,
        );

    final List<db.WarehouseLine> warehouseLines = warehouseLineRecords
        .map(
          (WarehouseLineRecord record) => db.WarehouseLine(
            isDeleted: false,
            isSynced: true,
            syncAction: null,
            localUpdatedAt: record.updatedAt,
            lastSyncedAt: record.updatedAt,
            id: record.id,
            warehouseId: record.warehouseId,
            name: record.name,
            createdAt: record.createdAt,
            updatedAt: record.updatedAt,
            createdBy: record.createdBy,
            productionStageId: record.productionStageId,
          ),
        )
        .toList(growable: false);

    return ProductionStageBoardSnapshot(
      orders: scopedOrders,
      itemsByDetailId: const <String, List<ProductionUnitItem>>{},
      stageSummariesByDetailId: stageSummariesByDetailId,
      warehouseLines: warehouseLines,
      warehouseLineRecords: warehouseLineRecords,
      canViewProductionOrders: true,
      canUpdateProductionOrders: false,
    );
  }

  Future<List<ProductionItemStageSummary>> fetchProductionItemStageSummaries({
    required String warehouseId,
  }) async {
    final Map<String, ProductionItemStageSummary> summariesByDetailId =
        await _loadLocalProductionItemStageSummaries(warehouseId: warehouseId);
    return summariesByDetailId.values.toList(growable: false);
  }

  Future<List<ProductionStageRejectionPanel>> fetchStageRejectionPanels({
    required String productVariantId,
  }) async {
    final db.ProductVariant? variant =
        await (_database.select(_database.productVariants)..where(
              (db.$ProductVariantsTable table) =>
                  table.id.equals(productVariantId),
            ))
            .getSingleOrNull();
    if (variant == null) {
      return const <ProductionStageRejectionPanel>[];
    }

    final db.Product? product =
        await (_database.select(_database.products)..where(
              (db.$ProductsTable table) => table.id.equals(variant.productId),
            ))
            .getSingleOrNull();
    final String categoryName = product?.category?.trim() ?? '';
    if (categoryName.isEmpty) {
      return const <ProductionStageRejectionPanel>[];
    }

    final db.ProductCategory? category =
        await (_database.select(_database.productCategories)..where(
              (db.$ProductCategoriesTable table) =>
                  table.name.equals(categoryName),
            ))
            .getSingleOrNull();
    if (category == null) {
      return const <ProductionStageRejectionPanel>[];
    }

    final List<db.ProductCategoryPanel> panelRows =
        await (_database.select(_database.productCategoryPanels)..where(
              (db.$ProductCategoryPanelsTable table) =>
                  table.productCategoryId.equals(category.id),
            ))
            .get();
    panelRows.sort((
      db.ProductCategoryPanel left,
      db.ProductCategoryPanel right,
    ) {
      if (left.isRequired != right.isRequired) {
        return left.isRequired ? -1 : 1;
      }
      final int sortComparison = left.sortOrder.compareTo(right.sortOrder);
      if (sortComparison != 0) {
        return sortComparison;
      }
      return left.panelName.compareTo(right.panelName);
    });

    return panelRows
        .map(
          (db.ProductCategoryPanel row) => ProductionStageRejectionPanel(
            id: row.id,
            panelCode: row.panelCode,
            panelName: row.panelName,
            isRequired: row.isRequired,
          ),
        )
        .toList(growable: false);
  }

  Future<List<db.WarehouseLine>> fetchWarehouseLinesForStage({
    required String warehouseId,
    required String stage,
  }) async {
    final List<WarehouseLineRecord> records =
        await _loadWarehouseLineRecordsForStage(
          warehouseId: warehouseId,
          stage: _normalizeStageValue(stage),
        );
    return records
        .map(
          (WarehouseLineRecord record) => db.WarehouseLine(
            isDeleted: false,
            isSynced: true,
            syncAction: null,
            localUpdatedAt: record.updatedAt,
            lastSyncedAt: record.updatedAt,
            id: record.id,
            warehouseId: record.warehouseId,
            name: record.name,
            createdAt: record.createdAt,
            updatedAt: record.updatedAt,
            createdBy: record.createdBy,
            productionStageId: record.productionStageId,
          ),
        )
        .toList(growable: false);
  }

  Future<List<WarehouseLineRecord>> getWarehouseLines({
    required List<String> warehouseIds,
  }) async {
    final List<String> normalizedWarehouseIds = warehouseIds
        .map((String value) => value.trim())
        .where((String value) => value.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (normalizedWarehouseIds.isEmpty) {
      return const <WarehouseLineRecord>[];
    }

    final List<db.WarehouseLine> lineRows =
        await (_database.select(_database.warehouseLines)..where(
              (db.$WarehouseLinesTable table) =>
                  table.warehouseId.isIn(normalizedWarehouseIds) &
                  table.isDeleted.equals(false),
            ))
            .get();
    if (lineRows.isEmpty) {
      return const <WarehouseLineRecord>[];
    }

    final Set<String> stageIds = lineRows
        .map((db.WarehouseLine line) => line.productionStageId)
        .whereType<String>()
        .where((String value) => value.trim().isNotEmpty)
        .toSet();
    final List<db.ProductionStage> stageRows = stageIds.isEmpty
        ? const <db.ProductionStage>[]
        : await (_database.select(_database.productionStages)..where(
                (db.$ProductionStagesTable table) => table.id.isIn(stageIds),
              ))
              .get();
    final Map<String, db.ProductionStage> stagesById =
        <String, db.ProductionStage>{
          for (final db.ProductionStage stage in stageRows) stage.id: stage,
        };

    final List<db.ProductionOrderDetail> activeDetails =
        await (_database.select(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.warehouseLineId.isIn(
                    lineRows
                        .map((db.WarehouseLine line) => line.id)
                        .toList(growable: false),
                  ),
            ))
            .get();
    final Map<String, String> lineStageById = <String, String>{
      for (final db.WarehouseLine line in lineRows)
        line.id: _normalizeStageValue(
          stagesById[line.productionStageId]?.code ??
              stagesById[line.productionStageId]?.name ??
              '',
        ),
    };
    final List<db.WarehouseLineJob> lineJobRows =
        await (_database.select(_database.warehouseLineJobs)..where(
              (db.$WarehouseLineJobsTable table) =>
                  table.warehouseId.isIn(normalizedWarehouseIds),
            ))
            .get();
    final Set<String> activeLineIds = lineJobRows.isNotEmpty
        ? _resolveActiveWarehouseLineIdsFromJobs(
            lineRows: lineRows,
            lineStageById: lineStageById,
            lineJobRows: lineJobRows,
          )
        : activeDetails
              .where((db.ProductionOrderDetail detail) {
                final String? warehouseLineId = detail.warehouseLineId;
                if (warehouseLineId == null || warehouseLineId.trim().isEmpty) {
                  return false;
                }

                final String detailStage = _normalizeStageValue(
                  detail.stageStatus ?? '',
                );
                if (!<String>{
                  'cutting',
                  'embroidery',
                  'sewing',
                  'qc',
                  'printing',
                  'packing',
                }.contains(detailStage)) {
                  return false;
                }

                final String lineStage = lineStageById[warehouseLineId] ?? '';
                return lineStage.isNotEmpty && lineStage == detailStage;
              })
              .map((db.ProductionOrderDetail detail) => detail.warehouseLineId)
              .whereType<String>()
              .toSet();

    lineRows.sort((db.WarehouseLine left, db.WarehouseLine right) {
      return left.name.toLowerCase().compareTo(right.name.toLowerCase());
    });

    return lineRows
        .map((db.WarehouseLine line) {
          final db.ProductionStage? stage = line.productionStageId == null
              ? null
              : stagesById[line.productionStageId!];
          return WarehouseLineRecord(
            id: line.id,
            warehouseId: line.warehouseId,
            name: line.name,
            productionStageId: line.productionStageId,
            stageCode: stage?.code,
            stageName: stage?.name,
            createdAt:
                line.createdAt ??
                DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
            updatedAt:
                line.updatedAt ??
                DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
            createdBy: line.createdBy,
            isWorking: activeLineIds.contains(line.id),
          );
        })
        .toList(growable: false);
  }

  Future<String?> loadAssignedWarehouseLineIdForDetail({
    required String detailId,
  }) async {
    final String normalizedDetailId = detailId.trim();
    if (normalizedDetailId.isEmpty) {
      return null;
    }

    final db.ProductionOrderDetail? detail =
        await (_database.select(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.id.equals(normalizedDetailId),
            ))
            .getSingleOrNull();
    final String? warehouseLineId = detail?.warehouseLineId?.trim();
    if (warehouseLineId == null || warehouseLineId.isEmpty) {
      return null;
    }
    return warehouseLineId;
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

    final String normalizedStage = _normalizeStageValue(stageCode);
    final Set<String> stageIds = await _stageIdsForCode(normalizedStage);
    final List<ProductionStageQueueItem> queue = <ProductionStageQueueItem>[];
    for (final ProductionOrderDetail order in orders) {
      for (final ProductionOrderLineDetail line in order.lines) {
        final List<ProductionUnitItem> detailItems =
            itemsByDetailId[line.id] ?? const <ProductionUnitItem>[];
        final bool inStage = _detailBelongsToLocalStage(
          line: line,
          detailItems: detailItems,
          normalizedStage: normalizedStage,
          stageIds: stageIds,
        );
        if (!inStage) {
          continue;
        }

        queue.add(
          ProductionStageQueueItem(
            warehouseId: warehouseId,
            stageId: detailItems.isEmpty
                ? line.productionStageId
                : detailItems.first.currentStageId,
            warehouseLineId:
                detailItems
                    .firstWhere(
                      (ProductionUnitItem item) =>
                          _normalizeStageValue(item.currentStageCode ?? '') ==
                              normalizedStage &&
                          (item.warehouseLineId?.trim().isNotEmpty ?? false),
                      orElse: () => ProductionUnitItem(
                        id: '',
                        productionOrderDetailId: line.id,
                        unitNumber: 0,
                        serialCode: null,
                        status: '',
                        isHold: false,
                        holdReason: null,
                        currentStageId: null,
                        currentStageCode: null,
                        currentStageName: null,
                        warehouseLineId: line.warehouseLineId,
                        isStain: false,
                        isRedo: false,
                      ),
                    )
                    .warehouseLineId ??
                line.warehouseLineId,
            productionOrderDetailId: line.id,
            queueType: detailItems.any((ProductionUnitItem item) => item.isRedo)
                ? 'redo'
                : 'normal',
            stageCode: normalizedStage,
          ),
        );
      }
    }

    return queue;
  }

  Future<bool> hasPendingActionsForWarehouse(String warehouseId) async {
    return await countDirtyProductionRowsForWarehouse(warehouseId) > 0;
  }

  Future<int> countPendingActionsForWarehouse(String warehouseId) async {
    final List<db.ProductionSyncQueueData> queue = await _database
        .loadPendingProductionSyncQueue(warehouseId: warehouseId);
    return queue
        .where((db.ProductionSyncQueueData row) => _isProductionQueueAction(row.actionType))
        .length;
  }

  Future<List<ProductionSyncQueueEntry>> loadPendingActionEntries({
    required String warehouseId,
  }) async {
    final List<db.ProductionSyncQueueData> queue = await _database
        .loadPendingProductionSyncQueue(warehouseId: warehouseId);
    return queue
        .where((db.ProductionSyncQueueData row) => _isProductionQueueAction(row.actionType))
        .map(
          (db.ProductionSyncQueueData row) => ProductionSyncQueueEntry(
            id: row.id,
            accountId: row.accountId,
            warehouseId: row.warehouseId,
            actionType: row.actionType,
            entityId: row.entityId,
            status: row.status,
            errorMessage: row.errorMessage,
            createdAt: row.createdAt,
            syncedAt: row.syncedAt,
            updatedAt: row.updatedAt,
          ),
        )
        .toList(growable: false);
  }

  Future<ProductionPackingTempBinSummary> stagePackingItemInTempBin({
    required String accountId,
    required String warehouseId,
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String? actorUserId,
  }) async {
    final DateTime now = DateTime.now();
    final db.ProductionItem? item = await _findPackingEligibleItemForIdentifier(
      detailId: productionOrderDetailId,
      itemIdentifier: itemIdentifier,
    );
    if (item == null) {
      throw StateError('No packing item matched that identifier.');
    }

    return _database.transaction(() async {
      final _PackingTempBinSnapshot? reusableBin =
          await _findReusablePackingTempBin(
            productionOrderDetailId: productionOrderDetailId,
            actorUserId: actorUserId,
          );
      final String tempBinId = reusableBin?.tempBinId ?? _localUuid();
      final String tempBinCode =
          reusableBin?.tempBinCode ?? _generateTempBinCode(tempBinId, now);
      if (reusableBin == null) {
        await _database
            .into(_database.productionPackingTempBins)
            .insert(
              db.ProductionPackingTempBinsCompanion.insert(
                id: tempBinId,
                warehouseId: warehouseId,
                productionOrderId: Value(item.productionOrderId),
                productionOrderDetailId: productionOrderDetailId,
                productVariantId: item.productVariantId,
                tempBinCode: tempBinCode,
                quantity: const Value(1),
                status: const Value('active'),
                lastScannedAt: Value(now),
                lastScannedBy: Value(actorUserId),
                createdAt: Value(now),
                updatedAt: Value(now),
                isSynced: const Value(false),
                syncAction: const Value(actionStagePackingItemInTempBin),
                localUpdatedAt: Value(now),
              ),
            );
      } else {
        await (_database.update(_database.productionPackingTempBins)..where(
              (db.$ProductionPackingTempBinsTable table) =>
                  table.id.equals(reusableBin.tempBinId),
            ))
            .write(
              db.ProductionPackingTempBinsCompanion(
                quantity: Value(reusableBin.quantity + 1),
                lastScannedAt: Value(now),
                lastScannedBy: Value(actorUserId),
                updatedAt: Value(now),
                isSynced: const Value(false),
                syncAction: const Value(actionStagePackingItemInTempBin),
                localUpdatedAt: Value(now),
              ),
            );
      }

      await _consumeProductionItemsAfterPackingTransfer(
        stagedItems: <db.ProductionItem>[item],
        now: now,
      );

      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionStagePackingItemInTempBin,
        entityId: tempBinId,
        payload: <String, dynamic>{
          'productionOrderDetailId': productionOrderDetailId,
          'itemIdentifier': _stableItemIdentifier(_mapProductionUnitItem(item)),
          'tempBinId': tempBinId,
        },
        now: now,
      );

      await _releasePackingWarehouseLineIfFullyStaged(
        productionOrderDetailId: productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );

      return _buildActivePackingTempBinSummary(
        tempBinId: tempBinId,
        tempBinCode: tempBinCode,
        warehouseId: warehouseId,
      );
    });
  }

  Future<ProductionPackingTempBinSummary?> getActivePackingTempBin({
    required String productionOrderDetailId,
    String? actorUserId,
  }) async {
    final _PackingTempBinSnapshot? tempBin = await _findReusablePackingTempBin(
      productionOrderDetailId: productionOrderDetailId,
      actorUserId: actorUserId,
    );
    if (tempBin == null) {
      return null;
    }
    return _buildActivePackingTempBinSummary(
      tempBinId: tempBin.tempBinId,
      tempBinCode: tempBin.tempBinCode,
      warehouseId: tempBin.warehouseId,
    );
  }

  Future<List<ProductionPackingTempBinItemRecord>> getPackingTempBinItems({
    required String warehouseId,
  }) async {
    final List<db.ProductionPackingTempBin> tempBinRows =
        await (_database.select(_database.productionPackingTempBins)..where(
              (db.$ProductionPackingTempBinsTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.isDeleted.equals(false) &
                  table.status.equals('active') &
                  table.quantity.isBiggerThanValue(0),
            ))
            .get();
    if (tempBinRows.isEmpty) {
      return const <ProductionPackingTempBinItemRecord>[];
    }

    final Set<String> detailIds = tempBinRows
        .map((db.ProductionPackingTempBin row) => row.productionOrderDetailId)
        .toSet();
    final List<db.ProductionOrderDetail> detailRows = detailIds.isEmpty
        ? const <db.ProductionOrderDetail>[]
        : await (_database.select(_database.productionOrderDetails)..where(
                (db.$ProductionOrderDetailsTable table) =>
                    table.id.isIn(detailIds),
              ))
              .get();
    final Map<String, db.ProductionOrderDetail> detailsById =
        <String, db.ProductionOrderDetail>{
          for (final db.ProductionOrderDetail row in detailRows) row.id: row,
        };

    final Set<String> orderIds = detailRows
        .map((db.ProductionOrderDetail row) => row.productionOrderId)
        .toSet();
    final List<db.ProductionOrder> orderRows = orderIds.isEmpty
        ? const <db.ProductionOrder>[]
        : await (_database.select(_database.productionOrders)..where(
                (db.$ProductionOrdersTable table) => table.id.isIn(orderIds),
              ))
              .get();
    final Map<String, db.ProductionOrder> ordersById =
        <String, db.ProductionOrder>{
          for (final db.ProductionOrder row in orderRows) row.id: row,
        };

    final Set<String> variantIds = detailRows
        .map((db.ProductionOrderDetail row) => row.productVariantId)
        .toSet();
    final List<db.ProductVariant> variantRows = variantIds.isEmpty
        ? const <db.ProductVariant>[]
        : await (_database.select(_database.productVariants)..where(
                (db.$ProductVariantsTable table) => table.id.isIn(variantIds),
              ))
              .get();
    final Map<String, db.ProductVariant> variantsById =
        <String, db.ProductVariant>{
          for (final db.ProductVariant row in variantRows) row.id: row,
        };

    final Set<String> productIds = variantRows
        .map((db.ProductVariant row) => row.productId)
        .toSet();
    final List<db.Product> productRows = productIds.isEmpty
        ? const <db.Product>[]
        : await (_database.select(_database.products)
                ..where((db.$ProductsTable table) => table.id.isIn(productIds)))
              .get();
    final Map<String, db.Product> productsById = <String, db.Product>{
      for (final db.Product row in productRows) row.id: row,
    };

    final List<ProductionPackingTempBinItemRecord> records =
        <ProductionPackingTempBinItemRecord>[];
    for (final db.ProductionPackingTempBin row in tempBinRows) {
      final db.ProductionOrderDetail? detail =
          detailsById[row.productionOrderDetailId];
      if (detail == null) {
        continue;
      }
      final db.ProductionOrder? order = ordersById[detail.productionOrderId];
      final db.ProductVariant? variant = variantsById[detail.productVariantId];
      final db.Product? product = variant == null
          ? null
          : productsById[variant.productId];
      records.add(
        ProductionPackingTempBinItemRecord(
          tempBinId: row.id,
          tempBinCode: row.tempBinCode,
          warehouseId: row.warehouseId,
          productionOrderId: detail.productionOrderId,
          productionOrderDetailId: row.productionOrderDetailId,
          productVariantId: row.productVariantId,
          tempBinCreatedAt: row.createdAt,
          quantity: row.quantity,
          lastScannedAt: row.lastScannedAt,
          lastScannedBy: row.lastScannedBy,
          currentStageCode: detail.currentStageCode,
          currentStageName: detail.assignedStage ?? detail.stageStatus,
          poNumber: order?.poNumber ?? '',
          customerName: order?.customerName,
          lineNumber: detail.lineNumber,
          requestedQuantity: detail.requestedQuantity,
          sku: variant?.sku ?? '',
          productName: product?.productName ?? '',
          productCode: product?.productCode ?? '',
          variantLabel: _variantLabel(
            color: variant?.color ?? '',
            size: variant?.size ?? '',
            unit: variant?.unit ?? 'pcs',
          ),
        ),
      );
    }

    records.sort((
      ProductionPackingTempBinItemRecord left,
      ProductionPackingTempBinItemRecord right,
    ) {
      final DateTime leftTime =
          left.lastScannedAt ??
          left.tempBinCreatedAt ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final DateTime rightTime =
          right.lastScannedAt ??
          right.tempBinCreatedAt ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return rightTime.compareTo(leftTime);
    });
    return records;
  }

  Future<void> clearPackingTempBin({
    required String tempBinId,
    int? quantity,
    String? openBinId,
    String? actorUserId,
  }) async {
    if (openBinId == null || openBinId.trim().isEmpty) {
      throw StateError('Select an open bin before transferring this temp bin.');
    }
    final DateTime now = DateTime.now();
    await _database.transaction(() async {
      final db.ProductionPackingTempBin? tempBin =
          await (_database.select(_database.productionPackingTempBins)..where(
                (db.$ProductionPackingTempBinsTable table) =>
                    table.id.equals(tempBinId.trim()),
              ))
              .getSingleOrNull();
      if (tempBin == null || tempBin.quantity <= 0) {
        throw StateError('Packing temp bin has no staged items to transfer.');
      }
      final String warehouseId = tempBin.warehouseId.trim();
      if (warehouseId.isEmpty) {
        throw StateError(
          'Packing temp bin warehouse is not available offline.',
        );
      }
      final String productVariantId = tempBin.productVariantId;
      final String? productionOrderId = tempBin.productionOrderId;
      final String productionOrderDetailId = tempBin.productionOrderDetailId;
      final String tempBinCode = tempBin.tempBinCode.trim();

      final db.WarehouseStorageBin? targetBin =
          await (_database.select(_database.warehouseStorageBins)..where(
                (db.$WarehouseStorageBinsTable table) =>
                    table.id.equals(openBinId.trim()),
              ))
              .getSingleOrNull();
      if (targetBin == null) {
        throw StateError('The selected open bin is not available offline.');
      }
      final db.WarehouseStorageZoneGroup? targetGroup =
          await (_database.select(_database.warehouseStorageZoneGroups)..where(
                (db.$WarehouseStorageZoneGroupsTable table) =>
                    table.id.equals(targetBin.groupId),
              ))
              .getSingleOrNull();
      if (targetGroup == null) {
        throw StateError(
          'The selected open bin group is not available offline.',
        );
      }
      if (targetGroup.zoneType != 'open_bin') {
        throw StateError('Only open-bin storage slots can receive a temp bin.');
      }
      if (!targetBin.isActive) {
        throw StateError('The selected open bin is not active.');
      }
      if (targetBin.warehouseId != warehouseId) {
        throw StateError(
          'Temp bin and target open bin must be in the same warehouse.',
        );
      }

      final int moveQuantity = quantity ?? tempBin.quantity;
      if (moveQuantity <= 0) {
        throw StateError(
          'Enter a positive quantity to move from this temp bin.',
        );
      }
      if (moveQuantity > tempBin.quantity) {
        throw StateError(
          'The requested quantity exceeds the temp bin balance.',
        );
      }
      if (targetBin.packedItemCount + moveQuantity > targetBin.maxItemCount) {
        throw StateError(
          'The selected open bin does not have enough capacity.',
        );
      }
      if (targetBin.currentProductVariantId?.trim().isNotEmpty == true &&
          targetBin.currentProductVariantId != productVariantId) {
        throw StateError(
          'The selected open bin already stores another variant.',
        );
      }
      if (targetBin.currentProductionOrderDetailId?.trim().isNotEmpty == true &&
          targetBin.currentProductionOrderDetailId != productionOrderDetailId) {
        throw StateError(
          'The selected open bin already stores another PO detail.',
        );
      }
      final db.WarehouseStorageBin? preferredExistingBin =
          await _findPreferredExistingOpenBinForPackingTransfer(
            warehouseId: warehouseId,
            productVariantId: productVariantId,
            productionOrderDetailId: productionOrderDetailId,
            requiredQuantity: moveQuantity,
          );
      if (preferredExistingBin != null &&
          preferredExistingBin.id != targetBin.id) {
        final String preferredLabel = preferredExistingBin.binCode.isNotEmpty
            ? preferredExistingBin.binCode
            : preferredExistingBin.cellLabel;
        throw StateError(
          'Move these items to $preferredLabel first because it already stores this variant and can fit the full quantity.',
        );
      }

      final db.ProductionOrderDetail? detail =
          await (_database.select(_database.productionOrderDetails)..where(
                (db.$ProductionOrderDetailsTable table) =>
                    table.id.equals(productionOrderDetailId),
              ))
              .getSingleOrNull();
      if (detail == null) {
        throw StateError('Production detail is not available offline.');
      }

      await (_database.update(_database.warehouseStorageBins)..where(
            (db.$WarehouseStorageBinsTable table) =>
                table.id.equals(targetBin.id),
          ))
          .write(
            db.WarehouseStorageBinsCompanion(
              packedItemCount: Value(targetBin.packedItemCount + moveQuantity),
              currentProductVariantId: Value(productVariantId),
              currentProductionOrderDetailId: Value(productionOrderDetailId),
              updatedAt: Value(now),
              localUpdatedAt: Value(now),
              isSynced: const Value(false),
              syncAction: const Value(actionTransferPackingTempBinToOpenBin),
            ),
          );
      await (_database.update(_database.productionOrderDetails)..where(
            (db.$ProductionOrderDetailsTable table) =>
                table.id.equals(detail.id),
          ))
          .write(
            db.ProductionOrderDetailsCompanion(
              packedQuantity: Value(detail.packedQuantity + moveQuantity),
              updatedAt: Value(now),
              localUpdatedAt: Value(now),
              isSynced: const Value(false),
            ),
          );
      final int remainingQuantity = tempBin.quantity - moveQuantity;
      await (_database.update(_database.productionPackingTempBins)..where(
            (db.$ProductionPackingTempBinsTable table) =>
                table.id.equals(tempBin.id),
          ))
          .write(
            db.ProductionPackingTempBinsCompanion(
              quantity: Value(remainingQuantity),
              status: Value(remainingQuantity == 0 ? 'transferred' : 'active'),
              transferredOpenBinId: remainingQuantity == 0
                  ? Value(targetBin.id)
                  : const Value(null),
              transferredAt: remainingQuantity == 0
                  ? Value(now)
                  : const Value(null),
              updatedAt: Value(now),
              isSynced: const Value(false),
              syncAction: const Value(actionTransferPackingTempBinToOpenBin),
              localUpdatedAt: Value(now),
            ),
          );

      await _insertWarehouseInventoryEvent(
        id: _localUuid(),
        warehouseId: warehouseId,
        eventType: 'packing_temp_bin_to_open_bin',
        quantity: moveQuantity,
        productionOrderId: productionOrderId,
        fromZoneType: 'packing_temp_bin',
        fromTempBinId: tempBinId,
        fromBinId: null,
        fromLabel: tempBinCode,
        toZoneType: 'open_bin',
        toBinId: targetBin.id,
        toBulkEntryId: null,
        toLabel: '${targetGroup.name} / ${targetBin.cellLabel}',
        productVariantId: productVariantId,
        productionOrderDetailId: productionOrderDetailId,
        productionItemIds: const <String>[],
        metadata: <String, dynamic>{
          'tempBinId': tempBinId,
          'tempBinCode': tempBinCode,
          'openBinId': targetBin.id,
          'openBinCode': targetBin.binCode,
          'openBinCellLabel': targetBin.cellLabel,
          'openBinSectionId': targetGroup.id,
          'openBinSection': targetGroup.name,
          'rowIndex': targetBin.rowIndex + 1,
          'columnIndex': targetBin.columnIndex + 1,
          'movedQuantity': moveQuantity,
          'remainingQuantity': remainingQuantity,
          'storageModel': 'open_bin_counter',
        },
        createdBy: actorUserId,
        note: 'Moved from packing temp bin $tempBinCode.',
        now: now,
      );

      final Expression<int> remainingCountExpression = _database
          .productionItems
          .id
          .count();
      final int remainingPackingItems =
          await (_database.selectOnly(_database.productionItems)
                ..addColumns(<Expression<Object>>[remainingCountExpression])
                ..where(
                  _database.productionItems.productionOrderDetailId.equals(
                        productionOrderDetailId,
                      ) &
                      _database.productionItems.isDeleted.equals(false) &
                      _database.productionItems.currentStageCode.equals(
                        'packing',
                      ) &
                      _database.productionItems.status.isNotIn(const <String>[
                        'completed',
                        'rejected',
                      ]),
                ))
              .map((TypedResult row) => row.read(remainingCountExpression) ?? 0)
              .getSingle();
      if (remainingPackingItems == 0) {
        await (_database.update(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.id.equals(detail.id),
            ))
            .write(
              db.ProductionOrderDetailsCompanion(
                assignedStage: const Value(null),
                warehouseLineId: const Value(null),
                stageStatus: const Value('packed'),
                currentStageStatus: const Value('packed'),
                updatedAt: Value(now),
                localUpdatedAt: Value(now),
                isSynced: const Value(false),
              ),
            );
      }
    });
  }

  Future<void> _releasePackingWarehouseLineIfFullyStaged({
    required String productionOrderDetailId,
    required String warehouseId,
    required String actorUserId,
    required DateTime now,
  }) async {
    final db.ProductionOrderDetail? detail =
        await (_database.select(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.id.equals(productionOrderDetailId),
            ))
            .getSingleOrNull();
    if (detail == null) {
      return;
    }

    final String assignedLineId = detail.warehouseLineId?.trim() ?? '';
    if (assignedLineId.isEmpty) {
      return;
    }

    final List<db.ProductionItem> detailItems =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.productionOrderDetailId.equals(
                    productionOrderDetailId,
                  ) &
                  table.isDeleted.equals(false),
            ))
            .get();
    final List<db.ProductionItem> activePackingItems = detailItems
        .where((db.ProductionItem item) {
          final String itemStage = _normalizeStageValue(
            item.currentStageCode ?? '',
          );
          final String status = item.status.trim().toLowerCase();
          return itemStage == 'packing' &&
              status != 'completed' &&
              status != 'rejected' &&
              status != 'stain';
        })
        .toList(growable: false);
    if (activePackingItems.isNotEmpty) {
      return;
    }

    await (_database.update(_database.productionOrderDetails)..where(
          (db.$ProductionOrderDetailsTable table) =>
              table.id.equals(productionOrderDetailId),
        ))
        .write(
          db.ProductionOrderDetailsCompanion(
            warehouseLineId: const Value(null),
            updatedAt: Value(now),
            localUpdatedAt: Value(now),
            isSynced: const Value(false),
          ),
        );

    for (final db.ProductionItem item in activePackingItems) {
      await _updateProductionItemById(
        item.id,
        db.ProductionItemsCompanion(
          warehouseLineId: const Value(null),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
        ),
      );
    }

    await _syncLocalWarehouseLineJobForDetail(
      detailId: productionOrderDetailId,
      warehouseId: warehouseId,
      actorUserId: actorUserId,
      now: now,
    );
  }

  Future<void> queueStartCuttingDetails({
    required String accountId,
    required String warehouseId,
    required List<String> productionOrderDetailIds,
    required String warehouseLineId,
    required String stageCode,
    required num cpiNumber,
  }) async {
    final DateTime now = DateTime.now();
    final String normalizedStageCode = _normalizeStageValue(stageCode);

    await _database.transaction(() async {
      for (final String detailId in productionOrderDetailIds) {
        await (_database.update(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.id.equals(detailId),
            ))
            .write(
              db.ProductionOrderDetailsCompanion(
                warehouseLineId: Value(warehouseLineId),
                stageStatus: Value(normalizedStageCode),
                currentStageCode: Value(normalizedStageCode),
                currentStageStatus: Value(normalizedStageCode),
                updatedAt: Value(now),
                localUpdatedAt: Value(now),
                isSynced: const Value(false),
                syncAction: const Value(actionStartCuttingDetails),
              ),
            );
        await _syncLocalWarehouseLineJobForDetail(
          detailId: detailId,
          warehouseId: warehouseId,
          actorUserId: accountId,
          now: now,
        );
      }
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionStartCuttingDetails,
        entityId: productionOrderDetailIds.length == 1
            ? productionOrderDetailIds.first
            : warehouseLineId,
        payload: <String, dynamic>{
          'productionOrderDetailIds': productionOrderDetailIds,
          'warehouseLineId': warehouseLineId,
          'stageCode': stageCode,
          'cpiNumber': cpiNumber,
        },
        now: now,
      );
    });
  }

  Future<db.WarehouseStorageBin?>
  _findPreferredExistingOpenBinForPackingTransfer({
    required String warehouseId,
    required String productVariantId,
    required String productionOrderDetailId,
    required int requiredQuantity,
  }) async {
    if (requiredQuantity <= 0) {
      return null;
    }

    final List<db.WarehouseStorageBin> candidateBins =
        await (_database.select(_database.warehouseStorageBins)..where(
              (db.$WarehouseStorageBinsTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.isActive.equals(true) &
                  table.currentProductVariantId.equals(productVariantId) &
                  table.currentProductionOrderDetailId.equals(
                    productionOrderDetailId,
                  ),
            ))
            .get();
    if (candidateBins.isEmpty) {
      return null;
    }

    candidateBins.sort((
      db.WarehouseStorageBin left,
      db.WarehouseStorageBin right,
    ) {
      final String leftLabel = left.binCode.isNotEmpty
          ? left.binCode
          : left.cellLabel;
      final String rightLabel = right.binCode.isNotEmpty
          ? right.binCode
          : right.cellLabel;
      return leftLabel.compareTo(rightLabel);
    });

    for (final db.WarehouseStorageBin bin in candidateBins) {
      final int remainingCapacity = bin.maxItemCount - bin.packedItemCount;
      if (remainingCapacity >= requiredQuantity) {
        return bin;
      }
    }
    return null;
  }

  Future<void> queueCompleteCuttingItem({
    required String accountId,
    required String warehouseId,
    required String productionOrderDetailId,
    required int completedQuantity,
  }) async {
    final DateTime now = DateTime.now();
    if (completedQuantity <= 0) {
      return;
    }
    final db.ProductionOrderDetail? detail =
        await (_database.select(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.id.equals(productionOrderDetailId),
            ))
            .getSingleOrNull();
    if (detail == null) {
      throw StateError('Cutting detail is not available locally.');
    }
    final db.ProductionOrder? order =
        await (_database.select(_database.productionOrders)..where(
              (db.$ProductionOrdersTable table) =>
                  table.id.equals(detail.productionOrderId),
            ))
            .getSingleOrNull();
    final List<db.ProductionItem> existingItems =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.productionOrderDetailId.equals(productionOrderDetailId),
            ))
            .get();
    final int currentMaxUnitNumber = existingItems.isEmpty
        ? 0
        : existingItems
              .map((db.ProductionItem item) => item.unitNumber)
              .reduce(max);
    final _StageSnapshot? nextStage = await _resolveStageByCode('embroidery');

    await _database.transaction(() async {
      for (int index = 0; index < completedQuantity; index += 1) {
        final int unitNumber = currentMaxUnitNumber + index + 1;
        final String productionItemId = _localProductionItemId();
        await _database
            .into(_database.productionItems)
            .insert(
              db.ProductionItemsCompanion.insert(
                id: productionItemId,
                productionOrderId: detail.productionOrderId,
                productionOrderDetailId: productionOrderDetailId,
                productVariantId: detail.productVariantId,
                unitNumber: unitNumber,
                currentStageId: Value(nextStage?.id),
                currentStageCode: const Value('embroidery'),
                currentStageName: Value(nextStage?.name ?? 'Embroidery'),
                warehouseLineId: const Value(null),
                status: const Value('pending'),
                createdAt: Value(now),
                updatedAt: Value(now),
                createdBy: Value(accountId),
                warehouseId: Value(order?.warehouseId ?? warehouseId),
                serialCode: Value(unitNumber.toString()),
                localUpdatedAt: Value(now),
                isSynced: const Value(false),
                syncAction: const Value(actionCompleteCuttingItem),
              ),
            );
        await _insertStageEvent(
          id: _localUuid(),
          productionItemId: productionItemId,
          productionOrderId: detail.productionOrderId,
          productionOrderDetailId: productionOrderDetailId,
          warehouseId: order?.warehouseId ?? warehouseId,
          warehouseLineId: null,
          fromStageId: detail.currentStageId,
          fromStageCode: detail.currentStageCode ?? detail.stageStatus,
          fromStageName: detail.assignedStage,
          toStageId: nextStage?.id,
          toStageCode: 'embroidery',
          toStageName: nextStage?.name ?? 'Embroidery',
          eventType: actionCompleteCuttingItem,
          eventResult: 'created',
          actorUserId: accountId,
          now: now,
        );
      }

      await (_database.update(_database.productionOrderDetails)..where(
            (db.$ProductionOrderDetailsTable table) =>
                table.id.equals(productionOrderDetailId),
          ))
          .write(
            db.ProductionOrderDetailsCompanion(
              updatedAt: Value(now),
              localUpdatedAt: Value(now),
              isSynced: const Value(false),
              syncAction: const Value(actionCompleteCuttingItem),
            ),
          );
      await _syncLocalWarehouseLineJobForDetail(
        detailId: productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );

      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionCompleteCuttingItem,
        entityId: productionOrderDetailId,
        payload: <String, dynamic>{
          'productionOrderDetailId': productionOrderDetailId,
          'completedQuantity': completedQuantity,
        },
        now: now,
      );
    });
  }

  Future<void> queueCloseCuttingJobShort({
    required String accountId,
    required String warehouseId,
    required String productionOrderDetailId,
  }) async {
    final DateTime now = DateTime.now();
    await (_database.update(_database.productionOrderDetails)..where(
          (db.$ProductionOrderDetailsTable table) =>
              table.id.equals(productionOrderDetailId),
        ))
        .write(
          db.ProductionOrderDetailsCompanion(
            stageStatus: const Value('closed_short'),
            currentStageStatus: const Value('closed_short'),
            isClosedShort: const Value(true),
            closedShortAt: Value(now),
            closedShortBy: Value(accountId),
            updatedAt: Value(now),
            localUpdatedAt: Value(now),
            isSynced: const Value(false),
            syncAction: const Value(actionCloseCuttingJobShort),
          ),
        );
    await _syncLocalWarehouseLineJobForDetail(
      detailId: productionOrderDetailId,
      warehouseId: warehouseId,
      actorUserId: accountId,
      now: now,
    );
    await _enqueueProductionAction(
      accountId: accountId,
      warehouseId: warehouseId,
      actionType: actionCloseCuttingJobShort,
      entityId: productionOrderDetailId,
      payload: <String, dynamic>{
        'productionOrderDetailId': productionOrderDetailId,
      },
      now: now,
    );
  }

  Future<void> queueTransferPackingTempBinToOpenBin({
    required String accountId,
    required String warehouseId,
    required String tempBinId,
    required String openBinId,
    int? quantity,
  }) async {
    final db.ProductionPackingTempBin? tempBin =
        await (_database.select(_database.productionPackingTempBins)..where(
              (db.$ProductionPackingTempBinsTable table) =>
                  table.id.equals(tempBinId),
            ))
            .getSingleOrNull();
    if (tempBin == null || tempBin.quantity <= 0) {
      throw StateError('Packing temp bin is not available offline.');
    }
    final String productionOrderDetailId = tempBin.productionOrderDetailId;
    final DateTime now = DateTime.now();
    await clearPackingTempBin(
      tempBinId: tempBinId,
      quantity: quantity,
      openBinId: openBinId,
      actorUserId: accountId,
    );
    await _syncLocalWarehouseLineJobForDetail(
      detailId: productionOrderDetailId,
      warehouseId: warehouseId,
      actorUserId: accountId,
      now: now,
    );
    await _enqueueProductionAction(
      accountId: accountId,
      warehouseId: warehouseId,
      actionType: actionTransferPackingTempBinToOpenBin,
      entityId: tempBinId,
      payload: <String, dynamic>{
        'tempBinId': tempBinId,
        'openBinId': openBinId,
        'productionOrderDetailId': productionOrderDetailId,
        if (quantity != null) 'quantity': quantity,
      },
      now: now,
    );
  }

  Future<List<ProductionCuttingJob>> fetchCuttingJobs({
    required String warehouseId,
  }) async {
    final List<db.ProductionOrderDetail> detailRows =
        await (_database.select(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.currentStageCode.equals('cutting') |
                  table.stageStatus.equals('cutting') |
                  table.currentStageStatus.equals('cutting') |
                  table.currentStageStatus.equals('closed_short'),
            ))
            .get();
    if (detailRows.isEmpty) {
      return const <ProductionCuttingJob>[];
    }

    final Set<String> orderIds = detailRows
        .map((db.ProductionOrderDetail row) => row.productionOrderId)
        .toSet();
    final Set<String> variantIds = detailRows
        .map((db.ProductionOrderDetail row) => row.productVariantId)
        .toSet();
    final Set<String> lineIds = detailRows
        .map((db.ProductionOrderDetail row) => row.warehouseLineId)
        .whereType<String>()
        .toSet();

    final List<db.ProductionOrder> orderRows = orderIds.isEmpty
        ? const <db.ProductionOrder>[]
        : await (_database.select(_database.productionOrders)..where(
                (db.$ProductionOrdersTable table) => table.id.isIn(orderIds),
              ))
              .get();
    final List<db.ProductVariant> variantRows = variantIds.isEmpty
        ? const <db.ProductVariant>[]
        : await (_database.select(_database.productVariants)..where(
                (db.$ProductVariantsTable table) => table.id.isIn(variantIds),
              ))
              .get();
    final Set<String> productIds = variantRows
        .map((db.ProductVariant row) => row.productId)
        .toSet();
    final List<db.Product> productRows = productIds.isEmpty
        ? const <db.Product>[]
        : await (_database.select(_database.products)
                ..where((db.$ProductsTable table) => table.id.isIn(productIds)))
              .get();
    final List<db.WarehouseLine> lineRows = lineIds.isEmpty
        ? const <db.WarehouseLine>[]
        : await (_database.select(_database.warehouseLines)..where(
                (db.$WarehouseLinesTable table) => table.id.isIn(lineIds),
              ))
              .get();
    final List<db.ProductionItem> itemRows =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.productionOrderDetailId.isIn(
                    detailRows.map((db.ProductionOrderDetail row) => row.id),
                  ),
            ))
            .get();

    final Map<String, db.ProductionOrder> ordersById =
        <String, db.ProductionOrder>{
          for (final db.ProductionOrder row in orderRows) row.id: row,
        };
    final Map<String, db.ProductVariant> variantsById =
        <String, db.ProductVariant>{
          for (final db.ProductVariant row in variantRows) row.id: row,
        };
    final Map<String, db.Product> productsById = <String, db.Product>{
      for (final db.Product row in productRows) row.id: row,
    };
    final Map<String, db.WarehouseLine> linesById = <String, db.WarehouseLine>{
      for (final db.WarehouseLine row in lineRows) row.id: row,
    };
    final Map<String, int> generatedCountByDetailId = <String, int>{};
    for (final db.ProductionItem row in itemRows) {
      generatedCountByDetailId.update(
        row.productionOrderDetailId,
        (int value) => value + 1,
        ifAbsent: () => 1,
      );
    }

    final List<ProductionCuttingJob> jobs = <ProductionCuttingJob>[];
    for (final db.ProductionOrderDetail detail in detailRows) {
      final db.ProductionOrder? order = ordersById[detail.productionOrderId];
      final db.ProductVariant? variant = variantsById[detail.productVariantId];
      final db.Product? product = variant == null
          ? null
          : productsById[variant.productId];
      final db.WarehouseLine? line = detail.warehouseLineId == null
          ? null
          : linesById[detail.warehouseLineId!];
      final int generatedCount = generatedCountByDetailId[detail.id] ?? 0;
      final String stageStatus =
          (detail.currentStageStatus ?? detail.stageStatus ?? 'cutting').trim();
      jobs.add(
        ProductionCuttingJob(
          id: 'local_cutting_${detail.id}',
          warehouseId: warehouseId,
          warehouseLineId: detail.warehouseLineId,
          productionOrderId: detail.productionOrderId,
          productionOrderDetailId: detail.id,
          stageCode: 'cutting',
          stageName: 'Cutting',
          stageStatus: stageStatus,
          quantity: detail.requestedQuantity,
          requestedQuantity: detail.requestedQuantity,
          generatedItemCount: generatedCount,
          rollCount: 0,
          lineName: line?.name ?? 'Unassigned line',
          poNumber: order?.poNumber ?? '',
          customerName: order?.customerName ?? '',
          dueDate: order?.dueDate,
          lineNumber: detail.lineNumber,
          productName: product?.productName ?? 'Unnamed product',
          productCode: product?.productCode ?? '',
          sku: variant?.sku ?? '',
          variantLabel: _variantLabel(
            color: variant?.color ?? '',
            size: variant?.size ?? '',
            unit: variant?.unit ?? 'pcs',
          ),
          unit: variant?.unit ?? 'pcs',
          cpiNumber: null,
          startedAt: detail.updatedAt,
          completedAt:
              stageStatus == 'closed_short' ||
                  generatedCount >= detail.requestedQuantity
              ? detail.updatedAt
              : null,
          status:
              stageStatus == 'closed_short' ||
                  generatedCount >= detail.requestedQuantity
              ? 'completed'
              : 'active',
          isClosedShort: detail.isClosedShort || stageStatus == 'closed_short',
        ),
      );
    }

    return jobs
        .where((ProductionCuttingJob job) {
          return job.warehouseId == warehouseId &&
              (job.shouldShowInCuttingJobs || job.canCloseShort);
        })
        .toList(growable: false);
  }

  Future<void> queueCompleteOrderLinesStage({
    required String accountId,
    required String warehouseId,
    required String orderId,
    required String stage,
    required List<String> lineIds,
    int? completedQuantity,
    List<String>? productionItemIds,
    String? nextWarehouseLineId,
    String queueType = 'normal',
  }) async {
    final DateTime now = DateTime.now();
    final List<String> normalizedLineIds = lineIds
        .map((String value) => value.trim())
        .where((String value) => value.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (normalizedLineIds.isEmpty) {
      return;
    }

    final List<db.ProductionItem> selectedItems =
        await _resolveItemsForCompletion(
          lineIds: normalizedLineIds,
          stage: stage,
          completedQuantity: completedQuantity,
          productionItemIds: productionItemIds,
        );
    final String? normalizedNextWarehouseLineId =
        nextWarehouseLineId?.trim().isEmpty ?? true
        ? null
        : nextWarehouseLineId!.trim();
    final String nextStageCode = _nextStageCode(stage);
    final String? nextStageName = _stageDisplayName(nextStageCode);

    await _database.transaction(() async {
      for (final db.ProductionItem item in selectedItems) {
        await (_database.update(_database.productionItems)..where(
              (db.$ProductionItemsTable table) => table.id.equals(item.id),
            ))
            .write(
              db.ProductionItemsCompanion(
                status: Value(
                  nextStageCode == 'completed' ? 'completed' : 'pending',
                ),
                currentStageCode: Value(nextStageCode),
                currentStageName: Value(nextStageName),
                warehouseLineId: Value(normalizedNextWarehouseLineId),
                updatedAt: Value(now),
                localUpdatedAt: Value(now),
                isSynced: const Value(false),
                syncAction: const Value(actionCompleteOrderLinesStage),
              ),
            );
        await _insertStageEvent(
          id: _localUuid(),
          productionItemId: item.id,
          productionOrderId: item.productionOrderId,
          productionOrderDetailId: item.productionOrderDetailId,
          warehouseId: item.warehouseId ?? warehouseId,
          warehouseLineId: item.warehouseLineId,
          fromStageId: item.currentStageId,
          fromStageCode: item.currentStageCode,
          fromStageName: item.currentStageName,
          toStageId: null,
          toStageCode: nextStageCode,
          toStageName: nextStageName,
          eventType: actionCompleteOrderLinesStage,
          eventResult: nextStageCode == 'completed' ? 'completed' : 'moved',
          actorUserId: accountId,
          now: now,
        );
      }

      final Map<String, int> completedByLineId = <String, int>{};
      for (final db.ProductionItem item in selectedItems) {
        completedByLineId.update(
          item.productionOrderDetailId,
          (int value) => value + 1,
          ifAbsent: () => 1,
        );
      }

      for (final String lineId in normalizedLineIds) {
        final db.ProductionOrderDetail? detail =
            await (_database.select(_database.productionOrderDetails)..where(
                  (db.$ProductionOrderDetailsTable table) =>
                      table.id.equals(lineId),
                ))
                .getSingleOrNull();
        if (detail == null) {
          continue;
        }

        final int increment = completedByLineId[lineId] ?? 0;
        final String nextStageStatus = nextStageCode == 'completed'
            ? 'completed'
            : nextStageCode;

        await (_database.update(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.id.equals(lineId),
            ))
            .write(
              db.ProductionOrderDetailsCompanion(
                packedQuantity: nextStageCode == 'completed'
                    ? Value(detail.packedQuantity + increment)
                    : const Value.absent(),
                stageStatus: Value(nextStageStatus),
                currentStageCode: Value(nextStageCode),
                currentStageStatus: Value(nextStageStatus),
                warehouseLineId: Value(normalizedNextWarehouseLineId),
                updatedAt: Value(now),
                localUpdatedAt: Value(now),
                isSynced: const Value(false),
                syncAction: const Value(actionCompleteOrderLinesStage),
              ),
            );
        await _syncLocalWarehouseLineJobForDetail(
          detailId: lineId,
          warehouseId: warehouseId,
          actorUserId: accountId,
          now: now,
        );
      }

      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionCompleteOrderLinesStage,
        entityId: normalizedLineIds.length == 1
            ? normalizedLineIds.first
            : orderId,
        payload: <String, dynamic>{
          'orderId': orderId,
          'stage': stage,
          'lineIds': normalizedLineIds,
          'completedQuantity': completedQuantity,
          'productionItemIds': selectedItems
              .map((db.ProductionItem item) => item.id)
              .toList(growable: false),
          'productionItemRefs': selectedItems
              .map(
                (db.ProductionItem item) => <String, dynamic>{
                  'productionOrderDetailId': item.productionOrderDetailId,
                  'itemIdentifier': _stableItemIdentifier(item),
                },
              )
              .toList(growable: false),
          'nextWarehouseLineId': normalizedNextWarehouseLineId,
          'queueType': queueType,
        },
        now: now,
      );
    });
  }

  Future<void> queueAssignWarehouseLine({
    required String accountId,
    required String warehouseId,
    required String detailId,
    required String warehouseLineId,
    required String stageCode,
    required String queueType,
    required String stageStatus,
  }) async {
    final DateTime now = DateTime.now();
    final String normalizedStageCode = _normalizeStageValue(stageCode);

    await _database.transaction(() async {
      await (_database.update(_database.productionOrderDetails)..where(
            (db.$ProductionOrderDetailsTable table) =>
                table.id.equals(detailId),
          ))
          .write(
            db.ProductionOrderDetailsCompanion(
              warehouseLineId: Value(warehouseLineId),
              stageStatus: Value(stageStatus),
              currentStageCode: Value(normalizedStageCode),
              currentStageStatus: Value(stageStatus),
              updatedAt: Value(now),
              localUpdatedAt: Value(now),
              isSynced: const Value(false),
              syncAction: const Value(actionAssignWarehouseLine),
            ),
          );

      final List<db.ProductionItem> items =
          await (_database.select(_database.productionItems)..where(
                (db.$ProductionItemsTable table) =>
                    table.productionOrderDetailId.equals(detailId),
              ))
              .get();
      for (final db.ProductionItem item in items) {
        final String itemStage = _normalizeStageValue(
          item.currentStageCode ?? '',
        );
        if (itemStage != normalizedStageCode) {
          continue;
        }
        await (_database.update(_database.productionItems)..where(
              (db.$ProductionItemsTable table) => table.id.equals(item.id),
            ))
            .write(
              db.ProductionItemsCompanion(
                warehouseLineId: Value(warehouseLineId),
                updatedAt: Value(now),
                localUpdatedAt: Value(now),
                isSynced: const Value(false),
                syncAction: const Value(actionAssignWarehouseLine),
              ),
            );
      }
      await _syncLocalWarehouseLineJobForDetail(
        detailId: detailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );

      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionAssignWarehouseLine,
        entityId: detailId,
        payload: <String, dynamic>{
          'detailId': detailId,
          'warehouseLineId': warehouseLineId,
          'stageCode': stageCode,
          'queueType': queueType,
          'stageStatus': stageStatus,
          'contextWarehouseId': warehouseId,
        },
        now: now,
      );
    });
  }

  Future<void> queueReleaseWarehouseLine({
    required String accountId,
    required String warehouseId,
    required String detailId,
    required String warehouseLineId,
  }) async {
    final DateTime now = DateTime.now();
    final String normalizedWarehouseLineId = warehouseLineId.trim();
    if (normalizedWarehouseLineId.isEmpty) {
      throw StateError('Warehouse line is required to release this detail.');
    }

    await _database.transaction(() async {
      await (_database.update(_database.productionOrderDetails)..where(
            (db.$ProductionOrderDetailsTable table) =>
                table.id.equals(detailId),
          ))
          .write(
            db.ProductionOrderDetailsCompanion(
              warehouseLineId: const Value(null),
              updatedAt: Value(now),
              localUpdatedAt: Value(now),
              isSynced: const Value(false),
              syncAction: const Value(actionReleaseWarehouseLine),
            ),
          );

      final List<db.ProductionItem> items =
          await (_database.select(_database.productionItems)..where(
                (db.$ProductionItemsTable table) =>
                    table.productionOrderDetailId.equals(detailId),
              ))
              .get();
      for (final db.ProductionItem item in items) {
        if ((item.warehouseLineId?.trim() ?? '') != normalizedWarehouseLineId) {
          continue;
        }
        await (_database.update(_database.productionItems)..where(
              (db.$ProductionItemsTable table) => table.id.equals(item.id),
            ))
            .write(
              db.ProductionItemsCompanion(
                warehouseLineId: const Value(null),
                updatedAt: Value(now),
                localUpdatedAt: Value(now),
                isSynced: const Value(false),
                syncAction: const Value(actionReleaseWarehouseLine),
              ),
            );
      }
      await _syncLocalWarehouseLineJobForDetail(
        detailId: detailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );

      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionReleaseWarehouseLine,
        entityId: detailId,
        payload: <String, dynamic>{
          'detailId': detailId,
          'warehouseLineId': normalizedWarehouseLineId,
          'contextWarehouseId': warehouseId,
        },
        now: now,
      );
    });
  }

  Future<void> queueHoldProductionItem({
    required String accountId,
    required String warehouseId,
    required ProductionUnitItem item,
    required String reason,
  }) async {
    final DateTime now = DateTime.now();

    await _database.transaction(() async {
      await _updateProductionItemById(
        item.id,
        db.ProductionItemsCompanion(
          isHold: const Value(true),
          holdReason: Value(reason),
          heldAt: Value(now),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
          syncAction: const Value(actionHoldProductionItem),
        ),
      );
      await _syncLocalWarehouseLineJobForDetail(
        detailId: item.productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionHoldProductionItem,
        entityId: item.id,
        payload: <String, dynamic>{
          'itemId': item.id,
          'productionOrderDetailId': item.productionOrderDetailId,
          'itemIdentifier': _stableItemIdentifier(item),
          'reason': reason,
        },
        now: now,
      );
    });
  }

  Future<void> queueSendProductionItemToStain({
    required String accountId,
    required String warehouseId,
    required ProductionUnitItem item,
    required String reason,
  }) async {
    final DateTime now = DateTime.now();
    final db.ProductionItem? localItem =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) => table.id.equals(item.id),
            ))
            .getSingleOrNull();
    if (localItem == null) {
      throw StateError('The selected item is not available in local cache.');
    }

    await _database.transaction(() async {
      await _updateProductionItemById(
        item.id,
        db.ProductionItemsCompanion(
          isStain: const Value(true),
          stainReason: Value(reason),
          stainTaggedAt: Value(now),
          status: const Value('stain'),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
          syncAction: const Value(actionSendProductionItemToStain),
        ),
      );
      await _insertStageEvent(
        id: _localUuid(),
        productionItemId: item.id,
        productionOrderId: localItem.productionOrderId,
        productionOrderDetailId: item.productionOrderDetailId,
        warehouseId: warehouseId,
        warehouseLineId: item.warehouseLineId,
        fromStageId: item.currentStageId,
        fromStageCode: item.currentStageCode,
        fromStageName: item.currentStageName,
        toStageId: null,
        toStageCode: 'stain',
        toStageName: 'Stain',
        eventType: 'sent_to_stain',
        eventResult: 'sent_to_stain',
        reason: reason,
        metadata: <String, dynamic>{
          'unitNumber': item.unitNumber,
          'itemIdentifier': _stableItemIdentifier(item),
        },
        actorUserId: accountId,
        now: now,
      );
      await _syncLocalWarehouseLineJobForDetail(
        detailId: item.productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionSendProductionItemToStain,
        entityId: item.id,
        payload: <String, dynamic>{
          'itemId': item.id,
          'productionOrderDetailId': item.productionOrderDetailId,
          'itemIdentifier': _stableItemIdentifier(item),
          'reason': reason,
        },
        now: now,
      );
    });
  }

  Future<void> queueReturnProductionItemFromStain({
    required String accountId,
    required String warehouseId,
    required String productionItemId,
  }) async {
    final DateTime now = DateTime.now();
    final db.ProductionItem? localItem =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.id.equals(productionItemId),
            ))
            .getSingleOrNull();
    if (localItem == null) {
      throw StateError('The stain item is not available in local cache.');
    }

    final String fallbackStageCode = _normalizeStageValue(
      localItem.currentStageCode ?? '',
    );
    final String fallbackStageName =
        localItem.currentStageName ??
        _stageDisplayName(fallbackStageCode) ??
        fallbackStageCode;

    await _database.transaction(() async {
      await _updateProductionItemById(
        productionItemId,
        db.ProductionItemsCompanion(
          isStain: const Value(false),
          stainReason: const Value(null),
          stainTaggedAt: const Value(null),
          status: Value(localItem.isRedo ? 'redo' : 'pending'),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
          syncAction: const Value(actionReturnProductionItemFromStain),
        ),
      );
      await _insertStageEvent(
        id: _localUuid(),
        productionItemId: localItem.id,
        productionOrderId: localItem.productionOrderId,
        productionOrderDetailId: localItem.productionOrderDetailId,
        warehouseId: warehouseId,
        warehouseLineId: localItem.warehouseLineId,
        fromStageId: null,
        fromStageCode: 'stain',
        fromStageName: 'Stain',
        toStageId: localItem.currentStageId,
        toStageCode: localItem.currentStageCode ?? fallbackStageCode,
        toStageName: fallbackStageName,
        eventType: 'returned_from_stain',
        eventResult: 'returned_from_stain',
        metadata: <String, dynamic>{
          'unitNumber': localItem.unitNumber,
          'itemIdentifier': _stableItemIdentifier(_mapProductionUnitItem(localItem)),
        },
        actorUserId: accountId,
        now: now,
      );
      await _refreshDetailIssueCounters(
        localItem.productionOrderDetailId,
        now: now,
      );
      await _syncLocalWarehouseLineJobForDetail(
        detailId: localItem.productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionReturnProductionItemFromStain,
        entityId: localItem.id,
        payload: <String, dynamic>{
          'itemId': localItem.id,
          'productionOrderDetailId': localItem.productionOrderDetailId,
          'itemIdentifier': _stableItemIdentifier(
            _mapProductionUnitItem(localItem),
          ),
        },
        now: now,
      );
    });
  }

  Future<void> queueRejectProductionItemFromStain({
    required String accountId,
    required String warehouseId,
    required String productionItemId,
    String? reason,
  }) async {
    final DateTime now = DateTime.now();
    final db.ProductionItem? localItem =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.id.equals(productionItemId),
            ))
            .getSingleOrNull();
    if (localItem == null) {
      throw StateError('The stain item is not available in local cache.');
    }
    final String normalizedReason = reason?.trim() ?? '';
    final String rejectReason = normalizedReason.isNotEmpty
        ? normalizedReason
        : (localItem.stainReason?.trim().isNotEmpty ?? false)
        ? localItem.stainReason!.trim()
        : 'Rejected from stain.';

    await _database.transaction(() async {
      await _updateProductionItemById(
        productionItemId,
        db.ProductionItemsCompanion(
          isHold: const Value(false),
          holdReason: const Value(null),
          heldAt: const Value(null),
          isStain: const Value(false),
          stainTaggedAt: const Value(null),
          status: const Value('rejected'),
          rejectReason: Value(rejectReason),
          rejectedStageId: Value(localItem.currentStageId),
          rejectedStageCode: Value(localItem.currentStageCode),
          rejectedStageName: Value(localItem.currentStageName),
          rejectedBy: Value(accountId),
          rejectionStatus: const Value('pending_review'),
          rejectionResolutionNote: const Value(null),
          rejectedAt: Value(now),
          completedAt: Value(now),
          warehouseLineId: const Value(null),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
          syncAction: const Value(actionRejectProductionItemFromStain),
        ),
      );
      await _insertStageEvent(
        id: _localUuid(),
        productionItemId: localItem.id,
        productionOrderId: localItem.productionOrderId,
        productionOrderDetailId: localItem.productionOrderDetailId,
        warehouseId: warehouseId,
        warehouseLineId: localItem.warehouseLineId,
        fromStageId: null,
        fromStageCode: 'stain',
        fromStageName: 'Stain',
        toStageId: null,
        toStageCode: 'rejected',
        toStageName: 'Rejected',
        eventType: 'rejected_from_stain',
        eventResult: 'rejected_from_stain',
        reason: rejectReason,
        metadata: <String, dynamic>{
          'unitNumber': localItem.unitNumber,
          'itemIdentifier': _stableItemIdentifier(
            _mapProductionUnitItem(localItem),
          ),
        },
        actorUserId: accountId,
        now: now,
      );
      await _refreshDetailIssueCounters(
        localItem.productionOrderDetailId,
        now: now,
      );
      await _syncLocalWarehouseLineJobForDetail(
        detailId: localItem.productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionRejectProductionItemFromStain,
        entityId: localItem.id,
        payload: <String, dynamic>{
          'itemId': localItem.id,
          'productionOrderDetailId': localItem.productionOrderDetailId,
          'itemIdentifier': _stableItemIdentifier(
            _mapProductionUnitItem(localItem),
          ),
          'reason': rejectReason,
        },
        now: now,
      );
    });
  }

  Future<void> queueInspectProductionQcItem({
    required String accountId,
    required String warehouseId,
    required ProductionUnitItem item,
    required String resolution,
    String? returnStageId,
  }) async {
    final DateTime now = DateTime.now();
    final bool isPass = resolution.trim().toLowerCase() == 'pass';
    final db.ProductionItem? localItem =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) => table.id.equals(item.id),
            ))
            .getSingleOrNull();
    if (localItem == null) {
      throw StateError('The QC item is not available in local cache.');
    }

    final String currentStageCode = _normalizeStageValue(
      localItem.currentStageCode ?? item.currentStageCode ?? '',
    );
    final String nextStageCode = _nextStageCode(currentStageCode);
    final bool hasNextStage = nextStageCode != 'completed';
    final String fallbackReturnStageCode = _previousStageCode(currentStageCode);
    final _StageSnapshot? targetStage = isPass
        ? (hasNextStage ? await _resolveStageByCode(nextStageCode) : null)
        : await _resolveStageById(returnStageId) ??
              await _resolveStageByCode(fallbackReturnStageCode);
    final int? targetStageSortOrder = isPass
        ? (hasNextStage
              ? await _resolveStageSortOrderForVariant(
                  productVariantId: localItem.productVariantId,
                  stageId: targetStage?.id,
                  stageCode: targetStage?.code ?? nextStageCode,
                )
              : localItem.currentStageSortOrder)
        : await _resolveStageSortOrderForVariant(
            productVariantId: localItem.productVariantId,
            stageId: targetStage?.id,
            stageCode: targetStage?.code ?? fallbackReturnStageCode,
          );
    final String fallbackStageCode = isPass
        ? (hasNextStage ? nextStageCode : currentStageCode)
        : (targetStage?.code ?? fallbackReturnStageCode);
    final String fallbackStageName = isPass
        ? (hasNextStage
              ? _stageDisplayName(nextStageCode) ?? nextStageCode
              : (localItem.currentStageName ??
                    item.currentStageName ??
                    item.currentStageCode ??
                    currentStageCode))
        : (targetStage?.name ??
              _stageDisplayName(fallbackReturnStageCode) ??
              fallbackReturnStageCode);

    await _database.transaction(() async {
      await _updateProductionItemById(
        item.id,
        db.ProductionItemsCompanion(
          isHold: const Value(false),
          holdReason: const Value(null),
          heldAt: const Value(null),
          isStain: const Value(false),
          stainReason: const Value(null),
          stainTaggedAt: const Value(null),
          warehouseLineId: const Value(null),
          isRedo: Value(!isPass),
          status: Value(
            isPass ? (hasNextStage ? 'pending' : 'completed') : 'redo',
          ),
          currentStageId: Value(
            isPass
                ? (hasNextStage ? targetStage?.id : localItem.currentStageId)
                : targetStage?.id,
          ),
          currentStageCode: Value(targetStage?.code ?? fallbackStageCode),
          currentStageName: Value(targetStage?.name ?? fallbackStageName),
          currentStageSortOrder: Value(targetStageSortOrder),
          redoCount: Value(
            isPass ? localItem.redoCount : localItem.redoCount + 1,
          ),
          redoReturnTargetStageId: Value(
            isPass ? null : localItem.currentStageId,
          ),
          redoReturnTargetStageCode: Value(
            isPass ? null : localItem.currentStageCode,
          ),
          redoReturnTargetStageName: Value(
            isPass ? null : localItem.currentStageName,
          ),
          redoReturnTargetStageSortOrder: Value(
            isPass ? null : localItem.currentStageSortOrder,
          ),
          lastQcResult: Value(isPass ? 'pass' : 'send_back'),
          completedAt: Value(isPass && !hasNextStage ? now : null),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
          syncAction: const Value(actionInspectProductionQcItem),
        ),
      );
      await _refreshDetailIssueCounters(item.productionOrderDetailId, now: now);
      await _syncLocalWarehouseLineJobForDetail(
        detailId: item.productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionInspectProductionQcItem,
        entityId: item.id,
        payload: <String, dynamic>{
          'itemId': item.id,
          'productionOrderDetailId': item.productionOrderDetailId,
          'itemIdentifier': _stableItemIdentifier(item),
          'resolution': resolution,
          'returnStageId': returnStageId,
        },
        now: now,
      );
    });
  }

  Future<void> queueCompleteRedoProductionItem({
    required String accountId,
    required String warehouseId,
    required ProductionUnitItem item,
  }) async {
    final DateTime now = DateTime.now();
    final db.ProductionItem? localItem =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) => table.id.equals(item.id),
            ))
            .getSingleOrNull();
    if (localItem == null) {
      throw StateError('The redo item is not available in local cache.');
    }
    final String targetStageCode =
        localItem.redoReturnTargetStageCode?.trim().isNotEmpty == true
        ? _normalizeStageValue(localItem.redoReturnTargetStageCode!)
        : _nextStageCode(item.currentStageCode ?? '');
    final _StageSnapshot? targetStage =
        localItem.redoReturnTargetStageId?.trim().isNotEmpty == true
        ? await _resolveStageById(localItem.redoReturnTargetStageId)
        : await _resolveStageByCode(targetStageCode);
    final int? targetStageSortOrder =
        localItem.redoReturnTargetStageSortOrder ??
        await _resolveStageSortOrderForVariant(
          productVariantId: localItem.productVariantId,
          stageId: targetStage?.id,
          stageCode: targetStage?.code ?? targetStageCode,
        );

    await _database.transaction(() async {
      await _updateProductionItemById(
        item.id,
        db.ProductionItemsCompanion(
          warehouseLineId: const Value(null),
          isRedo: const Value(false),
          status: const Value('pending'),
          currentStageId: Value(targetStage?.id),
          currentStageCode: Value(targetStage?.code ?? targetStageCode),
          currentStageName: Value(
            targetStage?.name ?? _stageDisplayName(targetStageCode),
          ),
          currentStageSortOrder: Value(targetStageSortOrder),
          redoReturnTargetStageId: const Value(null),
          redoReturnTargetStageCode: const Value(null),
          redoReturnTargetStageName: const Value(null),
          redoReturnTargetStageSortOrder: const Value(null),
          completedAt: const Value(null),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
          syncAction: const Value(actionCompleteRedoProductionItem),
        ),
      );
      await _refreshDetailIssueCounters(item.productionOrderDetailId, now: now);
      await _syncLocalWarehouseLineJobForDetail(
        detailId: item.productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionCompleteRedoProductionItem,
        entityId: item.id,
        payload: <String, dynamic>{
          'itemId': item.id,
          'productionOrderDetailId': item.productionOrderDetailId,
          'itemIdentifier': _stableItemIdentifier(item),
        },
        now: now,
      );
    });
  }

  Future<void> queueRejectProductionStageItem({
    required String accountId,
    required String warehouseId,
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String reason,
    required List<RejectedPanelDraft> rejectedPanels,
  }) async {
    final String normalizedDetailId = productionOrderDetailId.trim();
    final String normalizedItemIdentifier = itemIdentifier.trim();
    final String normalizedReason = reason.trim();
    if (!_looksLikeUuid(normalizedDetailId)) {
      throw StateError('Production order detail id must be a valid UUID.');
    }
    if (normalizedItemIdentifier.isEmpty) {
      throw StateError('Item identifier is required.');
    }
    if (normalizedReason.isEmpty) {
      throw StateError('Reject reason is required.');
    }
    if (normalizedReason.length > 240) {
      throw StateError('Reject reason must be 240 characters or fewer.');
    }
    if (rejectedPanels.isEmpty) {
      throw StateError('Select at least one rejected panel.');
    }
    for (final RejectedPanelDraft panel in rejectedPanels) {
      if (panel.productCategoryPanelId.trim().isEmpty ||
          panel.panelCode.trim().isEmpty ||
          panel.panelName.trim().isEmpty) {
        throw StateError(
          'Each rejected panel must include panel id, code, and name.',
        );
      }
      final String? problemNote = panel.problemNote?.trim();
      if (problemNote != null && problemNote.length > 240) {
        throw StateError('Panel problem note must be 240 characters or fewer.');
      }
    }
    final DateTime now = DateTime.now();
    final db.ProductionItem? item = await _findItemForIdentifier(
      detailId: normalizedDetailId,
      itemIdentifier: normalizedItemIdentifier,
    );
    if (item == null) {
      throw StateError('The selected unit is not available in local cache.');
    }
    final String eventId = _localUuid();
    final List<Map<String, dynamic>> rejectedPanelPayload = rejectedPanels
        .map((RejectedPanelDraft panel) => panel.toRpcJson())
        .toList(growable: false);

    await _database.transaction(() async {
      await (_database.delete(_database.productionItemRejectedPanels)..where(
            (db.$ProductionItemRejectedPanelsTable table) =>
                table.productionItemId.equals(item.id),
          ))
          .go();
      await _updateProductionItemById(
        item.id,
        db.ProductionItemsCompanion(
          isHold: const Value(false),
          holdReason: const Value(null),
          heldAt: const Value(null),
          isStain: const Value(false),
          stainReason: const Value(null),
          stainTaggedAt: const Value(null),
          isRedo: const Value(false),
          lastQcResult: const Value('reject'),
          status: const Value('rejected'),
          rejectReason: Value(normalizedReason),
          rejectedStageId: Value(item.currentStageId),
          rejectedStageCode: Value(item.currentStageCode),
          rejectedStageName: Value(item.currentStageName),
          rejectedBy: Value(accountId),
          rejectionStatus: const Value('pending_review'),
          rejectionResolutionNote: const Value(null),
          rejectedAt: Value(now),
          completedAt: Value(now),
          warehouseLineId: const Value(null),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
          syncAction: const Value(actionRejectProductionStageItem),
        ),
      );
      for (final RejectedPanelDraft panel in rejectedPanels) {
        await _database
            .into(_database.productionItemRejectedPanels)
            .insert(
              db.ProductionItemRejectedPanelsCompanion.insert(
                id: _localUuid(),
                productionItemId: item.id,
                productCategoryPanelId: Value(
                  panel.productCategoryPanelId.trim(),
                ),
                panelCode: panel.panelCode.trim(),
                panelName: panel.panelName.trim(),
                problemNote: Value(
                  panel.problemNote?.trim().isEmpty ?? true
                      ? null
                      : panel.problemNote!.trim(),
                ),
                severity: const Value(null),
                createdAt: Value(now),
                createdBy: Value(accountId),
                isSynced: const Value(false),
                syncAction: const Value(actionRejectProductionStageItem),
                localUpdatedAt: Value(now),
              ),
            );
      }
      await _insertStageEvent(
        id: eventId,
        productionItemId: item.id,
        productionOrderId: item.productionOrderId,
        productionOrderDetailId: item.productionOrderDetailId,
        warehouseId: warehouseId,
        warehouseLineId: item.warehouseLineId,
        fromStageId: item.currentStageId,
        fromStageCode: item.currentStageCode,
        fromStageName: item.currentStageName,
        toStageId: item.currentStageId,
        toStageCode: item.currentStageCode,
        toStageName: item.currentStageName,
        eventType: 'rejected',
        eventResult: 'rejected',
        reason: normalizedReason,
        metadata: <String, dynamic>{
          'unitNumber': item.unitNumber,
          'rejectedPanels': rejectedPanelPayload,
        },
        actorUserId: accountId,
        now: now,
      );
      await _refreshDetailIssueCounters(productionOrderDetailId, now: now);
      await _syncLocalWarehouseLineJobForDetail(
        detailId: normalizedDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionRejectProductionStageItem,
        entityId: item.id,
        payload: <String, dynamic>{
          'productionOrderDetailId': normalizedDetailId,
          'itemIdentifier': normalizedItemIdentifier,
          'reason': normalizedReason,
          'rejectedPanels': rejectedPanelPayload,
        },
        now: now,
      );
    });
  }

  Future<void> queuePassRemainingQcStage({
    required String accountId,
    required String warehouseId,
    required String productionOrderDetailId,
  }) async {
    final DateTime now = DateTime.now();
    final List<db.ProductionItem> items =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.productionOrderDetailId.equals(productionOrderDetailId),
            ))
            .get();
    final List<db.ProductionItem> qcItems = items
        .where((db.ProductionItem item) {
          final String stageCode = _normalizeStageValue(
            item.currentStageCode ?? '',
          );
          final String status = item.status.trim().toLowerCase();
          return stageCode == 'qc' &&
              !item.isHold &&
              !item.isStain &&
              status != 'completed' &&
              status != 'rejected';
        })
        .toList(growable: false);

    await _database.transaction(() async {
      for (final db.ProductionItem item in qcItems) {
        final String nextStageCode = _nextStageCode(
          item.currentStageCode ?? '',
        );
        final bool hasNextStage = nextStageCode != 'completed';
        final _StageSnapshot? nextStage = hasNextStage
            ? await _resolveStageByCode(nextStageCode)
            : null;
        final int? nextStageSortOrder = hasNextStage
            ? await _resolveStageSortOrderForVariant(
                productVariantId: item.productVariantId,
                stageId: nextStage?.id,
                stageCode: nextStage?.code ?? nextStageCode,
              )
            : item.currentStageSortOrder;
        await _updateProductionItemById(
          item.id,
          db.ProductionItemsCompanion(
            warehouseLineId: const Value(null),
            isRedo: const Value(false),
            status: Value(hasNextStage ? 'pending' : 'completed'),
            currentStageId: Value(
              hasNextStage ? nextStage?.id : item.currentStageId,
            ),
            currentStageCode: Value(
              hasNextStage
                  ? (nextStage?.code ?? nextStageCode)
                  : item.currentStageCode,
            ),
            currentStageName: Value(
              hasNextStage
                  ? (nextStage?.name ?? _stageDisplayName(nextStageCode))
                  : item.currentStageName,
            ),
            currentStageSortOrder: Value(nextStageSortOrder),
            redoReturnTargetStageId: const Value(null),
            redoReturnTargetStageCode: const Value(null),
            redoReturnTargetStageName: const Value(null),
            redoReturnTargetStageSortOrder: const Value(null),
            lastQcResult: const Value('pass'),
            completedAt: Value(hasNextStage ? null : now),
            updatedAt: Value(now),
            localUpdatedAt: Value(now),
            isSynced: const Value(false),
            syncAction: const Value(actionPassRemainingQcStage),
          ),
        );
      }
      await _refreshDetailIssueCounters(productionOrderDetailId, now: now);
      await _syncLocalWarehouseLineJobForDetail(
        detailId: productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionPassRemainingQcStage,
        entityId: productionOrderDetailId,
        payload: <String, dynamic>{
          'productionOrderDetailId': productionOrderDetailId,
        },
        now: now,
      );
    });
  }

  Future<void> queueResizeRejectedItem({
    required String accountId,
    required String warehouseId,
    required String productionItemId,
    required String targetProductVariantId,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) async {
    final String normalizedItemId = productionItemId.trim();
    final String normalizedVariantId = targetProductVariantId.trim();
    final List<String> normalizedStageIds = requiredStageIds
        .map((String value) => value.trim())
        .where((String value) => value.isNotEmpty)
        .toList(growable: false);
    if (!_looksLikeUuid(normalizedItemId)) {
      throw StateError('Production item id must be a valid UUID.');
    }
    if (!_looksLikeUuid(normalizedVariantId)) {
      throw StateError('Select a valid target variant.');
    }
    if (normalizedStageIds.isEmpty) {
      throw StateError('Select at least one stage this item still needs.');
    }
    if (normalizedStageIds.first != returnStageId.trim()) {
      throw StateError('The return stage must match the first selected stage.');
    }

    final db.ProductionItem? item =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) => table.id.equals(normalizedItemId),
            ))
            .getSingleOrNull();
    if (item == null) {
      throw StateError('The rejected item is not available in local cache.');
    }
    _requireOpenRejectedItem(item);
    final db.ProductVariant? targetVariant =
        await (_database.select(_database.productVariants)..where(
              (db.$ProductVariantsTable table) =>
                  table.id.equals(normalizedVariantId) &
                  table.isActive.equals(true),
            ))
            .getSingleOrNull();
    if (targetVariant == null) {
      throw StateError('The selected target variant is not available offline.');
    }
    final _StageSnapshot? returnStage = await _resolveStageById(
      normalizedStageIds.first,
    );
    if (returnStage == null) {
      throw StateError('The selected return stage is not available offline.');
    }
    final int? targetStageSortOrder = await _resolveStageSortOrderForVariant(
      productVariantId: normalizedVariantId,
      stageId: returnStage.id,
      stageCode: returnStage.code,
    );
    final DateTime now = DateTime.now();
    final String targetDetailId = await _ensureResizeTargetDetail(
      accountId: accountId,
      item: item,
      targetProductVariantId: normalizedVariantId,
      returnStage: returnStage,
      now: now,
    );
    final String resolutionNote =
        'Queued offline resize to ${targetVariant.sku} and return to ${returnStage.name}.';

    await _database.transaction(() async {
      await (_database.delete(_database.productionItemRejectedPanels)..where(
            (db.$ProductionItemRejectedPanelsTable table) =>
                table.productionItemId.equals(item.id),
          ))
          .go();
      await _updateProductionItemById(
        item.id,
        db.ProductionItemsCompanion(
          productionOrderDetailId: Value(targetDetailId),
          productVariantId: Value(normalizedVariantId),
          warehouseLineId: const Value(null),
          isHold: const Value(false),
          holdReason: const Value(null),
          heldAt: const Value(null),
          isStain: const Value(false),
          stainReason: const Value(null),
          stainTaggedAt: const Value(null),
          isRedo: const Value(false),
          status: const Value('pending'),
          currentStageId: Value(returnStage.id),
          currentStageCode: Value(returnStage.code),
          currentStageName: Value(returnStage.name),
          currentStageSortOrder: Value(targetStageSortOrder),
          rejectionStatus: const Value('mutated'),
          rejectionResolutionNote: Value(resolutionNote),
          completedAt: const Value(null),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
          syncAction: const Value(actionResizeRejectedItem),
        ),
      );
      await _insertStageEvent(
        id: _localUuid(),
        productionItemId: item.id,
        productionOrderId: item.productionOrderId,
        productionOrderDetailId: targetDetailId,
        warehouseId: warehouseId,
        warehouseLineId: null,
        fromStageId: item.currentStageId,
        fromStageCode: item.currentStageCode,
        fromStageName: item.currentStageName,
        toStageId: returnStage.id,
        toStageCode: returnStage.code,
        toStageName: returnStage.name,
        eventType: actionResizeRejectedItem,
        eventResult: 'queued_offline',
        reason: item.rejectReason,
        metadata: <String, dynamic>{
          'sourceProductionOrderDetailId': item.productionOrderDetailId,
          'targetProductionOrderDetailId': targetDetailId,
          'targetProductVariantId': normalizedVariantId,
          'returnStageId': normalizedStageIds.first,
          'requiredStageIds': normalizedStageIds,
        },
        actorUserId: accountId,
        now: now,
      );
      if (targetDetailId != item.productionOrderDetailId) {
        await _syncLocalWarehouseLineJobForDetail(
          detailId: targetDetailId,
          warehouseId: warehouseId,
          actorUserId: accountId,
          now: now,
        );
      }
      await _syncLocalWarehouseLineJobForDetail(
        detailId: item.productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionResizeRejectedItem,
        entityId: item.id,
        payload: <String, dynamic>{
          'productionItemId': item.id,
          'sourceProductionOrderDetailId': item.productionOrderDetailId,
          'targetProductionOrderDetailId': targetDetailId,
          'targetProductVariantId': normalizedVariantId,
          'returnStageId': normalizedStageIds.first,
          'requiredStageIds': normalizedStageIds,
        },
        now: now,
      );
    });
  }

  Future<void> queueRecutRejectedItem({
    required String accountId,
    required String warehouseId,
    required String productionItemId,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) async {
    final String normalizedItemId = productionItemId.trim();
    final List<String> normalizedStageIds = requiredStageIds
        .map((String value) => value.trim())
        .where((String value) => value.isNotEmpty)
        .toList(growable: false);
    if (!_looksLikeUuid(normalizedItemId)) {
      throw StateError('Production item id must be a valid UUID.');
    }
    if (normalizedStageIds.isEmpty) {
      throw StateError('Select at least one stage this item still needs.');
    }
    if (normalizedStageIds.first != returnStageId.trim()) {
      throw StateError('The return stage must match the first selected stage.');
    }

    final db.ProductionItem? item =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) => table.id.equals(normalizedItemId),
            ))
            .getSingleOrNull();
    if (item == null) {
      throw StateError('The rejected item is not available in local cache.');
    }
    _requireOpenRejectedItem(item);
    final _StageSnapshot? returnStage = await _resolveStageById(
      normalizedStageIds.first,
    );
    if (returnStage == null) {
      throw StateError('The selected return stage is not available offline.');
    }
    final int? targetStageSortOrder = await _resolveStageSortOrderForVariant(
      productVariantId: item.productVariantId,
      stageId: returnStage.id,
      stageCode: returnStage.code,
    );
    final DateTime now = DateTime.now();
    final String resolutionNote =
        'Queued offline recut and return to ${returnStage.name}.';

    await _database.transaction(() async {
      await (_database.delete(_database.productionItemRejectedPanels)..where(
            (db.$ProductionItemRejectedPanelsTable table) =>
                table.productionItemId.equals(item.id),
          ))
          .go();
      await _updateProductionItemById(
        item.id,
        db.ProductionItemsCompanion(
          warehouseLineId: const Value(null),
          isHold: const Value(false),
          holdReason: const Value(null),
          heldAt: const Value(null),
          isStain: const Value(false),
          stainReason: const Value(null),
          stainTaggedAt: const Value(null),
          isRedo: const Value(false),
          status: const Value('pending'),
          currentStageId: Value(returnStage.id),
          currentStageCode: Value(returnStage.code),
          currentStageName: Value(returnStage.name),
          currentStageSortOrder: Value(targetStageSortOrder),
          rejectionStatus: const Value('returned_to_production'),
          rejectionResolutionNote: Value(resolutionNote),
          completedAt: const Value(null),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
          syncAction: const Value(actionRecutRejectedItem),
        ),
      );
      await _insertStageEvent(
        id: _localUuid(),
        productionItemId: item.id,
        productionOrderId: item.productionOrderId,
        productionOrderDetailId: item.productionOrderDetailId,
        warehouseId: warehouseId,
        warehouseLineId: null,
        fromStageId: item.currentStageId,
        fromStageCode: item.currentStageCode,
        fromStageName: item.currentStageName,
        toStageId: returnStage.id,
        toStageCode: returnStage.code,
        toStageName: returnStage.name,
        eventType: actionRecutRejectedItem,
        eventResult: 'queued_offline',
        reason: item.rejectReason,
        metadata: <String, dynamic>{
          'returnStageId': normalizedStageIds.first,
          'requiredStageIds': normalizedStageIds,
        },
        actorUserId: accountId,
        now: now,
      );
      await _syncLocalWarehouseLineJobForDetail(
        detailId: item.productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionRecutRejectedItem,
        entityId: item.id,
        payload: <String, dynamic>{
          'productionItemId': item.id,
          'productionOrderDetailId': item.productionOrderDetailId,
          'returnStageId': normalizedStageIds.first,
          'requiredStageIds': normalizedStageIds,
        },
        now: now,
      );
    });
  }

  Future<void> queueCombineRejectedItems({
    required String accountId,
    required String warehouseId,
    required String primaryProductionItemId,
    required String donorProductionItemId,
    required List<String> donorPanelKeys,
    required String returnStageId,
    required List<String> requiredStageIds,
  }) async {
    final String normalizedPrimaryId = primaryProductionItemId.trim();
    final String normalizedDonorId = donorProductionItemId.trim();
    final List<String> normalizedDonorPanelKeys = donorPanelKeys
        .map((String value) => value.trim())
        .where((String value) => value.isNotEmpty)
        .toList(growable: false);
    final List<String> normalizedStageIds = requiredStageIds
        .map((String value) => value.trim())
        .where((String value) => value.isNotEmpty)
        .toList(growable: false);
    if (!_looksLikeUuid(normalizedPrimaryId) || !_looksLikeUuid(normalizedDonorId)) {
      throw StateError('Both rejected items must have valid ids.');
    }
    if (normalizedPrimaryId == normalizedDonorId) {
      throw StateError('Choose a different donor item.');
    }
    if (normalizedDonorPanelKeys.isEmpty) {
      throw StateError('Select at least one donor panel.');
    }
    if (normalizedStageIds.isEmpty) {
      throw StateError('Select at least one stage the recovered item still needs.');
    }
    if (normalizedStageIds.first != returnStageId.trim()) {
      throw StateError('The return stage must match the first selected stage.');
    }

    final List<db.ProductionItem> items =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.id.isIn(<String>[normalizedPrimaryId, normalizedDonorId]),
            ))
            .get();
    db.ProductionItem? primaryItem;
    db.ProductionItem? donorItem;
    for (final db.ProductionItem row in items) {
      if (row.id == normalizedPrimaryId) {
        primaryItem = row;
      } else if (row.id == normalizedDonorId) {
        donorItem = row;
      }
    }
    if (primaryItem == null || donorItem == null) {
      throw StateError('One of the rejected items is not available in local cache.');
    }
    final db.ProductionItem primary = primaryItem;
    final db.ProductionItem donor = donorItem;
    _requireOpenRejectedItem(primary);
    _requireOpenRejectedItem(donor);
    final List<db.ProductVariant> combineVariants =
        await (_database.select(_database.productVariants)..where(
              (db.$ProductVariantsTable table) => table.id.isIn(<String>[
                primary.productVariantId,
                donor.productVariantId,
              ]),
            ))
            .get();
    final Map<String, db.ProductVariant> combineVariantsById =
        <String, db.ProductVariant>{
          for (final db.ProductVariant row in combineVariants) row.id: row,
        };
    final String primaryProductId =
        combineVariantsById[primary.productVariantId]?.productId ?? '';
    final String donorProductId =
        combineVariantsById[donor.productVariantId]?.productId ?? '';
    if (primaryProductId.isEmpty ||
        donorProductId.isEmpty ||
        primaryProductId != donorProductId) {
      throw StateError('The donor item must belong to the same product.');
    }

    final List<db.ProductionItemRejectedPanel> primaryRejectedPanels =
        await (_database.select(_database.productionItemRejectedPanels)..where(
              (db.$ProductionItemRejectedPanelsTable table) =>
                  table.productionItemId.equals(primary.id),
            ))
            .get();
    final List<db.ProductionItemRejectedPanel> donorRejectedPanels =
        await (_database.select(_database.productionItemRejectedPanels)..where(
              (db.$ProductionItemRejectedPanelsTable table) =>
                  table.productionItemId.equals(donor.id),
            ))
            .get();
    final Map<String, db.ProductionItemRejectedPanel> primaryRejectedByKey =
        <String, db.ProductionItemRejectedPanel>{
          for (final db.ProductionItemRejectedPanel row in primaryRejectedPanels)
            _normalizePanelKey(row.productCategoryPanelId, row.panelCode): row,
        };
    for (final String panelKey in normalizedDonorPanelKeys) {
      if (!primaryRejectedByKey.containsKey(panelKey)) {
        throw StateError('Selected donor panels must match the primary rejected panels.');
      }
    }
    if (primaryRejectedByKey.length != normalizedDonorPanelKeys.toSet().length) {
      throw StateError(
        'Select donor replacements for every rejected primary panel before combining.',
      );
    }

    final _StageSnapshot? returnStage = await _resolveStageById(
      normalizedStageIds.first,
    );
    if (returnStage == null) {
      throw StateError('The selected return stage is not available offline.');
    }
    final _StageSnapshot resolvedReturnStage = returnStage;
    final int? targetStageSortOrder = await _resolveStageSortOrderForVariant(
      productVariantId: primary.productVariantId,
      stageId: resolvedReturnStage.id,
      stageCode: resolvedReturnStage.code,
    );
    final Set<String> donorRejectedKeys = donorRejectedPanels
        .map(
          (db.ProductionItemRejectedPanel row) =>
              _normalizePanelKey(row.productCategoryPanelId, row.panelCode),
        )
        .toSet();
    final DateTime now = DateTime.now();
    final String resolutionNote =
        'Queued offline combine with unit ${donor.unitNumber}.';

    await _database.transaction(() async {
      await (_database.delete(_database.productionItemRejectedPanels)..where(
            (db.$ProductionItemRejectedPanelsTable table) =>
                table.productionItemId.equals(primary.id),
          ))
          .go();
      for (final MapEntry<String, db.ProductionItemRejectedPanel> entry
          in primaryRejectedByKey.entries) {
        if (donorRejectedKeys.contains(entry.key)) {
          continue;
        }
        final db.ProductionItemRejectedPanel panel = entry.value;
        await _database.into(_database.productionItemRejectedPanels).insert(
              db.ProductionItemRejectedPanelsCompanion.insert(
                id: _localUuid(),
                productionItemId: donor.id,
                productCategoryPanelId: Value(panel.productCategoryPanelId),
                panelCode: panel.panelCode,
                panelName: panel.panelName,
                problemNote: Value(panel.problemNote),
                severity: Value(panel.severity),
                createdAt: Value(now),
                createdBy: Value(accountId),
                isSynced: const Value(false),
                syncAction: const Value(actionCombineRejectedItems),
                localUpdatedAt: Value(now),
              ),
            );
      }
      for (final String panelKey in normalizedDonorPanelKeys) {
        final db.ProductionItemRejectedPanel panel = primaryRejectedByKey[panelKey]!;
        await _database.into(_database.productionItemPanelRepairs).insert(
              db.ProductionItemPanelRepairsCompanion.insert(
                id: _localUuid(),
                recoveredProductionItemId: primary.id,
                donorProductionItemId: donor.id,
                productCategoryPanelId: Value(panel.productCategoryPanelId),
                panelKey: panel.productCategoryPanelId?.trim().isNotEmpty == true
                    ? panel.productCategoryPanelId!
                    : panel.panelCode,
                panelCode: panel.panelCode,
                panelName: panel.panelName,
                createdAt: Value(now),
                createdBy: Value(accountId),
                isSynced: const Value(false),
                syncAction: const Value(actionCombineRejectedItems),
                localUpdatedAt: Value(now),
              ),
            );
      }
      await _updateProductionItemById(
        primary.id,
        db.ProductionItemsCompanion(
          warehouseLineId: const Value(null),
          isHold: const Value(false),
          holdReason: const Value(null),
          heldAt: const Value(null),
          isStain: const Value(false),
          stainReason: const Value(null),
          stainTaggedAt: const Value(null),
          isRedo: const Value(false),
          status: const Value('pending'),
          currentStageId: Value(resolvedReturnStage.id),
          currentStageCode: Value(resolvedReturnStage.code),
          currentStageName: Value(resolvedReturnStage.name),
          currentStageSortOrder: Value(targetStageSortOrder),
          rejectionStatus: const Value('mutated'),
          rejectionResolutionNote: Value(resolutionNote),
          completedAt: const Value(null),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
          syncAction: const Value(actionCombineRejectedItems),
        ),
      );
      await _updateProductionItemById(
        donor.id,
        db.ProductionItemsCompanion(
          rejectionResolutionNote: Value(
            'Queued offline donor for combine with unit ${primary.unitNumber}.',
          ),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
          syncAction: const Value(actionCombineRejectedItems),
        ),
      );
      await _insertStageEvent(
        id: _localUuid(),
        productionItemId: primary.id,
        productionOrderId: primary.productionOrderId,
        productionOrderDetailId: primary.productionOrderDetailId,
        warehouseId: warehouseId,
        warehouseLineId: null,
        fromStageId: primary.currentStageId,
        fromStageCode: primary.currentStageCode,
        fromStageName: primary.currentStageName,
        toStageId: resolvedReturnStage.id,
        toStageCode: resolvedReturnStage.code,
        toStageName: resolvedReturnStage.name,
        eventType: actionCombineRejectedItems,
        eventResult: 'queued_offline',
        reason: primary.rejectReason,
        metadata: <String, dynamic>{
          'donorProductionItemId': donor.id,
          'donorPanelKeys': normalizedDonorPanelKeys,
          'returnStageId': normalizedStageIds.first,
          'requiredStageIds': normalizedStageIds,
        },
        actorUserId: accountId,
        now: now,
      );
      await _syncLocalWarehouseLineJobForDetail(
        detailId: primary.productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _syncLocalWarehouseLineJobForDetail(
        detailId: donor.productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionCombineRejectedItems,
        entityId: primary.id,
        payload: <String, dynamic>{
          'primaryProductionItemId': primary.id,
          'donorProductionItemId': donor.id,
          'primaryProductionOrderDetailId': primary.productionOrderDetailId,
          'donorProductionOrderDetailId': donor.productionOrderDetailId,
          'donorPanelKeys': normalizedDonorPanelKeys,
          'returnStageId': normalizedStageIds.first,
          'requiredStageIds': normalizedStageIds,
        },
        now: now,
      );
    });
  }

  Future<void> queueScrapRejectedItem({
    required String accountId,
    required String warehouseId,
    required String productionItemId,
    required String reason,
  }) async {
    final String normalizedItemId = productionItemId.trim();
    final String normalizedReason = reason.trim();
    if (!_looksLikeUuid(normalizedItemId)) {
      throw StateError('Production item id must be a valid UUID.');
    }
    if (normalizedReason.isEmpty) {
      throw StateError('Enter a scrap reason.');
    }
    if (normalizedReason.length > 240) {
      throw StateError('Scrap reason must be 240 characters or fewer.');
    }

    final db.ProductionItem? item =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) => table.id.equals(normalizedItemId),
            ))
            .getSingleOrNull();
    if (item == null) {
      throw StateError('The rejected item is not available in local cache.');
    }
    _requireOpenRejectedItem(item);
    final DateTime now = DateTime.now();

    await _database.transaction(() async {
      await _updateProductionItemById(
        item.id,
        db.ProductionItemsCompanion(
          warehouseLineId: const Value(null),
          rejectionStatus: const Value('scrapped'),
          rejectionResolutionNote: Value(normalizedReason),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
          syncAction: const Value(actionScrapRejectedItem),
        ),
      );
      await _insertStageEvent(
        id: _localUuid(),
        productionItemId: item.id,
        productionOrderId: item.productionOrderId,
        productionOrderDetailId: item.productionOrderDetailId,
        warehouseId: warehouseId,
        warehouseLineId: null,
        fromStageId: item.currentStageId,
        fromStageCode: item.currentStageCode,
        fromStageName: item.currentStageName,
        toStageId: item.currentStageId,
        toStageCode: item.currentStageCode,
        toStageName: item.currentStageName,
        eventType: actionScrapRejectedItem,
        eventResult: 'queued_offline',
        reason: normalizedReason,
        actorUserId: accountId,
        now: now,
      );
      await _syncLocalWarehouseLineJobForDetail(
        detailId: item.productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionScrapRejectedItem,
        entityId: item.id,
        payload: <String, dynamic>{
          'productionItemId': item.id,
          'productionOrderDetailId': item.productionOrderDetailId,
          'reason': normalizedReason,
        },
        now: now,
      );
    });
  }

  Future<void> queueResolveHeldItem({
    required String accountId,
    required String warehouseId,
    required String productionItemId,
    required String resolution,
    String? reason,
  }) async {
    final DateTime now = DateTime.now();
    final db.ProductionItem? item =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.id.equals(productionItemId),
            ))
            .getSingleOrNull();
    if (item == null) {
      throw StateError('The held item is not available in local cache.');
    }
    final bool proceed = resolution.trim().toLowerCase() == 'proceed';

    await _database.transaction(() async {
      await _updateProductionItemById(
        item.id,
        db.ProductionItemsCompanion(
          isHold: const Value(false),
          holdReason: proceed ? const Value(null) : Value(reason),
          heldAt: const Value(null),
          status: Value(proceed ? 'pending' : 'rejected'),
          rejectedAt: proceed ? const Value(null) : Value(now),
          updatedAt: Value(now),
          localUpdatedAt: Value(now),
          isSynced: const Value(false),
          syncAction: const Value(actionResolveHeldItem),
        ),
      );
      await _refreshDetailIssueCounters(item.productionOrderDetailId, now: now);
      await _syncLocalWarehouseLineJobForDetail(
        detailId: item.productionOrderDetailId,
        warehouseId: warehouseId,
        actorUserId: accountId,
        now: now,
      );
      await _enqueueProductionAction(
        accountId: accountId,
        warehouseId: warehouseId,
        actionType: actionResolveHeldItem,
        entityId: item.id,
        payload: <String, dynamic>{
          'itemId': item.id,
          'productionOrderDetailId': item.productionOrderDetailId,
          'itemIdentifier': _stableItemIdentifier(item),
          'productionItemId': productionItemId,
          'resolution': resolution,
          'reason': reason,
        },
        now: now,
      );
    });
  }

  Future<void> queuePackProductionItemIntoOpenBin({
    required String accountId,
    required String warehouseId,
    required String productionOrderDetailId,
    required String itemIdentifier,
    required String openBinId,
  }) async {
    final ProductionPackingTempBinSummary tempBin =
        await stagePackingItemInTempBin(
          accountId: accountId,
          warehouseId: warehouseId,
          productionOrderDetailId: productionOrderDetailId,
          itemIdentifier: itemIdentifier,
          actorUserId: accountId,
        );
    final String? tempBinId = tempBin.tempBinId?.trim();
    if (tempBinId == null || tempBinId.isEmpty) {
      throw StateError('Unable to stage the item into a packing temp bin.');
    }
    await queueTransferPackingTempBinToOpenBin(
      accountId: accountId,
      warehouseId: warehouseId,
      tempBinId: tempBinId,
      openBinId: openBinId,
      quantity: 1,
    );
  }

  Future<void> syncPendingActions({
    required String warehouseId,
    required ProductionOrderRemoteDataSource remoteDataSource,
    void Function(String tableName)? onTableSyncing,
  }) async {
    await syncDirtyProductionRows(
      warehouseId: warehouseId,
      remoteDataSource: remoteDataSource,
      onTableSyncing: onTableSyncing,
    );
  }

  Future<void> syncDirtyProductionRows({
    required String warehouseId,
    required ProductionOrderRemoteDataSource remoteDataSource,
    void Function(String tableName)? onTableSyncing,
  }) async {
    final _ProductionDirtyRows rows = await _loadDirtyProductionRows(
      warehouseId: warehouseId,
    );
    if (rows.isEmpty) {
      return;
    }
    if (rows.syncableCount == 0 && rows.legacyTempIdCount > 0) {
      throw StateError(
        'Legacy unsynced production rows still need the compatibility sync path.',
      );
    }

    final String requestId =
        'production_sync_${warehouseId}_${DateTime.now().microsecondsSinceEpoch}';

    for (final _ProductionDirtyTableBatch tableBatch in rows.tables) {
      final List<_ProductionDirtyRowsChunk> chunks = _chunkDirtyRows(
        rows: tableBatch.rows,
      );

      for (int chunkIndex = 0; chunkIndex < chunks.length; chunkIndex += 1) {
        onTableSyncing?.call(tableBatch.tableName);
        final _ProductionDirtyRowsChunk chunk = chunks[chunkIndex];
        final List<String> acceptedIds = await remoteDataSource
            .syncOfflineProductionRowsChunk(
              tableName: tableBatch.tableName,
              rows: chunk.payloadRows,
              warehouseId: warehouseId,
              requestId: requestId,
              chunkIndex: chunkIndex,
            );
        final Set<String> acceptedIdSet = acceptedIds.toSet();
        final List<_DirtySyncRow> acknowledgedRows = chunk.rows
            .where((_DirtySyncRow row) => acceptedIdSet.contains(row.id))
            .toList(growable: false);

        if (acknowledgedRows.length != chunk.rows.length) {
          throw StateError(
            'Supabase acknowledged ${acceptedIds.length} of ${chunk.rows.length} '
            'rows for ${tableBatch.tableName} chunk $chunkIndex.',
          );
        }

        await _database.transaction(() async {
          await _markRowsSyncedIfUnchanged(
            tableName: tableBatch.tableName,
            rows: acknowledgedRows,
            syncedAt: DateTime.now(),
          );
        });
      }
    }

    if (!rows.hasLegacyTempIds) {
      final _ProductionDirtyRows remainingRows = await _loadDirtyProductionRows(
        warehouseId: warehouseId,
      );
      if (remainingRows.isEmpty) {
        await _database.transaction(() async {
          await _markLocalFirstQueueItemsSynced(
            warehouseId: warehouseId,
            syncedAt: DateTime.now(),
          );
        });
      }
    }
  }

  bool _isProductionQueueAction(String actionType) {
    return <String>{
      actionCompleteOrderLinesStage,
      actionAssignWarehouseLine,
      actionReleaseWarehouseLine,
      actionHoldProductionItem,
      actionSendProductionItemToStain,
      actionInspectProductionQcItem,
      actionCompleteRedoProductionItem,
      actionRejectProductionStageItem,
      actionResizeRejectedItem,
      actionRecutRejectedItem,
      actionCombineRejectedItems,
      actionScrapRejectedItem,
      actionPassRemainingQcStage,
      actionResolveHeldItem,
      actionPackProductionItemIntoOpenBin,
      actionStagePackingItemInTempBin,
      actionStartCuttingDetails,
      actionCompleteCuttingItem,
      actionCloseCuttingJobShort,
      actionCreateProductionOrder,
      actionTransferPackingTempBinToOpenBin,
    }.contains(actionType);
  }

  Future<int> countDirtyProductionRowsForWarehouse(String warehouseId) async {
    final _ProductionDirtyRows rows = await _loadDirtyProductionRows(
      warehouseId: warehouseId,
    );
    return rows.totalCount;
  }

  Future<_ProductionDirtyRows> _loadDirtyProductionRows({
    required String warehouseId,
  }) async {
    final List<db.ProductionOrder> orderRows =
        await (_database.select(_database.productionOrders)
              ..where(
                (db.$ProductionOrdersTable table) =>
                    table.warehouseId.equals(warehouseId),
              )
              ..orderBy(<OrderingTerm Function(db.$ProductionOrdersTable)>[
                (db.$ProductionOrdersTable table) =>
                    OrderingTerm.asc(table.localUpdatedAt),
                (db.$ProductionOrdersTable table) => OrderingTerm.asc(table.id),
              ]))
            .get();
    final List<db.ProductionOrder> dirtyOrderRows = orderRows
        .where((db.ProductionOrder row) => !row.isSynced)
        .toList(growable: false);
    final List<String> orderIds = orderRows
        .map((db.ProductionOrder row) => row.id)
        .toList(growable: false);
    final List<db.ProductionOrderDetail> detailRows;
    if (orderIds.isEmpty) {
      detailRows = const <db.ProductionOrderDetail>[];
    } else {
      final detailQuery = _database.select(_database.productionOrderDetails)
        ..where(
          (db.$ProductionOrderDetailsTable table) =>
              table.productionOrderId.isIn(orderIds) &
              table.isSynced.equals(false),
        )
        ..orderBy(<OrderingTerm Function(db.$ProductionOrderDetailsTable)>[
          (db.$ProductionOrderDetailsTable table) =>
              OrderingTerm.asc(table.localUpdatedAt),
          (db.$ProductionOrderDetailsTable table) => OrderingTerm.asc(table.id),
        ]);
      detailRows = await detailQuery.get();
    }
    final itemQuery = _database.select(_database.productionItems)
      ..where(
        (db.$ProductionItemsTable table) =>
            table.warehouseId.equals(warehouseId) &
            table.isSynced.equals(false),
      )
      ..orderBy(<OrderingTerm Function(db.$ProductionItemsTable)>[
        (db.$ProductionItemsTable table) =>
            OrderingTerm.asc(table.localUpdatedAt),
        (db.$ProductionItemsTable table) => OrderingTerm.asc(table.id),
      ]);
    final List<db.ProductionItem> itemRows = await itemQuery.get();
    final List<String> warehouseProductionItemIds =
        await (_database.selectOnly(_database.productionItems)
              ..addColumns(<Expression<Object>>[_database.productionItems.id])
              ..where(_database.productionItems.warehouseId.equals(warehouseId)))
            .map(
              (TypedResult row) =>
                  row.read(_database.productionItems.id) ?? '',
            )
            .get();
    final Set<String> warehouseProductionItemIdSet = warehouseProductionItemIds
        .where((String id) => id.trim().isNotEmpty)
        .toSet();
    final List<db.ProductionItemRejectedPanel> rejectedPanelRows =
        warehouseProductionItemIdSet.isEmpty
        ? const <db.ProductionItemRejectedPanel>[]
        : await (_database.select(_database.productionItemRejectedPanels)
              ..where(
                (db.$ProductionItemRejectedPanelsTable table) =>
                    table.productionItemId.isIn(warehouseProductionItemIdSet) &
                    table.isSynced.equals(false),
              )
              ..orderBy(
                <OrderingTerm Function(db.$ProductionItemRejectedPanelsTable)>[
                  (db.$ProductionItemRejectedPanelsTable table) =>
                      OrderingTerm.asc(table.localUpdatedAt),
                  (db.$ProductionItemRejectedPanelsTable table) =>
                      OrderingTerm.asc(table.id),
                ],
              ))
            .get();
    final List<db.ProductionItemPanelRepair> panelRepairRows =
        warehouseProductionItemIdSet.isEmpty
        ? const <db.ProductionItemPanelRepair>[]
        : await (_database.select(_database.productionItemPanelRepairs)
              ..where(
                (db.$ProductionItemPanelRepairsTable table) =>
                    (table.recoveredProductionItemId.isIn(
                          warehouseProductionItemIdSet,
                        ) |
                        table.donorProductionItemId.isIn(
                          warehouseProductionItemIdSet,
                        )) &
                    table.isSynced.equals(false),
              )
              ..orderBy(
                <OrderingTerm Function(db.$ProductionItemPanelRepairsTable)>[
                  (db.$ProductionItemPanelRepairsTable table) =>
                      OrderingTerm.asc(table.localUpdatedAt),
                  (db.$ProductionItemPanelRepairsTable table) =>
                      OrderingTerm.asc(table.id),
                ],
              ))
            .get();
    final tempBinQuery = _database.select(_database.productionPackingTempBins)
      ..where(
        (db.$ProductionPackingTempBinsTable table) =>
            table.warehouseId.equals(warehouseId) &
            table.isSynced.equals(false),
      )
      ..orderBy(<OrderingTerm Function(db.$ProductionPackingTempBinsTable)>[
        (db.$ProductionPackingTempBinsTable table) =>
            OrderingTerm.asc(table.localUpdatedAt),
        (db.$ProductionPackingTempBinsTable table) =>
            OrderingTerm.asc(table.id),
      ]);
    final List<db.ProductionPackingTempBin> tempBinRows = await tempBinQuery
        .get();
    final lineQuery = _database.select(_database.warehouseLines)
      ..where(
        (db.$WarehouseLinesTable table) =>
            table.warehouseId.equals(warehouseId) &
            table.isSynced.equals(false),
      )
      ..orderBy(<OrderingTerm Function(db.$WarehouseLinesTable)>[
        (db.$WarehouseLinesTable table) =>
            OrderingTerm.asc(table.localUpdatedAt),
        (db.$WarehouseLinesTable table) => OrderingTerm.asc(table.id),
      ]);
    final List<db.WarehouseLine> lineRows = await lineQuery.get();
    final groupQuery = _database.select(_database.warehouseStorageZoneGroups)
      ..where(
        (db.$WarehouseStorageZoneGroupsTable table) =>
            table.warehouseId.equals(warehouseId) &
            table.isSynced.equals(false),
      )
      ..orderBy(<OrderingTerm Function(db.$WarehouseStorageZoneGroupsTable)>[
        (db.$WarehouseStorageZoneGroupsTable table) =>
            OrderingTerm.asc(table.localUpdatedAt),
        (db.$WarehouseStorageZoneGroupsTable table) =>
            OrderingTerm.asc(table.id),
      ]);
    final List<db.WarehouseStorageZoneGroup> groupRows = await groupQuery.get();
    final jobQuery = _database.select(_database.warehouseLineJobs)
      ..where(
        (db.$WarehouseLineJobsTable table) =>
            table.warehouseId.equals(warehouseId) &
            table.isSynced.equals(false),
      )
      ..orderBy(<OrderingTerm Function(db.$WarehouseLineJobsTable)>[
        (db.$WarehouseLineJobsTable table) =>
            OrderingTerm.asc(table.localUpdatedAt),
        (db.$WarehouseLineJobsTable table) => OrderingTerm.asc(table.id),
      ]);
    final List<db.WarehouseLineJob> jobRows = await jobQuery.get();
    final storageBinQuery = _database.select(_database.warehouseStorageBins)
      ..where(
        (db.$WarehouseStorageBinsTable table) =>
            table.warehouseId.equals(warehouseId) &
            table.isSynced.equals(false),
      )
      ..orderBy(<OrderingTerm Function(db.$WarehouseStorageBinsTable)>[
        (db.$WarehouseStorageBinsTable table) =>
            OrderingTerm.asc(table.localUpdatedAt),
        (db.$WarehouseStorageBinsTable table) => OrderingTerm.asc(table.id),
      ]);
    final List<db.WarehouseStorageBin> storageBinRows = await storageBinQuery
        .get();
    final bulkEntryQuery = _database.select(_database.warehouseBulkEntries)
      ..where(
        (db.$WarehouseBulkEntriesTable table) =>
            table.warehouseId.equals(warehouseId) &
            table.isSynced.equals(false),
      )
      ..orderBy(<OrderingTerm Function(db.$WarehouseBulkEntriesTable)>[
        (db.$WarehouseBulkEntriesTable table) =>
            OrderingTerm.asc(table.localUpdatedAt),
        (db.$WarehouseBulkEntriesTable table) => OrderingTerm.asc(table.id),
      ]);
    final List<db.WarehouseBulkEntry> bulkEntryRows = await bulkEntryQuery
        .get();
    final eventQuery = _database.select(_database.productionItemStageEvents)
      ..where(
        (db.$ProductionItemStageEventsTable table) =>
            table.warehouseId.equals(warehouseId) &
            table.isSynced.equals(false),
      )
      ..orderBy(<OrderingTerm Function(db.$ProductionItemStageEventsTable)>[
        (db.$ProductionItemStageEventsTable table) =>
            OrderingTerm.asc(table.localUpdatedAt),
        (db.$ProductionItemStageEventsTable table) =>
            OrderingTerm.asc(table.id),
      ]);
    final List<db.ProductionItemStageEvent> eventRows = await eventQuery.get();
    final inventoryEventQuery =
        _database.select(_database.warehouseInventoryEvents)
          ..where(
            (db.$WarehouseInventoryEventsTable table) =>
                table.warehouseId.equals(warehouseId) &
                table.isSynced.equals(false),
          )
          ..orderBy(<OrderingTerm Function(db.$WarehouseInventoryEventsTable)>[
            (db.$WarehouseInventoryEventsTable table) =>
                OrderingTerm.asc(table.localUpdatedAt),
            (db.$WarehouseInventoryEventsTable table) =>
                OrderingTerm.asc(table.id),
          ]);
    final List<db.WarehouseInventoryEvent> inventoryEventRows =
        await inventoryEventQuery.get();

    final bool hasLegacyTempIds =
        dirtyOrderRows.any((db.ProductionOrder row) => !_isUuidLike(row.id)) ||
        detailRows.any(
          (db.ProductionOrderDetail row) => !_isUuidLike(row.id),
        ) ||
        itemRows.any((db.ProductionItem row) => !_isUuidLike(row.id)) ||
        rejectedPanelRows.any(
          (db.ProductionItemRejectedPanel row) => !_isUuidLike(row.id),
        ) ||
        panelRepairRows.any(
          (db.ProductionItemPanelRepair row) => !_isUuidLike(row.id),
        ) ||
        tempBinRows.any(
          (db.ProductionPackingTempBin row) => !_isUuidLike(row.id),
        ) ||
        lineRows.any((db.WarehouseLine row) => !_isUuidLike(row.id)) ||
        groupRows.any(
          (db.WarehouseStorageZoneGroup row) => !_isUuidLike(row.id),
        ) ||
        storageBinRows.any(
          (db.WarehouseStorageBin row) => !_isUuidLike(row.id),
        ) ||
        bulkEntryRows.any(
          (db.WarehouseBulkEntry row) => !_isUuidLike(row.id),
        ) ||
        jobRows.any((db.WarehouseLineJob row) => !_isUuidLike(row.id)) ||
        eventRows.any(
          (db.ProductionItemStageEvent row) => !_isUuidLike(row.id),
        ) ||
        inventoryEventRows.any(
          (db.WarehouseInventoryEvent row) => !_isUuidLike(row.id),
        );
    final int legacyTempIdCount =
        dirtyOrderRows
            .where((db.ProductionOrder row) => !_isUuidLike(row.id))
            .length +
        detailRows
            .where((db.ProductionOrderDetail row) => !_isUuidLike(row.id))
            .length +
        itemRows.where((db.ProductionItem row) => !_isUuidLike(row.id)).length +
        rejectedPanelRows
            .where((db.ProductionItemRejectedPanel row) => !_isUuidLike(row.id))
            .length +
        panelRepairRows
            .where((db.ProductionItemPanelRepair row) => !_isUuidLike(row.id))
            .length +
        tempBinRows
            .where((db.ProductionPackingTempBin row) => !_isUuidLike(row.id))
            .length +
        lineRows.where((db.WarehouseLine row) => !_isUuidLike(row.id)).length +
        groupRows
            .where((db.WarehouseStorageZoneGroup row) => !_isUuidLike(row.id))
            .length +
        storageBinRows
            .where((db.WarehouseStorageBin row) => !_isUuidLike(row.id))
            .length +
        bulkEntryRows
            .where((db.WarehouseBulkEntry row) => !_isUuidLike(row.id))
            .length +
        jobRows
            .where((db.WarehouseLineJob row) => !_isUuidLike(row.id))
            .length +
        eventRows
            .where((db.ProductionItemStageEvent row) => !_isUuidLike(row.id))
            .length +
        inventoryEventRows
            .where((db.WarehouseInventoryEvent row) => !_isUuidLike(row.id))
            .length;

    return _ProductionDirtyRows(
      productionOrders: dirtyOrderRows
          .where((db.ProductionOrder row) => _isUuidLike(row.id))
          .map(_orderSyncRow)
          .toList(),
      productionOrderDetails: detailRows
          .where((db.ProductionOrderDetail row) => _isUuidLike(row.id))
          .map(_detailSyncRow)
          .toList(),
      productionItems: itemRows
          .where((db.ProductionItem row) => _isUuidLike(row.id))
          .map(_itemSyncRow)
          .toList(),
      productionItemRejectedPanels: rejectedPanelRows
          .where((db.ProductionItemRejectedPanel row) => _isUuidLike(row.id))
          .map(_rejectedPanelSyncRow)
          .toList(),
      productionItemPanelRepairs: panelRepairRows
          .where((db.ProductionItemPanelRepair row) => _isUuidLike(row.id))
          .map(_panelRepairSyncRow)
          .toList(),
      productionPackingTempBins: tempBinRows
          .where((db.ProductionPackingTempBin row) => _isUuidLike(row.id))
          .map(_packingTempBinSyncRow)
          .toList(),
      warehouseLines: lineRows
          .where((db.WarehouseLine row) => _isUuidLike(row.id))
          .map(_warehouseLineSyncRow)
          .toList(),
      warehouseStorageZoneGroups: groupRows
          .where((db.WarehouseStorageZoneGroup row) => _isUuidLike(row.id))
          .map(_warehouseStorageZoneGroupSyncRow)
          .toList(),
      warehouseStorageBins: storageBinRows
          .where((db.WarehouseStorageBin row) => _isUuidLike(row.id))
          .map(_warehouseStorageBinSyncRow)
          .toList(),
      warehouseBulkEntries: bulkEntryRows
          .where((db.WarehouseBulkEntry row) => _isUuidLike(row.id))
          .map(_warehouseBulkEntrySyncRow)
          .toList(),
      warehouseLineJobs: jobRows
          .where((db.WarehouseLineJob row) => _isUuidLike(row.id))
          .map(_warehouseLineJobSyncRow)
          .toList(),
      productionItemStageEvents: eventRows
          .where((db.ProductionItemStageEvent row) => _isUuidLike(row.id))
          .map(_stageEventSyncRow)
          .toList(),
      warehouseInventoryEvents: inventoryEventRows
          .where((db.WarehouseInventoryEvent row) => _isUuidLike(row.id))
          .map(_warehouseInventoryEventSyncRow)
          .toList(),
      legacyTempIdCount: legacyTempIdCount,
      hasLegacyTempIds: hasLegacyTempIds,
    );
  }

  _DirtySyncRow _orderSyncRow(db.ProductionOrder row) {
    return _DirtySyncRow(
      id: row.id,
      localUpdatedAt: row.localUpdatedAt,
      payload: <String, dynamic>{
        'id': row.id,
        'warehouse_id': row.warehouseId,
        'po_number': row.poNumber,
        'customer_reference': row.customerReference,
        'customer_name': row.customerName,
        'priority': row.priority,
        'status': row.status,
        'due_date': _toIso(row.dueDate),
        'notes': row.notes,
        'total_quantity': row.totalQuantity,
        'created_at': _toIso(row.createdAt),
        'updated_at': _toIso(row.updatedAt ?? row.localUpdatedAt),
        'created_by': row.createdBy,
      },
    );
  }

  _DirtySyncRow _detailSyncRow(db.ProductionOrderDetail row) {
    return _DirtySyncRow(
      id: row.id,
      localUpdatedAt: row.localUpdatedAt,
      payload: <String, dynamic>{
        'id': row.id,
        'production_order_id': row.productionOrderId,
        'line_number': row.lineNumber,
        'product_variant_id': row.productVariantId,
        'requested_quantity': row.requestedQuantity,
        'notes': row.notes,
        'created_at': _toIso(row.createdAt),
        'created_by': row.createdBy,
        'assigned_stage': row.assignedStage,
        'stage_status': row.stageStatus,
        'warehouse_line_id': row.warehouseLineId,
        'current_stage_id': row.currentStageId,
        'current_stage_code': row.currentStageCode,
        'current_stage_status': row.currentStageStatus,
        'is_closed_short': row.isClosedShort,
        'closed_short_at': _toIso(row.closedShortAt),
        'closed_short_by': row.closedShortBy,
        'packed_quantity': row.packedQuantity,
        'updated_at': _toIso(row.updatedAt ?? row.localUpdatedAt),
      },
    );
  }

  _DirtySyncRow _itemSyncRow(db.ProductionItem row) {
    return _DirtySyncRow(
      id: row.id,
      localUpdatedAt: row.localUpdatedAt,
      payload: <String, dynamic>{
        'id': row.id,
        'production_order_id': row.productionOrderId,
        'production_order_detail_id': row.productionOrderDetailId,
        'product_variant_id': row.productVariantId,
        'unit_number': row.unitNumber,
        'current_stage_id': row.currentStageId,
        'current_stage_code': row.currentStageCode,
        'current_stage_name': row.currentStageName,
        'warehouse_line_id': row.warehouseLineId,
        'status': row.status,
        'is_hold': row.isHold,
        'hold_reason': row.holdReason,
        'held_at': _toIso(row.heldAt),
        'completed_at': _toIso(row.completedAt),
        'created_at': _toIso(row.createdAt),
        'updated_at': _toIso(row.updatedAt ?? row.localUpdatedAt),
        'warehouse_id': row.warehouseId,
        'current_stage_sort_order': row.currentStageSortOrder,
        'serial_code': row.serialCode,
        'is_redo': row.isRedo,
        'redo_count': row.redoCount,
        'last_qc_result': row.lastQcResult,
        'rejected_at': _toIso(row.rejectedAt),
        'is_stain': row.isStain,
        'stain_reason': row.stainReason,
        'stain_tagged_at': _toIso(row.stainTaggedAt),
        'redo_return_target_stage_id': row.redoReturnTargetStageId,
        'redo_return_target_stage_code': row.redoReturnTargetStageCode,
        'redo_return_target_stage_name': row.redoReturnTargetStageName,
        'redo_return_target_stage_sort_order':
            row.redoReturnTargetStageSortOrder,
        'reject_reason': row.rejectReason,
        'rejected_stage_id': row.rejectedStageId,
        'rejected_stage_code': row.rejectedStageCode,
        'rejected_stage_name': row.rejectedStageName,
        'rejected_by': row.rejectedBy,
        'rejection_status': row.rejectionStatus,
        'rejection_resolution_note': row.rejectionResolutionNote,
        'source_production_item_id': row.sourceProductionItemId,
        'inventory_origin': row.inventoryOrigin,
        'manual_inventory_note': row.manualInventoryNote,
        'manual_inventory_added_by': row.manualInventoryAddedBy,
        'manual_inventory_added_at': _toIso(row.manualInventoryAddedAt),
        'is_deleted': row.isDeleted,
      },
    );
  }

  _DirtySyncRow _packingTempBinSyncRow(db.ProductionPackingTempBin row) {
    return _DirtySyncRow(
      id: row.id,
      localUpdatedAt: row.localUpdatedAt,
      payload: <String, dynamic>{
        'id': row.id,
        'warehouse_id': row.warehouseId,
        'production_order_id': row.productionOrderId,
        'production_order_detail_id': row.productionOrderDetailId,
        'product_variant_id': row.productVariantId,
        'temp_bin_code': row.tempBinCode,
        'quantity': row.quantity,
        'status': row.status,
        'last_scanned_at': _toIso(row.lastScannedAt),
        'last_scanned_by': row.lastScannedBy,
        'transferred_open_bin_id': row.transferredOpenBinId,
        'transferred_at': _toIso(row.transferredAt),
        'created_at': _toIso(row.createdAt),
        'updated_at': _toIso(row.updatedAt ?? row.localUpdatedAt),
        'is_deleted': row.isDeleted,
      },
    );
  }

  _DirtySyncRow _rejectedPanelSyncRow(db.ProductionItemRejectedPanel row) {
    return _DirtySyncRow(
      id: row.id,
      localUpdatedAt: row.localUpdatedAt,
      payload: <String, dynamic>{
        'id': row.id,
        'production_item_id': row.productionItemId,
        'product_category_panel_id': row.productCategoryPanelId,
        'panel_code': row.panelCode,
        'panel_name': row.panelName,
        'problem_note': row.problemNote,
        'severity': row.severity,
        'created_at': _toIso(row.createdAt),
        'created_by': row.createdBy,
        'is_deleted': row.isDeleted,
      },
    );
  }

  _DirtySyncRow _panelRepairSyncRow(db.ProductionItemPanelRepair row) {
    return _DirtySyncRow(
      id: row.id,
      localUpdatedAt: row.localUpdatedAt,
      payload: <String, dynamic>{
        'id': row.id,
        'recovered_production_item_id': row.recoveredProductionItemId,
        'donor_production_item_id': row.donorProductionItemId,
        'product_category_panel_id': row.productCategoryPanelId,
        'panel_key': row.panelKey,
        'panel_code': row.panelCode,
        'panel_name': row.panelName,
        'created_at': _toIso(row.createdAt),
        'created_by': row.createdBy,
        'is_deleted': row.isDeleted,
      },
    );
  }

  _DirtySyncRow _warehouseLineSyncRow(db.WarehouseLine row) {
    return _DirtySyncRow(
      id: row.id,
      localUpdatedAt: row.localUpdatedAt,
      payload: <String, dynamic>{
        'id': row.id,
        'warehouse_id': row.warehouseId,
        'name': row.name,
        'production_stage_id': row.productionStageId,
        'created_at': _toIso(row.createdAt),
        'updated_at': _toIso(row.updatedAt ?? row.localUpdatedAt),
        'created_by': row.createdBy,
      },
    );
  }

  _DirtySyncRow _warehouseStorageZoneGroupSyncRow(
    db.WarehouseStorageZoneGroup row,
  ) {
    return _DirtySyncRow(
      id: row.id,
      localUpdatedAt: row.localUpdatedAt,
      payload: <String, dynamic>{
        'id': row.id,
        'warehouse_id': row.warehouseId,
        'zone_type': row.zoneType,
        'name': row.name,
        'label_prefix': row.labelPrefix,
        'rows_count': row.rowsCount,
        'columns_count': row.columnsCount,
        'created_at': _toIso(row.createdAt),
        'updated_at': _toIso(row.updatedAt ?? row.localUpdatedAt),
        'created_by': row.createdBy,
      },
    );
  }

  _DirtySyncRow _warehouseLineJobSyncRow(db.WarehouseLineJob row) {
    return _DirtySyncRow(
      id: row.id,
      localUpdatedAt: row.localUpdatedAt,
      payload: <String, dynamic>{
        'id': row.id,
        'warehouse_id': row.warehouseId,
        'warehouse_line_id': row.warehouseLineId,
        'production_order_id': row.productionOrderId,
        'production_order_detail_id': row.productionOrderDetailId,
        'stage_code': row.stageCode,
        'stage_name': row.stageName,
        'stage_status': row.stageStatus,
        'quantity': row.quantity,
        'started_at': _toIso(row.startedAt),
        'completed_at': _toIso(row.completedAt),
        'status': row.status,
        'created_at': _toIso(row.createdAt),
        'updated_at': _toIso(row.updatedAt ?? row.localUpdatedAt),
        'created_by': row.createdBy,
      },
    );
  }

  _DirtySyncRow _warehouseStorageBinSyncRow(db.WarehouseStorageBin row) {
    return _DirtySyncRow(
      id: row.id,
      localUpdatedAt: row.localUpdatedAt,
      payload: <String, dynamic>{
        'id': row.id,
        'warehouse_id': row.warehouseId,
        'group_id': row.groupId,
        'row_index': row.rowIndex,
        'column_index': row.columnIndex,
        'cell_label': row.cellLabel,
        'bin_code': row.binCode,
        'is_active': row.isActive,
        'packed_item_count': row.packedItemCount,
        'max_item_count': row.maxItemCount,
        'current_product_variant_id': row.currentProductVariantId,
        'current_production_order_detail_id':
            row.currentProductionOrderDetailId,
        'note': row.note,
        'created_at': _toIso(row.createdAt),
        'updated_at': _toIso(row.updatedAt ?? row.localUpdatedAt),
        'is_deleted': row.isDeleted,
      },
    );
  }

  _DirtySyncRow _warehouseBulkEntrySyncRow(db.WarehouseBulkEntry row) {
    return _DirtySyncRow(
      id: row.id,
      localUpdatedAt: row.localUpdatedAt,
      payload: <String, dynamic>{
        'id': row.id,
        'warehouse_id': row.warehouseId,
        'bulk_bin_id': row.bulkBinId,
        'source_open_bin_id': row.sourceOpenBinId,
        'product_variant_id': row.productVariantId,
        'production_order_detail_id': row.productionOrderDetailId,
        'entry_code': row.entryCode,
        'quantity': row.quantity,
        'status': row.status,
        'note': row.note,
        'created_at': _toIso(row.createdAt),
        'updated_at': _toIso(row.updatedAt ?? row.localUpdatedAt),
        'created_by': row.createdBy,
        'is_deleted': row.isDeleted,
      },
    );
  }

  _DirtySyncRow _stageEventSyncRow(db.ProductionItemStageEvent row) {
    final String normalizedEventType = _normalizeStageEventType(row.eventType);
    return _DirtySyncRow(
      id: row.id,
      localUpdatedAt: row.localUpdatedAt,
      payload: <String, dynamic>{
        'id': row.id,
        'production_item_id': row.productionItemId,
        'production_order_id': row.productionOrderId,
        'production_order_detail_id': row.productionOrderDetailId,
        'warehouse_id': row.warehouseId,
        'warehouse_line_id': row.warehouseLineId,
        'from_stage_id': row.fromStageId,
        'from_stage_code': row.fromStageCode,
        'from_stage_name': row.fromStageName,
        'to_stage_id': row.toStageId,
        'to_stage_code': row.toStageCode,
        'to_stage_name': row.toStageName,
        'event_type': normalizedEventType,
        'event_result': row.eventResult,
        'reason': row.reason,
        'metadata': row.metadata,
        'actor_user_id': row.actorUserId,
        'created_at': _toIso(row.createdAt),
        'is_deleted': row.isDeleted,
      },
    );
  }

  _DirtySyncRow _warehouseInventoryEventSyncRow(
    db.WarehouseInventoryEvent row,
  ) {
    final List<dynamic> productionItemIds = row.productionItemIdsJson == null
        ? const <dynamic>[]
        : jsonDecode(row.productionItemIdsJson!) as List<dynamic>;
    final dynamic metadata = row.metadataJson == null
        ? const <String, dynamic>{}
        : jsonDecode(row.metadataJson!);
    return _DirtySyncRow(
      id: row.id,
      localUpdatedAt: row.localUpdatedAt,
      payload: <String, dynamic>{
        'id': row.id,
        'warehouse_id': row.warehouseId,
        'event_type': row.eventType,
        'quantity': row.quantity,
        'production_order_id': row.productionOrderId,
        'from_zone_type': row.fromZoneType,
        'from_temp_bin_id': row.fromTempBinId,
        'from_bin_id': row.fromBinId,
        'from_label': row.fromLabel,
        'to_zone_type': row.toZoneType,
        'to_bin_id': row.toBinId,
        'to_bulk_entry_id': row.toBulkEntryId,
        'to_label': row.toLabel,
        'product_variant_id': row.productVariantId,
        'production_order_detail_id': row.productionOrderDetailId,
        'production_item_ids': productionItemIds,
        'metadata': metadata,
        'note': row.note,
        'created_at': _toIso(row.createdAt),
        'created_by': row.createdBy,
      },
    );
  }

  List<_ProductionDirtyRowsChunk> _chunkDirtyRows({
    required List<_DirtySyncRow> rows,
  }) {
    if (rows.isEmpty) {
      return const <_ProductionDirtyRowsChunk>[];
    }

    final List<_ProductionDirtyRowsChunk> chunks =
        <_ProductionDirtyRowsChunk>[];
    final List<_DirtySyncRow> currentRows = <_DirtySyncRow>[];
    int currentBytes = 0;

    for (final _DirtySyncRow row in rows) {
      final int rowBytes = row.encodedPayloadBytes;
      if (rowBytes > _dirtyRowSyncChunkByteLimit) {
        throw StateError(
          'Dirty row ${row.id} exceeds the safe sync payload limit of '
          '$_dirtyRowSyncChunkByteLimit bytes.',
        );
      }
      final bool hitsRowLimit =
          currentRows.length >= _dirtyRowSyncChunkRowLimit;
      final bool hitsByteLimit =
          currentRows.isNotEmpty &&
          currentBytes + rowBytes > _dirtyRowSyncChunkByteLimit;

      if (hitsRowLimit || hitsByteLimit) {
        chunks.add(
          _ProductionDirtyRowsChunk(rows: currentRows.toList(growable: false)),
        );
        currentRows.clear();
        currentBytes = 0;
      }

      currentRows.add(row);
      currentBytes += rowBytes;
    }

    if (currentRows.isNotEmpty) {
      chunks.add(
        _ProductionDirtyRowsChunk(rows: currentRows.toList(growable: false)),
      );
    }

    return chunks;
  }

  Future<void> _markRowsSyncedIfUnchanged({
    required String tableName,
    required List<_DirtySyncRow> rows,
    required DateTime syncedAt,
  }) async {
    if (rows.isEmpty) {
      return;
    }
    switch (tableName) {
      case 'production_orders':
        for (final _DirtySyncRow row in rows) {
          await (_database.update(_database.productionOrders)..where(
                (db.$ProductionOrdersTable table) =>
                    table.id.equals(row.id) &
                    table.localUpdatedAt.equals(row.localUpdatedAt),
              ))
              .write(_syncedOrderCompanion(syncedAt));
        }
        break;
      case 'production_order_details':
        for (final _DirtySyncRow row in rows) {
          await (_database.update(_database.productionOrderDetails)..where(
                (db.$ProductionOrderDetailsTable table) =>
                    table.id.equals(row.id) &
                    table.localUpdatedAt.equals(row.localUpdatedAt),
              ))
              .write(_syncedDetailCompanion(syncedAt));
        }
        break;
      case 'production_items':
        for (final _DirtySyncRow row in rows) {
          final db.ProductionItem? currentRow =
              await (_database.select(_database.productionItems)..where(
                    (db.$ProductionItemsTable table) =>
                        table.id.equals(row.id) &
                        table.localUpdatedAt.equals(row.localUpdatedAt),
                  ))
                  .getSingleOrNull();
          if (currentRow == null) {
            continue;
          }
          if (currentRow.isDeleted) {
            await (_database.delete(_database.productionItems)..where(
                  (db.$ProductionItemsTable table) =>
                      table.id.equals(row.id) &
                      table.localUpdatedAt.equals(row.localUpdatedAt),
                ))
                .go();
            continue;
          }
          await (_database.update(_database.productionItems)..where(
                (db.$ProductionItemsTable table) =>
                    table.id.equals(row.id) &
                    table.localUpdatedAt.equals(row.localUpdatedAt),
              ))
              .write(_syncedItemCompanion(syncedAt));
        }
        break;
      case 'production_item_rejected_panels':
        for (final _DirtySyncRow row in rows) {
          final db.ProductionItemRejectedPanel? currentRow =
              await (_database.select(_database.productionItemRejectedPanels)
                    ..where(
                      (db.$ProductionItemRejectedPanelsTable table) =>
                          table.id.equals(row.id) &
                          table.localUpdatedAt.equals(row.localUpdatedAt),
                    ))
                  .getSingleOrNull();
          if (currentRow == null) {
            continue;
          }
          if (currentRow.isDeleted) {
            await (_database.delete(_database.productionItemRejectedPanels)
                  ..where(
                    (db.$ProductionItemRejectedPanelsTable table) =>
                        table.id.equals(row.id) &
                        table.localUpdatedAt.equals(row.localUpdatedAt),
                  ))
                .go();
            continue;
          }
          await (_database.update(_database.productionItemRejectedPanels)
                ..where(
                  (db.$ProductionItemRejectedPanelsTable table) =>
                      table.id.equals(row.id) &
                      table.localUpdatedAt.equals(row.localUpdatedAt),
                ))
              .write(_syncedRejectedPanelCompanion(syncedAt));
        }
        break;
      case 'production_item_panel_repairs':
        for (final _DirtySyncRow row in rows) {
          final db.ProductionItemPanelRepair? currentRow =
              await (_database.select(_database.productionItemPanelRepairs)
                    ..where(
                      (db.$ProductionItemPanelRepairsTable table) =>
                          table.id.equals(row.id) &
                          table.localUpdatedAt.equals(row.localUpdatedAt),
                    ))
                  .getSingleOrNull();
          if (currentRow == null) {
            continue;
          }
          if (currentRow.isDeleted) {
            await (_database.delete(_database.productionItemPanelRepairs)
                  ..where(
                    (db.$ProductionItemPanelRepairsTable table) =>
                        table.id.equals(row.id) &
                        table.localUpdatedAt.equals(row.localUpdatedAt),
                  ))
                .go();
            continue;
          }
          await (_database.update(_database.productionItemPanelRepairs)
                ..where(
                  (db.$ProductionItemPanelRepairsTable table) =>
                      table.id.equals(row.id) &
                      table.localUpdatedAt.equals(row.localUpdatedAt),
                ))
              .write(_syncedPanelRepairCompanion(syncedAt));
        }
        break;
      case 'production_packing_temp_bins':
        for (final _DirtySyncRow row in rows) {
          final db.ProductionPackingTempBin? currentRow =
              await (_database.select(_database.productionPackingTempBins)
                    ..where(
                      (db.$ProductionPackingTempBinsTable table) =>
                          table.id.equals(row.id) &
                          table.localUpdatedAt.equals(row.localUpdatedAt),
                    ))
                  .getSingleOrNull();
          if (currentRow == null) {
            continue;
          }
          if (currentRow.isDeleted) {
            await (_database.delete(_database.productionPackingTempBins)..where(
                  (db.$ProductionPackingTempBinsTable table) =>
                      table.id.equals(row.id) &
                      table.localUpdatedAt.equals(row.localUpdatedAt),
                ))
                .go();
            continue;
          }
          await (_database.update(_database.productionPackingTempBins)..where(
                (db.$ProductionPackingTempBinsTable table) =>
                    table.id.equals(row.id) &
                    table.localUpdatedAt.equals(row.localUpdatedAt),
              ))
              .write(_syncedPackingTempBinCompanion(syncedAt));
        }
        break;
      case 'warehouse_lines':
        for (final _DirtySyncRow row in rows) {
          await (_database.update(_database.warehouseLines)..where(
                (db.$WarehouseLinesTable table) =>
                    table.id.equals(row.id) &
                    table.localUpdatedAt.equals(row.localUpdatedAt),
              ))
              .write(_syncedWarehouseLineCompanion(syncedAt));
        }
        break;
      case 'warehouse_open_bin_groups':
        for (final _DirtySyncRow row in rows) {
          await (_database.update(_database.warehouseStorageZoneGroups)..where(
                (db.$WarehouseStorageZoneGroupsTable table) =>
                    table.id.equals(row.id) &
                    table.localUpdatedAt.equals(row.localUpdatedAt),
              ))
              .write(_syncedWarehouseStorageZoneGroupCompanion(syncedAt));
        }
        break;
      case 'warehouse_open_bins':
        for (final _DirtySyncRow row in rows) {
          final db.WarehouseStorageBin? currentRow =
              await (_database.select(_database.warehouseStorageBins)..where(
                    (db.$WarehouseStorageBinsTable table) =>
                        table.id.equals(row.id) &
                        table.localUpdatedAt.equals(row.localUpdatedAt),
                  ))
                  .getSingleOrNull();
          if (currentRow == null) {
            continue;
          }
          if (currentRow.isDeleted) {
            await (_database.delete(_database.warehouseStorageBins)..where(
                  (db.$WarehouseStorageBinsTable table) =>
                      table.id.equals(row.id) &
                      table.localUpdatedAt.equals(row.localUpdatedAt),
                ))
                .go();
            continue;
          }
          await (_database.update(_database.warehouseStorageBins)..where(
                (db.$WarehouseStorageBinsTable table) =>
                    table.id.equals(row.id) &
                    table.localUpdatedAt.equals(row.localUpdatedAt),
              ))
              .write(_syncedWarehouseStorageBinCompanion(syncedAt));
        }
        break;
      case 'warehouse_bulk_entries':
        for (final _DirtySyncRow row in rows) {
          final db.WarehouseBulkEntry? currentRow =
              await (_database.select(_database.warehouseBulkEntries)..where(
                    (db.$WarehouseBulkEntriesTable table) =>
                        table.id.equals(row.id) &
                        table.localUpdatedAt.equals(row.localUpdatedAt),
                  ))
                  .getSingleOrNull();
          if (currentRow == null) {
            continue;
          }
          if (currentRow.isDeleted) {
            await (_database.delete(_database.warehouseBulkEntries)..where(
                  (db.$WarehouseBulkEntriesTable table) =>
                      table.id.equals(row.id) &
                      table.localUpdatedAt.equals(row.localUpdatedAt),
                ))
                .go();
            continue;
          }
          await (_database.update(_database.warehouseBulkEntries)..where(
                (db.$WarehouseBulkEntriesTable table) =>
                    table.id.equals(row.id) &
                    table.localUpdatedAt.equals(row.localUpdatedAt),
              ))
              .write(_syncedWarehouseBulkEntryCompanion(syncedAt));
        }
        break;
      case 'warehouse_line_jobs':
        for (final _DirtySyncRow row in rows) {
          await (_database.update(_database.warehouseLineJobs)..where(
                (db.$WarehouseLineJobsTable table) =>
                    table.id.equals(row.id) &
                    table.localUpdatedAt.equals(row.localUpdatedAt),
              ))
              .write(_syncedWarehouseLineJobCompanion(syncedAt));
        }
        break;
      case 'production_item_stage_events':
        for (final _DirtySyncRow row in rows) {
          final db.ProductionItemStageEvent? currentRow =
              await (_database.select(_database.productionItemStageEvents)
                    ..where(
                      (db.$ProductionItemStageEventsTable table) =>
                          table.id.equals(row.id) &
                          table.localUpdatedAt.equals(row.localUpdatedAt),
                    ))
                  .getSingleOrNull();
          if (currentRow == null) {
            continue;
          }
          if (currentRow.isDeleted) {
            await (_database.delete(_database.productionItemStageEvents)..where(
                  (db.$ProductionItemStageEventsTable table) =>
                      table.id.equals(row.id) &
                      table.localUpdatedAt.equals(row.localUpdatedAt),
                ))
                .go();
            continue;
          }
          await (_database.update(_database.productionItemStageEvents)..where(
                (db.$ProductionItemStageEventsTable table) =>
                    table.id.equals(row.id) &
                    table.localUpdatedAt.equals(row.localUpdatedAt),
              ))
              .write(_syncedStageEventCompanion(syncedAt));
        }
        break;
      case 'warehouse_inventory_events':
        for (final _DirtySyncRow row in rows) {
          await (_database.update(_database.warehouseInventoryEvents)..where(
                (db.$WarehouseInventoryEventsTable table) =>
                    table.id.equals(row.id) &
                    table.localUpdatedAt.equals(row.localUpdatedAt),
              ))
              .write(_syncedWarehouseInventoryEventCompanion(syncedAt));
        }
        break;
    }
  }

  db.ProductionOrdersCompanion _syncedOrderCompanion(DateTime syncedAt) {
    return db.ProductionOrdersCompanion(
      isSynced: const Value(true),
      syncAction: const Value(null),
      lastSyncedAt: Value(syncedAt),
    );
  }

  db.ProductionOrderDetailsCompanion _syncedDetailCompanion(DateTime syncedAt) {
    return db.ProductionOrderDetailsCompanion(
      isSynced: const Value(true),
      syncAction: const Value(null),
      lastSyncedAt: Value(syncedAt),
    );
  }

  db.ProductionItemsCompanion _syncedItemCompanion(DateTime syncedAt) {
    return db.ProductionItemsCompanion(
      isSynced: const Value(true),
      syncAction: const Value(null),
      lastSyncedAt: Value(syncedAt),
    );
  }

  db.ProductionItemRejectedPanelsCompanion _syncedRejectedPanelCompanion(
    DateTime syncedAt,
  ) {
    return db.ProductionItemRejectedPanelsCompanion(
      isSynced: const Value(true),
      syncAction: const Value(null),
      lastSyncedAt: Value(syncedAt),
    );
  }

  db.ProductionItemPanelRepairsCompanion _syncedPanelRepairCompanion(
    DateTime syncedAt,
  ) {
    return db.ProductionItemPanelRepairsCompanion(
      isSynced: const Value(true),
      syncAction: const Value(null),
      lastSyncedAt: Value(syncedAt),
    );
  }

  db.ProductionPackingTempBinsCompanion _syncedPackingTempBinCompanion(
    DateTime syncedAt,
  ) {
    return db.ProductionPackingTempBinsCompanion(
      isSynced: const Value(true),
      syncAction: const Value(null),
      lastSyncedAt: Value(syncedAt),
    );
  }

  db.WarehouseLinesCompanion _syncedWarehouseLineCompanion(DateTime syncedAt) {
    return db.WarehouseLinesCompanion(
      isSynced: const Value(true),
      syncAction: const Value(null),
      lastSyncedAt: Value(syncedAt),
    );
  }

  db.WarehouseStorageZoneGroupsCompanion
  _syncedWarehouseStorageZoneGroupCompanion(DateTime syncedAt) {
    return db.WarehouseStorageZoneGroupsCompanion(
      isSynced: const Value(true),
      syncAction: const Value(null),
      lastSyncedAt: Value(syncedAt),
    );
  }

  db.WarehouseLineJobsCompanion _syncedWarehouseLineJobCompanion(
    DateTime syncedAt,
  ) {
    return db.WarehouseLineJobsCompanion(
      isSynced: const Value(true),
      syncAction: const Value(null),
      lastSyncedAt: Value(syncedAt),
    );
  }

  db.WarehouseStorageBinsCompanion _syncedWarehouseStorageBinCompanion(
    DateTime syncedAt,
  ) {
    return db.WarehouseStorageBinsCompanion(
      isSynced: const Value(true),
      syncAction: const Value(null),
      lastSyncedAt: Value(syncedAt),
    );
  }

  db.WarehouseBulkEntriesCompanion _syncedWarehouseBulkEntryCompanion(
    DateTime syncedAt,
  ) {
    return db.WarehouseBulkEntriesCompanion(
      isSynced: const Value(true),
      syncAction: const Value(null),
      lastSyncedAt: Value(syncedAt),
    );
  }

  db.ProductionItemStageEventsCompanion _syncedStageEventCompanion(
    DateTime syncedAt,
  ) {
    return db.ProductionItemStageEventsCompanion(
      isSynced: const Value(true),
      syncAction: const Value(null),
      lastSyncedAt: Value(syncedAt),
    );
  }

  db.WarehouseInventoryEventsCompanion _syncedWarehouseInventoryEventCompanion(
    DateTime syncedAt,
  ) {
    return db.WarehouseInventoryEventsCompanion(
      isSynced: const Value(true),
      syncAction: const Value(null),
      lastSyncedAt: Value(syncedAt),
    );
  }

  Future<void> _markLocalFirstQueueItemsSynced({
    required String warehouseId,
    required DateTime syncedAt,
  }) async {
    await (_database.update(_database.productionSyncQueue)..where(
          (db.$ProductionSyncQueueTable table) =>
              table.warehouseId.equals(warehouseId) &
              table.actionType.isIn(_localFirstProductionActions) &
              (table.status.equals('pending') |
                  table.status.equals('failed') |
                  table.status.equals('syncing')),
        ))
        .write(
          db.ProductionSyncQueueCompanion(
            status: const Value('synced'),
            errorMessage: const Value(null),
            syncedAt: Value(syncedAt),
            updatedAt: Value(syncedAt),
          ),
        );
  }

  String? _toIso(DateTime? value) {
    return value?.toUtc().toIso8601String();
  }

  bool _isUuidLike(String value) {
    return RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(value);
  }

  ProductionUnitItem _mapProductionUnitItem(db.ProductionItem row) {
    return ProductionUnitItem(
      id: row.id,
      productionOrderDetailId: row.productionOrderDetailId,
      unitNumber: row.unitNumber,
      serialCode: row.serialCode,
      status: row.status,
      isHold: row.isHold,
      holdReason: row.holdReason,
      currentStageId: row.currentStageId,
      currentStageCode: row.currentStageCode,
      currentStageName: row.currentStageName,
      warehouseLineId: row.warehouseLineId,
      isStain: row.isStain,
      isRedo: row.isRedo,
    );
  }

  Future<List<WarehouseLineRecord>> _loadWarehouseLineRecordsForStage({
    required String warehouseId,
    required String stage,
  }) async {
    final List<WarehouseLineRecord> records = await getWarehouseLines(
      warehouseIds: <String>[warehouseId],
    );
    return records
        .where((WarehouseLineRecord record) {
          final String recordStage = _normalizeStageValue(
            record.stageCode ?? record.stageName ?? '',
          );
          return recordStage == stage || recordStage.isEmpty;
        })
        .toList(growable: false);
  }

  String _normalizeStageValue(String value) {
    final String normalized = value.trim().toLowerCase();
    switch (normalized) {
      case 'quality_check':
      case 'quality check':
      case 'qc':
        return 'qc';
      case 'embro':
      case 'embroidering':
      case 'embroidery':
        return 'embroidery';
      case 'print':
      case 'printed':
      case 'printing':
        return 'printing';
      default:
        return normalized;
    }
  }

  Set<String> _resolveActiveWarehouseLineIdsFromJobs({
    required List<db.WarehouseLine> lineRows,
    required Map<String, String> lineStageById,
    required List<db.WarehouseLineJob> lineJobRows,
  }) {
    final Set<String> availableLineIds = lineRows
        .map((db.WarehouseLine line) => line.id)
        .toSet();
    final Map<String, db.WarehouseLineJob> latestJobByLineId =
        <String, db.WarehouseLineJob>{};

    for (final db.WarehouseLineJob row in lineJobRows) {
      if (!availableLineIds.contains(row.warehouseLineId)) {
        continue;
      }
      final db.WarehouseLineJob? current =
          latestJobByLineId[row.warehouseLineId];
      final DateTime currentTimestamp = _warehouseLineJobTimestamp(current);
      final DateTime nextTimestamp = _warehouseLineJobTimestamp(row);
      if (current == null || nextTimestamp.isAfter(currentTimestamp)) {
        latestJobByLineId[row.warehouseLineId] = row;
      }
    }

    final Set<String> activeLineIds = <String>{};
    latestJobByLineId.forEach((String lineId, db.WarehouseLineJob row) {
      final String lineStage = lineStageById[lineId] ?? '';
      final String jobStage = _normalizeStageValue(
        row.stageCode ?? row.stageName ?? row.stageStatus ?? '',
      );
      final bool matchesStage =
          lineStage.isNotEmpty && jobStage.isNotEmpty && lineStage == jobStage;
      final String jobStatus = row.status.trim().toLowerCase();
      final bool isActive = jobStatus == 'active' || row.completedAt == null;
      if (matchesStage && isActive) {
        activeLineIds.add(lineId);
      }
    });
    return activeLineIds;
  }

  Future<void> _syncLocalWarehouseLineJobForDetail({
    required String detailId,
    required String warehouseId,
    String? actorUserId,
    required DateTime now,
  }) async {
    final db.ProductionOrderDetail? detail =
        await (_database.select(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.id.equals(detailId),
            ))
            .getSingleOrNull();
    if (detail == null) {
      return;
    }

    final String lineId = detail.warehouseLineId?.trim() ?? '';
    final String stageCode = _normalizeStageValue(
      detail.currentStageCode ??
          detail.currentStageStatus ??
          detail.stageStatus ??
          '',
    );
    final List<db.ProductionItem> detailItems =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.productionOrderDetailId.equals(detailId),
            ))
            .get();
    final int activeQuantity = _activeLineJobQuantityForDetail(
      detail: detail,
      stageCode: stageCode,
      items: detailItems,
    );
    final bool shouldHaveActiveJob =
        lineId.isNotEmpty && stageCode.isNotEmpty && activeQuantity > 0;
    final _StageSnapshot? stage = shouldHaveActiveJob
        ? await _resolveStageByCode(stageCode)
        : null;
    final List<db.WarehouseLineJob> existingJobs =
        await (_database.select(_database.warehouseLineJobs)..where(
              (db.$WarehouseLineJobsTable table) =>
                  table.productionOrderDetailId.equals(detailId),
            ))
            .get();

    db.WarehouseLineJob? activeTargetJob;
    for (final db.WarehouseLineJob job in existingJobs) {
      final bool isActive =
          job.status.trim().toLowerCase() == 'active' ||
          job.completedAt == null;
      final bool isTarget =
          shouldHaveActiveJob &&
          job.warehouseLineId == lineId &&
          _normalizeStageValue(job.stageCode ?? job.stageName ?? '') ==
              stageCode;
      if (isTarget && isActive) {
        activeTargetJob = job;
        continue;
      }
      if (isActive) {
        await (_database.update(_database.warehouseLineJobs)..where(
              (db.$WarehouseLineJobsTable table) => table.id.equals(job.id),
            ))
            .write(
              db.WarehouseLineJobsCompanion(
                status: const Value('completed'),
                completedAt: Value(now),
                updatedAt: Value(now),
                localUpdatedAt: Value(now),
                isSynced: const Value(false),
              ),
            );
      }
    }

    if (!shouldHaveActiveJob) {
      return;
    }

    if (activeTargetJob != null) {
      await (_database.update(_database.warehouseLineJobs)..where(
            (db.$WarehouseLineJobsTable table) =>
                table.id.equals(activeTargetJob!.id),
          ))
          .write(
            db.WarehouseLineJobsCompanion(
              quantity: Value(activeQuantity),
              stageCode: Value(stage?.code ?? stageCode),
              stageName: Value(stage?.name ?? _stageDisplayName(stageCode)),
              stageStatus: Value(stageCode),
              completedAt: const Value(null),
              status: const Value('active'),
              updatedAt: Value(now),
              localUpdatedAt: Value(now),
              isSynced: const Value(false),
            ),
          );
      return;
    }

    await _database
        .into(_database.warehouseLineJobs)
        .insert(
          db.WarehouseLineJobsCompanion.insert(
            id: _localUuid(),
            warehouseId: warehouseId,
            warehouseLineId: lineId,
            productionOrderId: detail.productionOrderId,
            productionOrderDetailId: detail.id,
            stageCode: Value(stage?.code ?? stageCode),
            stageName: Value(stage?.name ?? _stageDisplayName(stageCode)),
            stageStatus: Value(stageCode),
            quantity: Value(activeQuantity),
            startedAt: Value(now),
            completedAt: const Value(null),
            status: const Value('active'),
            createdAt: Value(now),
            updatedAt: Value(now),
            createdBy: Value(
              actorUserId?.trim().isNotEmpty == true
                  ? actorUserId!.trim()
                  : detail.createdBy,
            ),
            isSynced: const Value(false),
            localUpdatedAt: Value(now),
          ),
        );
  }

  int _activeLineJobQuantityForDetail({
    required db.ProductionOrderDetail detail,
    required String stageCode,
    required List<db.ProductionItem> items,
  }) {
    if (stageCode.isEmpty ||
        stageCode == 'completed' ||
        stageCode == 'closed_short') {
      return 0;
    }
    if (stageCode == 'cutting') {
      final int generatedCount = items
          .where(
            (db.ProductionItem item) =>
                item.productionOrderDetailId == detail.id,
          )
          .length;
      final int remaining = detail.requestedQuantity - generatedCount;
      return remaining > 0 ? remaining : 0;
    }

    return items.where((db.ProductionItem item) {
      final String itemStage = _normalizeStageValue(
        item.currentStageCode ?? '',
      );
      final String status = item.status.trim().toLowerCase();
      return itemStage == stageCode &&
          status != 'completed' &&
          status != 'rejected' &&
          status != 'stain';
    }).length;
  }

  Future<void> _insertStageEvent({
    required String id,
    required String productionItemId,
    required String productionOrderId,
    required String productionOrderDetailId,
    required String? warehouseId,
    required String? warehouseLineId,
    required String? fromStageId,
    required String? fromStageCode,
    required String? fromStageName,
    required String? toStageId,
    required String? toStageCode,
    required String? toStageName,
    required String eventType,
    required String eventResult,
    String? reason,
    Map<String, dynamic>? metadata,
    required String? actorUserId,
    required DateTime now,
  }) {
    final String normalizedEventType = _normalizeStageEventType(eventType);
    return _database
        .into(_database.productionItemStageEvents)
        .insert(
          db.ProductionItemStageEventsCompanion.insert(
            id: id,
            productionItemId: productionItemId,
            productionOrderId: productionOrderId,
            productionOrderDetailId: productionOrderDetailId,
            warehouseId: Value(warehouseId),
            warehouseLineId: Value(warehouseLineId),
            fromStageId: Value(fromStageId),
            fromStageCode: Value(fromStageCode),
            fromStageName: Value(fromStageName),
            toStageId: Value(toStageId),
            toStageCode: Value(toStageCode),
            toStageName: Value(toStageName),
            eventType: normalizedEventType,
            eventResult: Value(eventResult),
            reason: Value(
              reason?.trim().isEmpty ?? true ? null : reason!.trim(),
            ),
            metadata: Value(_stringifiedMetadata(metadata)),
            actorUserId: Value(actorUserId),
            createdAt: Value(now),
            isSynced: const Value(false),
            syncAction: Value(normalizedEventType),
            localUpdatedAt: Value(now),
          ),
        );
  }

  Future<void> _insertWarehouseInventoryEvent({
    required String id,
    required String warehouseId,
    required String eventType,
    required int quantity,
    required String? productionOrderId,
    required String? fromZoneType,
    required String? fromTempBinId,
    required String? fromBinId,
    required String? fromLabel,
    required String? toZoneType,
    required String? toBinId,
    required String? toBulkEntryId,
    required String? toLabel,
    required String? productVariantId,
    required String? productionOrderDetailId,
    required List<String> productionItemIds,
    Map<String, dynamic>? metadata,
    required String? createdBy,
    required String? note,
    required DateTime now,
  }) {
    return _database
        .into(_database.warehouseInventoryEvents)
        .insert(
          db.WarehouseInventoryEventsCompanion.insert(
            id: id,
            warehouseId: warehouseId,
            eventType: eventType,
            quantity: Value(quantity),
            productionOrderId: Value(productionOrderId),
            fromZoneType: Value(fromZoneType),
            fromTempBinId: Value(fromTempBinId),
            fromBinId: Value(fromBinId),
            fromLabel: Value(fromLabel),
            toZoneType: Value(toZoneType),
            toBinId: Value(toBinId),
            toBulkEntryId: Value(toBulkEntryId),
            toLabel: Value(toLabel),
            productVariantId: Value(productVariantId),
            productionOrderDetailId: Value(productionOrderDetailId),
            productionItemIdsJson: Value(jsonEncode(productionItemIds)),
            metadataJson: Value(
              _stringifiedMetadata(metadata ?? const <String, dynamic>{}),
            ),
            note: Value(note),
            createdAt: Value(now),
            createdBy: Value(createdBy),
            isSynced: const Value(false),
            syncAction: Value(eventType),
            localUpdatedAt: Value(now),
          ),
        );
  }

  String _normalizeStageEventType(String value) {
    switch (value.trim().toLowerCase()) {
      case actionCompleteOrderLinesStage:
        return 'stage_completed';
      case actionCompleteCuttingItem:
        return 'created';
      case actionHoldProductionItem:
        return 'hold_applied';
      case actionResolveHeldItem:
        return 'hold_released';
      case actionResizeRejectedItem:
        return 'rejected';
      case actionRecutRejectedItem:
        return 'sent_back';
      case actionCombineRejectedItems:
        return 'sent_back';
      case actionScrapRejectedItem:
        return 'rejected';
      case 'returned_from_stain':
        return 'sent_back';
      case 'rejected_from_stain':
        return 'rejected';
      default:
        return value.trim().isEmpty ? 'stage_completed' : value.trim();
    }
  }

  DateTime _warehouseLineJobTimestamp(db.WarehouseLineJob? row) {
    if (row == null) {
      return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }
    return row.startedAt ??
        row.updatedAt ??
        row.createdAt ??
        row.localUpdatedAt;
  }

  String _nextStageCode(String stage) {
    switch (_normalizeStageValue(stage)) {
      case 'cutting':
        return 'embroidery';
      case 'embroidery':
        return 'sewing';
      case 'sewing':
        return 'qc';
      case 'qc':
        return 'packing';
      case 'packing':
        return 'completed';
      default:
        return 'completed';
    }
  }

  String _previousStageCode(String stage) {
    switch (_normalizeStageValue(stage)) {
      case 'embroidery':
        return 'cutting';
      case 'sewing':
        return 'embroidery';
      case 'qc':
        return 'sewing';
      case 'packing':
        return 'qc';
      default:
        return _normalizeStageValue(stage);
    }
  }

  String? _stageDisplayName(String stageCode) {
    switch (stageCode) {
      case 'embroidery':
        return 'Embroidery';
      case 'sewing':
        return 'Sewing';
      case 'qc':
        return 'Quality Check';
      case 'packing':
        return 'Packing';
      case 'printing':
        return 'Printing';
      case 'completed':
        return 'Completed';
      default:
        return stageCode.isEmpty ? null : stageCode;
    }
  }

  Future<Set<String>> _stageIdsForCode(String stageCode) async {
    if (stageCode.isEmpty) {
      return const <String>{};
    }
    final List<db.ProductionStage> rows =
        await (_database.select(_database.productionStages)..where(
              (db.$ProductionStagesTable table) =>
                  table.code.equals(stageCode) |
                  table.name.equals(_stageDisplayName(stageCode) ?? stageCode),
            ))
            .get();
    return rows.map((db.ProductionStage row) => row.id).toSet();
  }

  bool _detailBelongsToLocalStage({
    required ProductionOrderLineDetail line,
    required List<ProductionUnitItem> detailItems,
    required String normalizedStage,
    required Set<String> stageIds,
  }) {
    if (normalizedStage == 'cutting') {
      if (detailItems.isNotEmpty) {
        return detailItems.any(
          (ProductionUnitItem item) =>
              _normalizeStageValue(item.currentStageCode ?? '') ==
                  normalizedStage &&
              !_isRejectedQueueItemStatus(item.status),
        );
      }

      final String normalizedStageStatus = _normalizeStageValue(
        line.stageStatus ?? '',
      );
      final bool matchesKnownStageId =
          line.productionStageId != null &&
          stageIds.contains(line.productionStageId);
      return matchesKnownStageId ||
          normalizedStageStatus == 'cutting' ||
          normalizedStageStatus.isEmpty;
    }

    if (detailItems.isNotEmpty) {
      return detailItems.any(
        (ProductionUnitItem item) =>
            _normalizeStageValue(item.currentStageCode ?? '') ==
                normalizedStage &&
            !_isRejectedQueueItemStatus(item.status),
      );
    }

    final String normalizedAssignedStage = _normalizeStageValue(
      line.assignedStage ?? '',
    );
    final String normalizedStageStatus = _normalizeStageValue(
      line.stageStatus ?? '',
    );
    final bool matchesKnownStageId =
        line.productionStageId != null &&
        stageIds.contains(line.productionStageId);
    final bool hasStageSummaryItems =
        line.generatedItemCount > 0 || line.heldQuantity > 0;
    final bool hasPendingPackingQuantity =
        normalizedStage == 'packing' &&
        line.requestedQuantity > line.packedQuantity;

    if (hasStageSummaryItems) {
      return true;
    }

    final String activeStageStatus = switch (normalizedStage) {
      'embroidery' => 'embroidering',
      'sewing' => 'sewing',
      'qc' => 'qc',
      'packing' => 'packing',
      'printing' => 'printing',
      _ => normalizedStage,
    };

    return hasPendingPackingQuantity &&
        (matchesKnownStageId ||
            normalizedAssignedStage == normalizedStage ||
            normalizedStageStatus == normalizedStage ||
            normalizedStageStatus == activeStageStatus);
  }

  Future<Map<String, ProductionItemStageSummary>>
  _loadLocalProductionItemStageSummaries({required String warehouseId}) async {
    final List<QueryRow> rows = await _database
        .customSelect(
          '''
      select
        production_order_detail_id,
        production_order_id,
        warehouse_id,
        count(*) as total_items,
        sum(case when is_hold = 1 then 1 else 0 end) as hold_count,
        sum(case when is_redo = 1 then 1 else 0 end) as redo_count,
        sum(case when is_stain = 1 then 1 else 0 end) as stain_count,
        sum(case when lower(trim(coalesce(status, ''))) = 'completed' then 1 else 0 end) as completed_count,
        sum(case when replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') = 'cutting'
                   or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') = 'cutting'
            then 1 else 0 end) as in_cutting,
        sum(case when replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') in ('embroidery', 'embroidering', 'embroidered', 'embro')
                   or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') in ('embroidery', 'embroidering', 'embroidered', 'embro')
            then 1 else 0 end) as in_embroidery,
        sum(case when replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') = 'sewing'
                   or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') = 'sewing'
            then 1 else 0 end) as in_sewing,
        sum(case when replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') in ('qc', 'quality_check', 'quality_control', 'quality')
                   or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') in ('qc', 'quality_check', 'quality_control', 'quality')
            then 1 else 0 end) as in_qc,
        sum(case when replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') = 'packing'
                   or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') = 'packing'
            then 1 else 0 end) as in_packing,
        sum(case when replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') in ('printing', 'print', 'printed')
                   or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') in ('printing', 'print', 'printed')
            then 1 else 0 end) as in_printing,
        sum(case when is_hold = 1 and (
                     replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') = 'cutting'
                     or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') = 'cutting'
                   )
            then 1 else 0 end) as held_in_cutting,
        sum(case when is_hold = 1 and (
                     replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') in ('embroidery', 'embroidering', 'embroidered', 'embro')
                     or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') in ('embroidery', 'embroidering', 'embroidered', 'embro')
                   )
            then 1 else 0 end) as held_in_embroidery,
        sum(case when is_hold = 1 and (
                     replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') = 'sewing'
                     or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') = 'sewing'
                   )
            then 1 else 0 end) as held_in_sewing,
        sum(case when is_hold = 1 and (
                     replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') in ('qc', 'quality_check', 'quality_control', 'quality')
                     or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') in ('qc', 'quality_check', 'quality_control', 'quality')
                   )
            then 1 else 0 end) as held_in_qc,
        sum(case when is_hold = 1 and (
                     replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') = 'packing'
                     or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') = 'packing'
                   )
            then 1 else 0 end) as held_in_packing,
        sum(case when is_hold = 1 and (
                     replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') in ('printing', 'print', 'printed')
                     or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') in ('printing', 'print', 'printed')
                   )
            then 1 else 0 end) as held_in_printing,
        sum(case when is_hold = 0 and is_stain = 0 and lower(trim(coalesce(status, ''))) not in ('completed', 'rejected') and (
                     replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') = 'cutting'
                     or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') = 'cutting'
                   )
            then 1 else 0 end) as active_in_cutting,
        sum(case when is_hold = 0 and is_stain = 0 and lower(trim(coalesce(status, ''))) not in ('completed', 'rejected') and (
                     replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') in ('embroidery', 'embroidering', 'embroidered', 'embro')
                     or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') in ('embroidery', 'embroidering', 'embroidered', 'embro')
                   )
            then 1 else 0 end) as active_in_embroidery,
        sum(case when is_hold = 0 and is_stain = 0 and lower(trim(coalesce(status, ''))) not in ('completed', 'rejected') and (
                     replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') = 'sewing'
                     or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') = 'sewing'
                   )
            then 1 else 0 end) as active_in_sewing,
        sum(case when is_hold = 0 and is_stain = 0 and lower(trim(coalesce(status, ''))) not in ('completed', 'rejected') and (
                     replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') in ('qc', 'quality_check', 'quality_control', 'quality')
                     or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') in ('qc', 'quality_check', 'quality_control', 'quality')
                   )
            then 1 else 0 end) as active_in_qc,
        sum(case when is_hold = 0 and is_stain = 0 and lower(trim(coalesce(status, ''))) not in ('completed', 'rejected') and (
                     replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') = 'packing'
                     or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') = 'packing'
                   )
            then 1 else 0 end) as active_in_packing,
        sum(case when is_hold = 0 and is_stain = 0 and lower(trim(coalesce(status, ''))) not in ('completed', 'rejected') and (
                     replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') in ('printing', 'print', 'printed')
                     or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') in ('printing', 'print', 'printed')
                   )
            then 1 else 0 end) as active_in_printing,
        max(case when is_hold = 0 and is_stain = 0 and lower(trim(coalesce(status, ''))) not in ('completed', 'rejected')
                    and warehouse_line_id is not null and trim(warehouse_line_id) != ''
                    and (
                      replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') = 'cutting'
                      or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') = 'cutting'
                    )
            then warehouse_line_id else null end) as active_cutting_warehouse_line_id,
        max(case when is_hold = 0 and is_stain = 0 and lower(trim(coalesce(status, ''))) not in ('completed', 'rejected')
                    and warehouse_line_id is not null and trim(warehouse_line_id) != ''
                    and (
                      replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') in ('embroidery', 'embroidering', 'embroidered', 'embro')
                      or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') in ('embroidery', 'embroidering', 'embroidered', 'embro')
                    )
            then warehouse_line_id else null end) as active_embroidery_warehouse_line_id,
        max(case when is_hold = 0 and is_stain = 0 and lower(trim(coalesce(status, ''))) not in ('completed', 'rejected')
                    and warehouse_line_id is not null and trim(warehouse_line_id) != ''
                    and (
                      replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') = 'sewing'
                      or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') = 'sewing'
                    )
            then warehouse_line_id else null end) as active_sewing_warehouse_line_id,
        max(case when is_hold = 0 and is_stain = 0 and lower(trim(coalesce(status, ''))) not in ('completed', 'rejected')
                    and warehouse_line_id is not null and trim(warehouse_line_id) != ''
                    and (
                      replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') in ('qc', 'quality_check', 'quality_control', 'quality')
                      or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') in ('qc', 'quality_check', 'quality_control', 'quality')
                    )
            then warehouse_line_id else null end) as active_qc_warehouse_line_id,
        max(case when is_hold = 0 and is_stain = 0 and lower(trim(coalesce(status, ''))) not in ('completed', 'rejected')
                    and warehouse_line_id is not null and trim(warehouse_line_id) != ''
                    and (
                      replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') = 'packing'
                      or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') = 'packing'
                    )
            then warehouse_line_id else null end) as active_packing_warehouse_line_id
        ,
        max(case when is_hold = 0 and is_stain = 0 and lower(trim(coalesce(status, ''))) not in ('completed', 'rejected')
                    and warehouse_line_id is not null and trim(warehouse_line_id) != ''
                    and (
                      replace(lower(trim(coalesce(current_stage_code, ''))), ' ', '_') in ('printing', 'print', 'printed')
                      or replace(lower(trim(coalesce(current_stage_name, ''))), ' ', '_') in ('printing', 'print', 'printed')
                    )
            then warehouse_line_id else null end) as active_printing_warehouse_line_id
      from production_items
      where warehouse_id = ?
        and is_deleted = 0
      group by production_order_detail_id, production_order_id, warehouse_id
      ''',
          variables: <Variable<Object>>[Variable<String>(warehouseId)],
        )
        .get();

    final Map<String, ProductionItemStageSummary> summariesByDetailId =
        <String, ProductionItemStageSummary>{
          for (final QueryRow row in rows)
            row.read<String>(
              'production_order_detail_id',
            ): ProductionItemStageSummary(
              productionOrderDetailId: row.read<String>(
                'production_order_detail_id',
              ),
              productionOrderId:
                  row.readNullable<String>('production_order_id') ?? '',
              warehouseId: row.readNullable<String>('warehouse_id') ?? '',
              totalItems: _queryIntValue(row, 'total_items'),
              holdCount: _queryIntValue(row, 'hold_count'),
              redoCount: _queryIntValue(row, 'redo_count'),
              stainCount: _queryIntValue(row, 'stain_count'),
              completedCount: _queryIntValue(row, 'completed_count'),
              inCutting: _queryIntValue(row, 'in_cutting'),
              inEmbroidery: _queryIntValue(row, 'in_embroidery'),
              inSewing: _queryIntValue(row, 'in_sewing'),
              inQc: _queryIntValue(row, 'in_qc'),
              inPacking: _queryIntValue(row, 'in_packing'),
              inPrinting: _queryIntValue(row, 'in_printing'),
              heldInCutting: _queryIntValue(row, 'held_in_cutting'),
              heldInEmbroidery: _queryIntValue(row, 'held_in_embroidery'),
              heldInSewing: _queryIntValue(row, 'held_in_sewing'),
              heldInQc: _queryIntValue(row, 'held_in_qc'),
              heldInPacking: _queryIntValue(row, 'held_in_packing'),
              heldInPrinting: _queryIntValue(row, 'held_in_printing'),
              activeInCutting: _queryIntValue(row, 'active_in_cutting'),
              activeInEmbroidery: _queryIntValue(row, 'active_in_embroidery'),
              activeInSewing: _queryIntValue(row, 'active_in_sewing'),
              activeInQc: _queryIntValue(row, 'active_in_qc'),
              activeInPacking: _queryIntValue(row, 'active_in_packing'),
              activeInPrinting: _queryIntValue(row, 'active_in_printing'),
              activeCuttingWarehouseLineId: row.readNullable<String>(
                'active_cutting_warehouse_line_id',
              ),
              activeEmbroideryWarehouseLineId: row.readNullable<String>(
                'active_embroidery_warehouse_line_id',
              ),
              activeSewingWarehouseLineId: row.readNullable<String>(
                'active_sewing_warehouse_line_id',
              ),
              activeQcWarehouseLineId: row.readNullable<String>(
                'active_qc_warehouse_line_id',
              ),
              activePackingWarehouseLineId: row.readNullable<String>(
                'active_packing_warehouse_line_id',
              ),
              activePrintingWarehouseLineId: row.readNullable<String>(
                'active_printing_warehouse_line_id',
              ),
            ),
        };

    final List<QueryRow> tempBinRows = await _database
        .customSelect(
          '''
      select
        production_order_detail_id,
        max(coalesce(production_order_id, '')) as production_order_id,
        warehouse_id,
        sum(quantity) as active_temp_bin_quantity
      from production_packing_temp_bins
      where warehouse_id = ?
        and is_deleted = 0
        and status = 'active'
        and quantity > 0
      group by production_order_detail_id, warehouse_id
      ''',
          variables: <Variable<Object>>[Variable<String>(warehouseId)],
        )
        .get();

    for (final QueryRow row in tempBinRows) {
      final String detailId =
          row.readNullable<String>('production_order_detail_id') ?? '';
      if (detailId.trim().isEmpty) {
        continue;
      }
      final int tempBinQuantity = _queryIntValue(
        row,
        'active_temp_bin_quantity',
      );
      if (tempBinQuantity <= 0) {
        continue;
      }

      final ProductionItemStageSummary? currentSummary =
          summariesByDetailId[detailId];
      if (currentSummary == null) {
        summariesByDetailId[detailId] = ProductionItemStageSummary(
          productionOrderDetailId: detailId,
          productionOrderId:
              row.readNullable<String>('production_order_id') ?? '',
          warehouseId: row.readNullable<String>('warehouse_id') ?? warehouseId,
          totalItems: tempBinQuantity,
          holdCount: 0,
          redoCount: 0,
          stainCount: 0,
          completedCount: 0,
          inCutting: 0,
          inEmbroidery: 0,
          inSewing: 0,
          inQc: 0,
          inPacking: tempBinQuantity,
          inPrinting: 0,
          heldInCutting: 0,
          heldInEmbroidery: 0,
          heldInSewing: 0,
          heldInQc: 0,
          heldInPacking: 0,
          heldInPrinting: 0,
          activeInCutting: 0,
          activeInEmbroidery: 0,
          activeInSewing: 0,
          activeInQc: 0,
          activeInPacking: tempBinQuantity,
          activeInPrinting: 0,
          activeCuttingWarehouseLineId: null,
          activeEmbroideryWarehouseLineId: null,
          activeSewingWarehouseLineId: null,
          activeQcWarehouseLineId: null,
          activePackingWarehouseLineId: null,
          activePrintingWarehouseLineId: null,
        );
        continue;
      }

      summariesByDetailId[detailId] = ProductionItemStageSummary(
        productionOrderDetailId: currentSummary.productionOrderDetailId,
        productionOrderId: currentSummary.productionOrderId,
        warehouseId: currentSummary.warehouseId,
        totalItems: currentSummary.totalItems + tempBinQuantity,
        holdCount: currentSummary.holdCount,
        redoCount: currentSummary.redoCount,
        stainCount: currentSummary.stainCount,
        completedCount: currentSummary.completedCount,
        inCutting: currentSummary.inCutting,
        inEmbroidery: currentSummary.inEmbroidery,
        inSewing: currentSummary.inSewing,
        inQc: currentSummary.inQc,
        inPacking: currentSummary.inPacking + tempBinQuantity,
        inPrinting: currentSummary.inPrinting,
        heldInCutting: currentSummary.heldInCutting,
        heldInEmbroidery: currentSummary.heldInEmbroidery,
        heldInSewing: currentSummary.heldInSewing,
        heldInQc: currentSummary.heldInQc,
        heldInPacking: currentSummary.heldInPacking,
        heldInPrinting: currentSummary.heldInPrinting,
        activeInCutting: currentSummary.activeInCutting,
        activeInEmbroidery: currentSummary.activeInEmbroidery,
        activeInSewing: currentSummary.activeInSewing,
        activeInQc: currentSummary.activeInQc,
        activeInPacking: currentSummary.activeInPacking + tempBinQuantity,
        activeInPrinting: currentSummary.activeInPrinting,
        activeCuttingWarehouseLineId:
            currentSummary.activeCuttingWarehouseLineId,
        activeEmbroideryWarehouseLineId:
            currentSummary.activeEmbroideryWarehouseLineId,
        activeSewingWarehouseLineId: currentSummary.activeSewingWarehouseLineId,
        activeQcWarehouseLineId: currentSummary.activeQcWarehouseLineId,
        activePackingWarehouseLineId:
            currentSummary.activePackingWarehouseLineId,
        activePrintingWarehouseLineId:
            currentSummary.activePrintingWarehouseLineId,
      );
    }

    return summariesByDetailId;
  }

  ProductionOrderLineDetail _applyStageSummaryToLine(
    ProductionOrderLineDetail line, {
    required ProductionItemStageSummary? summary,
    required String normalizedStage,
  }) {
    if (summary == null) {
      return line;
    }

    final int stageItemCount = _summaryStageItemCount(summary, normalizedStage);
    final int heldCount = _summaryHeldCount(summary, normalizedStage);
    final int activeCount = _summaryActiveCount(summary, normalizedStage);
    final String? activeWarehouseLineId = _summaryActiveWarehouseLineId(
      summary,
      normalizedStage,
    );
    final String? stageStatus = _summaryBackedStageStatus(
      line: line,
      summary: summary,
      normalizedStage: normalizedStage,
      stageItemCount: stageItemCount,
      heldCount: heldCount,
      activeCount: activeCount,
    );

    return ProductionOrderLineDetail(
      id: line.id,
      lineNumber: line.lineNumber,
      productVariantId: line.productVariantId,
      warehouseId: line.warehouseId,
      productionStageId: line.productionStageId,
      fabricId: line.fabricId,
      fabricName: line.fabricName,
      warehouseLineId: activeWarehouseLineId ?? line.warehouseLineId,
      assignedStage: line.assignedStage,
      stageStatus: stageStatus,
      nextStageAssignedLineId: line.nextStageAssignedLineId,
      nextStageAssignedLineName: line.nextStageAssignedLineName,
      nextStageAssignedQuantity: line.nextStageAssignedQuantity,
      nextStageName: line.nextStageName,
      requestedQuantity: line.requestedQuantity,
      actualQuantity: stageItemCount,
      packedQuantity: line.packedQuantity,
      generatedItemCount: stageItemCount,
      heldQuantity: heldCount,
      totalQuantity: line.totalQuantity,
      productName: line.productName,
      productCode: line.productCode,
      sku: line.sku,
      color: line.color,
      size: line.size,
      unit: line.unit,
      quantity: line.quantity,
      notes: line.notes,
    );
  }

  String? _summaryBackedStageStatus({
    required ProductionOrderLineDetail line,
    required ProductionItemStageSummary summary,
    required String normalizedStage,
    required int stageItemCount,
    required int heldCount,
    required int activeCount,
  }) {
    if (stageItemCount <= 0) {
      return line.stageStatus;
    }
    if (activeCount > 0) {
      return switch (normalizedStage) {
        'embroidery' => 'embroidering',
        'sewing' => 'sewing',
        'qc' => 'qc',
        'packing' => 'packing',
        'printing' => 'printing',
        _ => normalizedStage,
      };
    }
    if (heldCount > 0) {
      return 'hold';
    }
    if (summary.redoCount > 0) {
      return 'redo';
    }
    return normalizedStage;
  }

  int _summaryStageItemCount(
    ProductionItemStageSummary summary,
    String normalizedStage,
  ) {
    return switch (normalizedStage) {
      'cutting' => summary.inCutting,
      'embroidery' => summary.inEmbroidery,
      'sewing' => summary.inSewing,
      'qc' => summary.inQc,
      'packing' => summary.inPacking,
      'printing' => summary.inPrinting,
      _ => 0,
    };
  }

  int _summaryHeldCount(
    ProductionItemStageSummary summary,
    String normalizedStage,
  ) {
    return switch (normalizedStage) {
      'cutting' => summary.heldInCutting,
      'embroidery' => summary.heldInEmbroidery,
      'sewing' => summary.heldInSewing,
      'qc' => summary.heldInQc,
      'packing' => summary.heldInPacking,
      'printing' => summary.heldInPrinting,
      _ => 0,
    };
  }

  int _summaryActiveCount(
    ProductionItemStageSummary summary,
    String normalizedStage,
  ) {
    return switch (normalizedStage) {
      'cutting' => summary.activeInCutting,
      'embroidery' => summary.activeInEmbroidery,
      'sewing' => summary.activeInSewing,
      'qc' => summary.activeInQc,
      'packing' => summary.activeInPacking,
      'printing' => summary.activeInPrinting,
      _ => 0,
    };
  }

  String? _summaryActiveWarehouseLineId(
    ProductionItemStageSummary summary,
    String normalizedStage,
  ) {
    return switch (normalizedStage) {
      'cutting' => summary.activeCuttingWarehouseLineId,
      'embroidery' => summary.activeEmbroideryWarehouseLineId,
      'sewing' => summary.activeSewingWarehouseLineId,
      'qc' => summary.activeQcWarehouseLineId,
      'packing' => summary.activePackingWarehouseLineId,
      'printing' => summary.activePrintingWarehouseLineId,
      _ => null,
    };
  }

  int _queryIntValue(QueryRow row, String columnName) {
    final int? intValue = row.readNullable<int>(columnName);
    if (intValue != null) {
      return intValue;
    }
    final BigInt? bigIntValue = row.readNullable<BigInt>(columnName);
    if (bigIntValue != null) {
      return bigIntValue.toInt();
    }
    final String? stringValue = row.readNullable<String>(columnName);
    return int.tryParse(stringValue ?? '') ?? 0;
  }

  bool _isRejectedQueueItemStatus(String status) {
    return status.trim().toLowerCase() == 'rejected';
  }

  void _requireOpenRejectedItem(db.ProductionItem item) {
    if (_normalizeStageValue(item.status) != 'rejected') {
      throw StateError('This item is no longer in rejected review.');
    }
    final String rejectionStatus = item.rejectionStatus?.trim().toLowerCase() ?? '';
    if (rejectionStatus.isNotEmpty && rejectionStatus != 'pending_review') {
      throw StateError('This item has already been resolved from rejected review.');
    }
  }

  String _normalizePanelKey(String? productCategoryPanelId, String? panelCode) {
    final String panelId = productCategoryPanelId?.trim() ?? '';
    if (panelId.isNotEmpty) {
      return panelId.toLowerCase();
    }
    return panelCode?.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '_') ??
        '';
  }

  Future<List<db.ProductionItem>> _resolveItemsForCompletion({
    required List<String> lineIds,
    required String stage,
    int? completedQuantity,
    List<String>? productionItemIds,
  }) async {
    if (productionItemIds != null && productionItemIds.isNotEmpty) {
      final List<String> normalizedItemIds = productionItemIds
          .map((String value) => value.trim())
          .where((String value) => value.isNotEmpty)
          .toSet()
          .toList(growable: false);
      final List<db.ProductionItem> rows =
          await (_database.select(_database.productionItems)..where(
                (db.$ProductionItemsTable table) =>
                    table.id.isIn(normalizedItemIds),
              ))
              .get();
      rows.sort(
        (db.ProductionItem left, db.ProductionItem right) =>
            left.unitNumber.compareTo(right.unitNumber),
      );
      return rows;
    }

    final String normalizedStage = _normalizeStageValue(stage);
    final List<db.ProductionItem> rows =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.productionOrderDetailId.isIn(lineIds),
            ))
            .get();
    final List<db.ProductionItem> filtered =
        rows
            .where((db.ProductionItem item) {
              return _normalizeStageValue(item.currentStageCode ?? '') ==
                      normalizedStage &&
                  !item.isHold;
            })
            .toList(growable: false)
          ..sort(
            (db.ProductionItem left, db.ProductionItem right) =>
                left.unitNumber.compareTo(right.unitNumber),
          );
    if (completedQuantity == null || completedQuantity >= filtered.length) {
      return filtered;
    }
    return filtered.take(completedQuantity).toList(growable: false);
  }

  Future<void> _updateProductionItemById(
    String itemId,
    db.ProductionItemsCompanion companion,
  ) {
    return (_database.update(_database.productionItems)
          ..where((db.$ProductionItemsTable table) => table.id.equals(itemId)))
        .write(companion);
  }

  Future<db.ProductionItem?> _findItemForIdentifier({
    required String detailId,
    required String itemIdentifier,
  }) async {
    final String normalized = itemIdentifier.trim().toLowerCase();
    if (normalized.isEmpty) {
      return null;
    }
    final List<db.ProductionItem> items =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.productionOrderDetailId.equals(detailId) &
                  table.isDeleted.equals(false),
            ))
            .get();
    for (final db.ProductionItem item in items) {
      if (item.id.toLowerCase() == normalized ||
          item.unitNumber.toString() == normalized ||
          _shortId(item.id).toLowerCase() == normalized ||
          (item.serialCode?.trim().toLowerCase() ?? '') == normalized) {
        return item;
      }
    }
    return null;
  }

  Future<db.ProductionItem?> _findPackingEligibleItemForIdentifier({
    required String detailId,
    required String itemIdentifier,
  }) async {
    final db.ProductionItem? item = await _findItemForIdentifier(
      detailId: detailId,
      itemIdentifier: itemIdentifier,
    );
    if (item == null) {
      return null;
    }
    final String stageCode = _normalizeStageValue(item.currentStageCode ?? '');
    final String status = item.status.trim().toLowerCase();
    if (stageCode != 'packing' ||
        item.isHold ||
        item.isStain ||
        item.isRedo ||
        status == 'completed' ||
        status == 'rejected') {
      return null;
    }
    return item;
  }

  Future<_PackingTempBinSnapshot?> _findReusablePackingTempBin({
    required String productionOrderDetailId,
    required String? actorUserId,
  }) async {
    final query = _database.select(_database.productionPackingTempBins)
      ..where(
        (db.$ProductionPackingTempBinsTable table) =>
            table.productionOrderDetailId.equals(productionOrderDetailId) &
            table.isDeleted.equals(false) &
            table.status.equals('active') &
            table.quantity.isBiggerThanValue(0),
      )
      ..orderBy(<OrderingTerm Function(db.$ProductionPackingTempBinsTable)>[
        (db.$ProductionPackingTempBinsTable table) =>
            OrderingTerm.desc(table.lastScannedAt),
        (db.$ProductionPackingTempBinsTable table) =>
            OrderingTerm.desc(table.updatedAt),
      ]);
    final List<db.ProductionPackingTempBin> rows = await query.get();
    final db.ProductionPackingTempBin? row = rows.isEmpty ? null : rows.first;
    if (row == null) {
      return null;
    }
    return _PackingTempBinSnapshot(
      tempBinId: row.id,
      tempBinCode: row.tempBinCode,
      warehouseId: row.warehouseId,
      quantity: row.quantity,
    );
  }

  Future<void> _consumeProductionItemsAfterPackingTransfer({
    required List<db.ProductionItem> stagedItems,
    required DateTime now,
  }) async {
    if (stagedItems.isEmpty) {
      return;
    }

    final List<String> productionItemIds = stagedItems
        .map((db.ProductionItem row) => row.id)
        .toList(growable: false);
    final List<db.ProductionItemStageEvent> stageEvents =
        await (_database.select(_database.productionItemStageEvents)..where(
              (db.$ProductionItemStageEventsTable table) =>
                  table.productionItemId.isIn(productionItemIds),
            ))
            .get();

    for (final db.ProductionItemStageEvent event in stageEvents) {
      if (event.isSynced) {
        await (_database.update(_database.productionItemStageEvents)..where(
              (db.$ProductionItemStageEventsTable table) =>
                  table.id.equals(event.id),
            ))
            .write(
              db.ProductionItemStageEventsCompanion(
                isDeleted: const Value(true),
                isSynced: const Value(false),
                localUpdatedAt: Value(now),
              ),
            );
        continue;
      }
      await (_database.delete(_database.productionItemStageEvents)..where(
            (db.$ProductionItemStageEventsTable table) =>
                table.id.equals(event.id),
          ))
          .go();
    }

    for (final db.ProductionItem row in stagedItems) {
      if (row.isSynced) {
        await (_database.update(_database.productionItems)..where(
              (db.$ProductionItemsTable table) => table.id.equals(row.id),
            ))
            .write(
              db.ProductionItemsCompanion(
                isDeleted: const Value(true),
                isSynced: const Value(false),
                updatedAt: Value(now),
                localUpdatedAt: Value(now),
              ),
            );
        continue;
      }
      await (_database.delete(
            _database.productionItems,
          )..where((db.$ProductionItemsTable table) => table.id.equals(row.id)))
          .go();
    }
  }

  Future<ProductionPackingTempBinSummary> _buildActivePackingTempBinSummary({
    required String tempBinId,
    required String tempBinCode,
    required String? warehouseId,
  }) async {
    final db.ProductionPackingTempBin? tempBin =
        await (_database.select(_database.productionPackingTempBins)..where(
              (db.$ProductionPackingTempBinsTable table) =>
                  table.id.equals(tempBinId),
            ))
            .getSingleOrNull();
    return ProductionPackingTempBinSummary(
      warehouseId: warehouseId,
      tempBinId: tempBinId,
      tempBinCode: tempBinCode,
      quantity: tempBin?.quantity ?? 0,
    );
  }

  String _generateTempBinCode(String tempBinId, DateTime now) {
    final DateTime utcNow = now.toUtc();
    final String timestamp =
        '${utcNow.year.toString().padLeft(4, '0')}'
        '${utcNow.month.toString().padLeft(2, '0')}'
        '${utcNow.day.toString().padLeft(2, '0')}'
        '${utcNow.hour.toString().padLeft(2, '0')}'
        '${utcNow.minute.toString().padLeft(2, '0')}'
        '${utcNow.second.toString().padLeft(2, '0')}'
        '${utcNow.millisecond.toString().padLeft(3, '0')}';
    final String shortUuid = tempBinId.replaceAll('-', '').toUpperCase();
    return 'PTB-$timestamp-${shortUuid.substring(0, min(6, shortUuid.length))}';
  }

  String _variantLabel({
    required String color,
    required String size,
    required String unit,
  }) {
    return <String>[
      color,
      size,
      unit,
    ].where((String value) => value.trim().isNotEmpty).join(' / ');
  }

  Future<String> _ensureResizeTargetDetail({
    required String accountId,
    required db.ProductionItem item,
    required String targetProductVariantId,
    required _StageSnapshot returnStage,
    required DateTime now,
  }) async {
    final db.ProductionOrderDetail? existingDetail =
        await (_database.select(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.productionOrderId.equals(item.productionOrderId) &
                  table.productVariantId.equals(targetProductVariantId),
            ))
            .getSingleOrNull();
    if (existingDetail != null) {
      return existingDetail.id;
    }

    final List<db.ProductionOrderDetail> orderDetails =
        await (_database.select(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.productionOrderId.equals(item.productionOrderId),
            ))
            .get();
    final int nextLineNumber = orderDetails.isEmpty
        ? 1
        : orderDetails
                  .map((db.ProductionOrderDetail row) => row.lineNumber)
                  .reduce(max) +
              1;
    final String detailId = _localUuid();
    final String activeStageStatus = _activeDetailStageStatusForStageCode(
      returnStage.code,
    );

    await _database.into(_database.productionOrderDetails).insert(
          db.ProductionOrderDetailsCompanion.insert(
            id: detailId,
            productionOrderId: item.productionOrderId,
            lineNumber: nextLineNumber,
            productVariantId: targetProductVariantId,
            requestedQuantity: const Value(1),
            notes: Value(
              'Auto-created offline from resized rejected item ${item.unitNumber}.',
            ),
            createdAt: Value(now),
            updatedAt: Value(now),
            createdBy: Value(accountId),
            assignedStage: Value(returnStage.name),
            stageStatus: Value(activeStageStatus),
            currentStageId: Value(returnStage.id),
            currentStageCode: Value(returnStage.code),
            currentStageStatus: Value(activeStageStatus),
            isSynced: const Value(false),
            syncAction: const Value(actionResizeRejectedItem),
            localUpdatedAt: Value(now),
          ),
        );
    return detailId;
  }

  Future<void> _refreshDetailIssueCounters(
    String detailId, {
    required DateTime now,
  }) async {
    await (_database.update(_database.productionOrderDetails)..where(
          (db.$ProductionOrderDetailsTable table) => table.id.equals(detailId),
        ))
        .write(
          db.ProductionOrderDetailsCompanion(
            updatedAt: Value(now),
            localUpdatedAt: Value(now),
            isSynced: const Value(false),
          ),
        );
  }

  String _activeDetailStageStatusForStageCode(String? stageCode) {
    return switch (_normalizeStageValue(stageCode ?? '')) {
      'embroidery' => 'embroidering',
      'sewing' => 'sewing',
      'qc' => 'qc',
      'packing' => 'packing',
      'printing' => 'printing',
      'cutting' => 'cutting',
      _ => _normalizeStageValue(stageCode ?? ''),
    };
  }

  Future<_StageSnapshot?> _resolveStageById(String? stageId) async {
    final String normalized = stageId?.trim() ?? '';
    if (normalized.isEmpty) {
      return null;
    }
    final db.ProductionStage? row =
        await (_database.select(_database.productionStages)..where(
              (db.$ProductionStagesTable table) => table.id.equals(normalized),
            ))
            .getSingleOrNull();
    if (row == null) {
      return null;
    }
    return _StageSnapshot(id: row.id, code: row.code, name: row.name);
  }

  Future<_StageSnapshot?> _resolveStageByCode(String stageCode) async {
    final String normalized = _normalizeStageValue(stageCode);
    if (normalized.isEmpty) {
      return null;
    }
    final List<db.ProductionStage> rows =
        await (_database.select(_database.productionStages)..where(
              (db.$ProductionStagesTable table) =>
                  table.code.equals(normalized),
            ))
            .get();
    if (rows.isEmpty) {
      return null;
    }
    final db.ProductionStage row = rows.first;
    return _StageSnapshot(id: row.id, code: row.code, name: row.name);
  }

  Future<int?> _resolveStageSortOrderForVariant({
    required String productVariantId,
    String? stageId,
    String? stageCode,
  }) async {
    final String normalizedVariantId = productVariantId.trim();
    if (normalizedVariantId.isEmpty) {
      return null;
    }

    final db.ProductVariant? variant =
        await (_database.select(_database.productVariants)..where(
              (db.$ProductVariantsTable table) =>
                  table.id.equals(normalizedVariantId),
            ))
            .getSingleOrNull();
    if (variant == null) {
      return null;
    }

    final String normalizedStageId = stageId?.trim() ?? '';
    String? resolvedStageId = normalizedStageId.isEmpty
        ? null
        : normalizedStageId;
    if (resolvedStageId == null) {
      final String normalizedStageCode = _normalizeStageValue(stageCode ?? '');
      if (normalizedStageCode.isEmpty) {
        return null;
      }
      final _StageSnapshot? stage = await _resolveStageByCode(
        normalizedStageCode,
      );
      resolvedStageId = stage?.id;
    }
    if (resolvedStageId == null || resolvedStageId.isEmpty) {
      return null;
    }

    final db.ProductProductionStage? productStage =
        await (_database.select(_database.productProductionStages)..where(
              (db.$ProductProductionStagesTable table) =>
                  table.productId.equals(variant.productId) &
                  table.stageId.equals(resolvedStageId!),
            ))
            .getSingleOrNull();
    return productStage?.sortOrder;
  }

  String _shortId(String value) {
    return value.length <= 8 ? value : value.substring(0, 8);
  }

  String _stableItemIdentifier(Object item) {
    if (item is ProductionUnitItem) {
      final String serial = item.serialCode?.trim() ?? '';
      if (serial.isNotEmpty) {
        return serial;
      }
      return item.unitNumber.toString();
    }
    if (item is db.ProductionItem) {
      final String serial = item.serialCode?.trim() ?? '';
      if (serial.isNotEmpty) {
        return serial;
      }
      return item.unitNumber.toString();
    }
    return '';
  }

  Future<void> _enqueueProductionAction({
    required String accountId,
    required String warehouseId,
    required String actionType,
    required String? entityId,
    required Map<String, dynamic> payload,
    required DateTime now,
  }) {
    return _database
        .into(_database.productionSyncQueue)
        .insert(
          db.ProductionSyncQueueCompanion.insert(
            id: _queueId(),
            accountId: accountId,
            warehouseId: warehouseId,
            actionType: actionType,
            entityId: Value(entityId),
            payloadJson: jsonEncode(payload),
            status: const Value('pending'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  String _queueId() {
    final Random random = Random.secure();
    final int seed = random.nextInt(1 << 32);
    return 'psq_${DateTime.now().microsecondsSinceEpoch}_$seed';
  }

  String _localProductionItemId() {
    return _localUuid();
  }

  bool _looksLikeUuid(String value) {
    final RegExp uuidPattern = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
    );
    return uuidPattern.hasMatch(value.trim());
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

  String _localUuid() {
    final Random random = Random.secure();
    final List<int> bytes = List<int>.generate(
      16,
      (_) => random.nextInt(256),
      growable: false,
    );
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final String hex = bytes
        .map((int byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }
}

class _VariantSnapshot {
  const _VariantSnapshot({
    required this.id,
    required this.productId,
    required this.productCode,
    required this.productName,
    required this.sku,
    required this.color,
    required this.size,
    required this.unit,
    required this.detailIds,
  });

  const _VariantSnapshot.empty()
    : id = '',
      productId = '',
      productCode = '',
      productName = '',
      sku = '',
      color = '',
      size = '',
      unit = 'pcs',
      detailIds = const <String>{};

  final String id;
  final String productId;
  final String productCode;
  final String productName;
  final String sku;
  final String color;
  final String size;
  final String unit;
  final Set<String> detailIds;

  factory _VariantSnapshot.fromLine(ProductionOrderLineDetail line) {
    final String syntheticProductId =
        '${line.productCode.trim().isEmpty ? line.productVariantId : line.productCode}|${line.productName}';
    return _VariantSnapshot(
      id: line.productVariantId,
      productId: syntheticProductId,
      productCode: line.productCode,
      productName: line.productName,
      sku: line.sku,
      color: line.color,
      size: line.size,
      unit: line.unit,
      detailIds: <String>{line.id},
    );
  }

  _VariantSnapshot merge(_VariantSnapshot other) {
    if (id.isEmpty) {
      return other;
    }
    return _VariantSnapshot(
      id: id,
      productId: productId,
      productCode: productCode,
      productName: productName,
      sku: sku,
      color: color,
      size: size,
      unit: unit,
      detailIds: <String>{...detailIds, ...other.detailIds},
    );
  }
}

class _StageSnapshot {
  const _StageSnapshot({
    required this.id,
    required this.code,
    required this.name,
  });

  final String id;
  final String code;
  final String name;
}

class _PackingTempBinSnapshot {
  const _PackingTempBinSnapshot({
    required this.tempBinId,
    required this.tempBinCode,
    required this.warehouseId,
    required this.quantity,
  });

  final String tempBinId;
  final String tempBinCode;
  final String? warehouseId;
  final int quantity;
}

class _ProductionDirtyRows {
  const _ProductionDirtyRows({
    required this.productionOrders,
    required this.productionOrderDetails,
    required this.productionItems,
    required this.productionItemRejectedPanels,
    required this.productionItemPanelRepairs,
    required this.productionPackingTempBins,
    required this.warehouseLines,
    required this.warehouseStorageZoneGroups,
    required this.warehouseStorageBins,
    required this.warehouseBulkEntries,
    required this.warehouseLineJobs,
    required this.productionItemStageEvents,
    required this.warehouseInventoryEvents,
    required this.legacyTempIdCount,
    required this.hasLegacyTempIds,
  });

  final List<_DirtySyncRow> productionOrders;
  final List<_DirtySyncRow> productionOrderDetails;
  final List<_DirtySyncRow> productionItems;
  final List<_DirtySyncRow> productionItemRejectedPanels;
  final List<_DirtySyncRow> productionItemPanelRepairs;
  final List<_DirtySyncRow> productionPackingTempBins;
  final List<_DirtySyncRow> warehouseLines;
  final List<_DirtySyncRow> warehouseStorageZoneGroups;
  final List<_DirtySyncRow> warehouseStorageBins;
  final List<_DirtySyncRow> warehouseBulkEntries;
  final List<_DirtySyncRow> warehouseLineJobs;
  final List<_DirtySyncRow> productionItemStageEvents;
  final List<_DirtySyncRow> warehouseInventoryEvents;
  final int legacyTempIdCount;
  final bool hasLegacyTempIds;

  bool get isEmpty => totalCount == 0;

  List<_ProductionDirtyTableBatch> get tables => <_ProductionDirtyTableBatch>[
    _ProductionDirtyTableBatch(
      tableName: 'production_orders',
      rows: productionOrders,
    ),
    _ProductionDirtyTableBatch(
      tableName: 'production_order_details',
      rows: productionOrderDetails,
    ),
    _ProductionDirtyTableBatch(
      tableName: 'production_items',
      rows: productionItems,
    ),
    _ProductionDirtyTableBatch(
      tableName: 'production_item_rejected_panels',
      rows: productionItemRejectedPanels,
    ),
    _ProductionDirtyTableBatch(
      tableName: 'production_item_panel_repairs',
      rows: productionItemPanelRepairs,
    ),
    _ProductionDirtyTableBatch(
      tableName: 'production_packing_temp_bins',
      rows: productionPackingTempBins,
    ),
    _ProductionDirtyTableBatch(
      tableName: 'warehouse_lines',
      rows: warehouseLines,
    ),
    _ProductionDirtyTableBatch(
      tableName: 'warehouse_open_bin_groups',
      rows: warehouseStorageZoneGroups,
    ),
    _ProductionDirtyTableBatch(
      tableName: 'warehouse_open_bins',
      rows: warehouseStorageBins,
    ),
    _ProductionDirtyTableBatch(
      tableName: 'warehouse_bulk_entries',
      rows: warehouseBulkEntries,
    ),
    _ProductionDirtyTableBatch(
      tableName: 'warehouse_line_jobs',
      rows: warehouseLineJobs,
    ),
    _ProductionDirtyTableBatch(
      tableName: 'production_item_stage_events',
      rows: productionItemStageEvents,
    ),
    _ProductionDirtyTableBatch(
      tableName: 'warehouse_inventory_events',
      rows: warehouseInventoryEvents,
    ),
  ];

  int get syncableCount =>
      productionOrders.length +
      productionOrderDetails.length +
      productionItems.length +
      productionItemRejectedPanels.length +
      productionItemPanelRepairs.length +
      productionPackingTempBins.length +
      warehouseLines.length +
      warehouseStorageZoneGroups.length +
      warehouseStorageBins.length +
      warehouseBulkEntries.length +
      warehouseLineJobs.length +
      productionItemStageEvents.length +
      warehouseInventoryEvents.length;

  int get totalCount => syncableCount + legacyTempIdCount;
}

class _ProductionDirtyTableBatch {
  const _ProductionDirtyTableBatch({
    required this.tableName,
    required this.rows,
  });

  final String tableName;
  final List<_DirtySyncRow> rows;
}

class _ProductionDirtyRowsChunk {
  const _ProductionDirtyRowsChunk({required this.rows});

  final List<_DirtySyncRow> rows;

  List<Map<String, dynamic>> get payloadRows =>
      rows.map((_DirtySyncRow row) => row.payload).toList(growable: false);
}

class _DirtySyncRow {
  const _DirtySyncRow({
    required this.id,
    required this.localUpdatedAt,
    required this.payload,
  });

  final String id;
  final DateTime localUpdatedAt;
  final Map<String, dynamic> payload;

  int get encodedPayloadBytes => utf8.encode(jsonEncode(payload)).length;
}
