import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart';
import 'package:production_inventory_system/features/production/0_data/data_sources/production_order_local_data_source.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_packing_temp_bin.dart';

void main() {
  group('stagePackingItemInTempBin', () {
    late AppLocalDatabase database;
    late ProductionOrderLocalDataSource dataSource;

    setUp(() async {
      database = AppLocalDatabase.forTesting(NativeDatabase.memory());
      dataSource = ProductionOrderLocalDataSource(database: database);
      await _seedPackingScenario(database);
    });

    tearDown(() async {
      await database.close();
    });

    test('reuses the active temp bin for the same detail and user', () async {
      final ProductionPackingTempBinSummary first = await dataSource
          .stagePackingItemInTempBin(
            accountId: 'account-1',
            warehouseId: 'warehouse-1',
            productionOrderDetailId: 'detail-1',
            itemIdentifier: 'PACK-1',
            actorUserId: 'user-1',
          );

      final ProductionPackingTempBinSummary second = await dataSource
          .stagePackingItemInTempBin(
            accountId: 'account-1',
            warehouseId: 'warehouse-1',
            productionOrderDetailId: 'detail-1',
            itemIdentifier: 'PACK-2',
            actorUserId: 'user-1',
          );

      expect(second.tempBinId, first.tempBinId);
      expect(second.tempBinCode, first.tempBinCode);
      expect(second.quantity, 2);
      expect(
        RegExp(r'^PTB-\d{17}-[0-9A-F]{6}$').hasMatch(first.tempBinCode ?? ''),
        isTrue,
      );

      final List<ProductionItem> items = await _loadItems(database, 'detail-1');
      expect(
        items.where((ProductionItem item) => item.id.startsWith('item-pack')),
        isEmpty,
      );

      final List<ProductionPackingTempBin> tempBins = await database
          .select(database.productionPackingTempBins)
          .get();
      expect(tempBins, hasLength(1));
      expect(tempBins.single.id, first.tempBinId);
      expect(tempBins.single.quantity, 2);
    });

    test(
      'keeps the packing line until the last active packing item is staged',
      () async {
        await dataSource.stagePackingItemInTempBin(
          accountId: 'account-1',
          warehouseId: 'warehouse-1',
          productionOrderDetailId: 'detail-1',
          itemIdentifier: 'PACK-1',
          actorUserId: 'user-1',
        );

        final ProductionOrderDetail detailAfterFirst = await _loadDetail(
          database,
          'detail-1',
        );
        expect(detailAfterFirst.warehouseLineId, 'line-packing-1');

        final List<ProductionItem> itemsAfterFirst = await _loadItems(
          database,
          'detail-1',
        );
        expect(
          itemsAfterFirst
              .where(
                (ProductionItem item) => item.currentStageCode == 'packing',
              )
              .every(
                (ProductionItem item) =>
                    item.warehouseLineId == 'line-packing-1',
              ),
          isTrue,
        );

        await dataSource.stagePackingItemInTempBin(
          accountId: 'account-1',
          warehouseId: 'warehouse-1',
          productionOrderDetailId: 'detail-1',
          itemIdentifier: 'PACK-2',
          actorUserId: 'user-1',
        );

        final ProductionOrderDetail detailAfterFinal = await _loadDetail(
          database,
          'detail-1',
        );
        expect(detailAfterFinal.warehouseLineId, isNull);
        expect(detailAfterFinal.stageStatus, 'packing');
        expect(detailAfterFinal.currentStageStatus, 'packing');

        final List<ProductionItem> itemsAfterFinal = await _loadItems(
          database,
          'detail-1',
        );
        expect(
          itemsAfterFinal.where(
            (ProductionItem item) => item.currentStageCode == 'packing',
          ),
          isEmpty,
        );
      },
    );

    test(
      'returns the active temp bin summary from local temp-bin rows',
      () async {
        final ProductionPackingTempBinSummary summary = await dataSource
            .stagePackingItemInTempBin(
              accountId: 'account-1',
              warehouseId: 'warehouse-1',
              productionOrderDetailId: 'detail-1',
              itemIdentifier: 'PACK-1',
              actorUserId: 'user-1',
            );

        final ProductionPackingTempBinSummary? active = await dataSource
            .getActivePackingTempBin(
              productionOrderDetailId: 'detail-1',
              actorUserId: 'user-1',
            );

        expect(active, isNotNull);
        expect(active!.tempBinId, summary.tempBinId);
        expect(active.tempBinCode, summary.tempBinCode);
        expect(active.quantity, 1);
      },
    );

    test('moves staged temp-bin items into an open bin locally', () async {
      final ProductionPackingTempBinSummary summary = await dataSource
          .stagePackingItemInTempBin(
            accountId: 'account-1',
            warehouseId: 'warehouse-1',
            productionOrderDetailId: 'detail-1',
            itemIdentifier: 'PACK-1',
            actorUserId: 'user-1',
          );
      await dataSource.stagePackingItemInTempBin(
        accountId: 'account-1',
        warehouseId: 'warehouse-1',
        productionOrderDetailId: 'detail-1',
        itemIdentifier: 'PACK-2',
        actorUserId: 'user-1',
      );

      final List<ProductionPackingTempBinItemRecord> stagedRecordsBeforeMove =
          await dataSource.getPackingTempBinItems(warehouseId: 'warehouse-1');
      expect(stagedRecordsBeforeMove, hasLength(1));
      expect(
        stagedRecordsBeforeMove
            .map((ProductionPackingTempBinItemRecord item) => item.tempBinId)
            .toSet(),
        <String>{summary.tempBinId!},
      );

      await dataSource.queueTransferPackingTempBinToOpenBin(
        accountId: 'account-1',
        warehouseId: 'warehouse-1',
        tempBinId: summary.tempBinId!,
        openBinId: 'open-bin-1',
      );

      final WarehouseStorageBin openBin = await (database.select(
        database.warehouseStorageBins,
      )..where((tbl) => tbl.id.equals('open-bin-1'))).getSingle();
      expect(openBin.packedItemCount, 2);
      expect(openBin.currentProductVariantId, 'variant-1');
      expect(openBin.currentProductionOrderDetailId, 'detail-1');

      final ProductionOrderDetail detail = await _loadDetail(
        database,
        'detail-1',
      );
      expect(detail.packedQuantity, 2);
      expect(detail.stageStatus, 'packed');
      expect(detail.currentStageStatus, 'packed');
      expect(detail.assignedStage, isNull);
      expect(detail.warehouseLineId, isNull);

      final List<ProductionItem> remainingItems = await _loadItems(
        database,
        'detail-1',
      );
      expect(
        remainingItems.where(
          (ProductionItem item) => item.id.startsWith('item-pack'),
        ),
        isEmpty,
      );
      expect(
        remainingItems.where(
          (ProductionItem item) => item.id.startsWith('item-qc'),
        ),
        hasLength(2),
      );

      final List<ProductionPackingTempBinItemRecord> stagedRecordsAfterMove =
          await dataSource.getPackingTempBinItems(warehouseId: 'warehouse-1');
      expect(stagedRecordsAfterMove, isEmpty);

      final List<WarehouseInventoryEvent> events = await database
          .select(database.warehouseInventoryEvents)
          .get();
      expect(events, hasLength(1));
      final WarehouseInventoryEvent event = events.single;
      expect(event.eventType, 'packing_temp_bin_to_open_bin');
      expect(event.quantity, 2);
      expect(event.productionOrderId, 'order-1');
      expect(event.productVariantId, 'variant-1');
      expect(event.productionOrderDetailId, 'detail-1');
      expect(event.fromTempBinId, summary.tempBinId);
      expect(event.fromLabel, summary.tempBinCode);
      expect(event.toBinId, 'open-bin-1');
      expect(event.toLabel, 'Open Bin Group / A1');
      expect(event.createdBy, 'account-1');
      expect(event.productionItemIdsJson, isNull);
      expect(event.metadataJson, isNotNull);
      expect(
        event.metadataJson,
        contains('"tempBinId":"${summary.tempBinId}"'),
      );
      expect(event.metadataJson, contains('"openBinId":"open-bin-1"'));
      expect(event.metadataJson, contains('"openBinCode":"OB-A1"'));
      expect(event.metadataJson, contains('"openBinSection":"Open Bin Group"'));
      expect(event.metadataJson, contains('"movedQuantity":2'));
      expect(event.metadataJson, contains('"storageModel":"open_bin_counter"'));
    });

    test(
      'rejects staging an item that is no longer available after staging',
      () async {
        await dataSource.stagePackingItemInTempBin(
          accountId: 'account-1',
          warehouseId: 'warehouse-1',
          productionOrderDetailId: 'detail-1',
          itemIdentifier: 'PACK-1',
          actorUserId: 'user-1',
        );

        expect(
          () => dataSource.stagePackingItemInTempBin(
            accountId: 'account-1',
            warehouseId: 'warehouse-1',
            productionOrderDetailId: 'detail-1',
            itemIdentifier: 'PACK-1',
            actorUserId: 'user-1',
          ),
          throwsA(
            isA<StateError>().having(
              (StateError error) => error.message,
              'message',
              'No packing item matched that identifier.',
            ),
          ),
        );
      },
    );
  });
}

Future<void> _seedPackingScenario(AppLocalDatabase database) async {
  final DateTime now = DateTime(2026, 6, 20, 10);

  await database
      .into(database.productionStages)
      .insert(
        ProductionStagesCompanion.insert(
          id: 'stage-packing',
          code: 'packing',
          name: 'Packing',
          createdAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(true),
          localUpdatedAt: Value(now),
        ),
      );
  await database
      .into(database.products)
      .insert(
        ProductsCompanion.insert(
          id: 'product-1',
          productCode: 'P-001',
          productName: 'Test Shirt',
          warehouseId: const Value('warehouse-1'),
          createdAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(true),
          localUpdatedAt: Value(now),
        ),
      );
  await database
      .into(database.productVariants)
      .insert(
        ProductVariantsCompanion.insert(
          id: 'variant-1',
          productId: 'product-1',
          sku: 'SKU-001',
          color: 'Black',
          size: 'M',
          createdAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(true),
          localUpdatedAt: Value(now),
        ),
      );
  await database
      .into(database.productionOrders)
      .insert(
        ProductionOrdersCompanion.insert(
          id: 'order-1',
          poNumber: 'PO-001',
          customerName: 'Customer',
          dueDate: now,
          warehouseId: const Value('warehouse-1'),
          status: const Value('in_progress'),
          totalQuantity: const Value(4),
          createdAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(true),
          localUpdatedAt: Value(now),
        ),
      );
  await database
      .into(database.productionOrderDetails)
      .insert(
        ProductionOrderDetailsCompanion.insert(
          id: 'detail-1',
          productionOrderId: 'order-1',
          lineNumber: 1,
          productVariantId: 'variant-1',
          requestedQuantity: const Value(4),
          warehouseLineId: const Value('line-packing-1'),
          assignedStage: const Value('Packing'),
          stageStatus: const Value('packing'),
          currentStageId: const Value('stage-packing'),
          currentStageCode: const Value('packing'),
          currentStageStatus: const Value('packing'),
          createdAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(true),
          localUpdatedAt: Value(now),
        ),
      );
  await database
      .into(database.warehouseLines)
      .insert(
        WarehouseLinesCompanion.insert(
          id: 'line-packing-1',
          warehouseId: 'warehouse-1',
          name: 'Packing Line 1',
          productionStageId: const Value('stage-packing'),
          createdAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(true),
          localUpdatedAt: Value(now),
        ),
      );
  await database
      .into(database.warehouseStorageZoneGroups)
      .insert(
        WarehouseStorageZoneGroupsCompanion.insert(
          id: 'group-open-1',
          warehouseId: 'warehouse-1',
          zoneType: 'open_bin',
          name: 'Open Bin Group',
          labelPrefix: const Value('OB'),
          rowsCount: const Value(1),
          columnsCount: const Value(1),
          createdAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(true),
          localUpdatedAt: Value(now),
        ),
      );
  await database
      .into(database.warehouseStorageBins)
      .insert(
        WarehouseStorageBinsCompanion.insert(
          id: 'open-bin-1',
          warehouseId: 'warehouse-1',
          groupId: 'group-open-1',
          rowIndex: const Value(0),
          columnIndex: const Value(0),
          cellLabel: 'A1',
          binCode: 'OB-A1',
          isActive: const Value(true),
          packedItemCount: const Value(0),
          maxItemCount: const Value(20),
          currentProductVariantId: const Value(null),
          currentProductionOrderDetailId: const Value(null),
          createdAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(true),
          localUpdatedAt: Value(now),
        ),
      );
  await database
      .into(database.warehouseLineJobs)
      .insert(
        WarehouseLineJobsCompanion.insert(
          id: 'job-1',
          warehouseId: 'warehouse-1',
          warehouseLineId: 'line-packing-1',
          productionOrderId: 'order-1',
          productionOrderDetailId: 'detail-1',
          stageCode: const Value('packing'),
          stageName: const Value('Packing'),
          stageStatus: const Value('packing'),
          quantity: const Value(2),
          startedAt: Value(now),
          status: const Value('active'),
          createdAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(true),
          localUpdatedAt: Value(now),
        ),
      );

  for (final ({String id, int unitNumber, String stageCode, String? lineId})
      item
      in <({String id, int unitNumber, String stageCode, String? lineId})>[
        (
          id: 'item-pack-1',
          unitNumber: 1,
          stageCode: 'packing',
          lineId: 'line-packing-1',
        ),
        (
          id: 'item-pack-2',
          unitNumber: 2,
          stageCode: 'packing',
          lineId: 'line-packing-1',
        ),
        (id: 'item-qc-1', unitNumber: 3, stageCode: 'qc', lineId: 'line-qc-1'),
        (id: 'item-qc-2', unitNumber: 4, stageCode: 'qc', lineId: null),
      ]) {
    await database
        .into(database.productionItems)
        .insert(
          ProductionItemsCompanion.insert(
            id: item.id,
            productionOrderId: 'order-1',
            productionOrderDetailId: 'detail-1',
            productVariantId: 'variant-1',
            unitNumber: item.unitNumber,
            serialCode: Value(
              item.stageCode == 'packing'
                  ? 'PACK-${item.unitNumber}'
                  : 'QC-${item.unitNumber}',
            ),
            currentStageId: Value(
              item.stageCode == 'packing' ? 'stage-packing' : 'stage-qc',
            ),
            currentStageCode: Value(item.stageCode),
            currentStageName: Value(
              item.stageCode == 'packing' ? 'Packing' : 'Quality Check',
            ),
            warehouseLineId: Value(item.lineId),
            status: const Value('pending'),
            warehouseId: const Value('warehouse-1'),
            createdAt: Value(now),
            updatedAt: Value(now),
            isSynced: const Value(true),
            localUpdatedAt: Value(now),
          ),
        );
  }
}

Future<ProductionOrderDetail> _loadDetail(
  AppLocalDatabase database,
  String detailId,
) {
  return (database.select(
    database.productionOrderDetails,
  )..where((tbl) => tbl.id.equals(detailId))).getSingle();
}

Future<List<ProductionItem>> _loadItems(
  AppLocalDatabase database,
  String detailId,
) {
  return (database.select(database.productionItems)..where(
        (tbl) =>
            tbl.productionOrderDetailId.equals(detailId) &
            tbl.isDeleted.equals(false),
      ))
      .get();
}
