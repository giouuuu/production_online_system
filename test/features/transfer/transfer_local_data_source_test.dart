import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart';
import 'package:production_inventory_system/features/transfer/0_data/data_sources/transfer_local_data_source.dart';
import 'package:production_inventory_system/features/transfer/0_data/models/transfer_models.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

void main() {
  group('TransferLocalDataSource', () {
    late AppLocalDatabase database;
    late TransferLocalDataSource dataSource;

    setUp(() async {
      database = AppLocalDatabase.forTesting(NativeDatabase.memory());
      dataSource = TransferLocalDataSource(database: database);
    });

    tearDown(() async {
      await database.close();
    });

    test(
      'reads cached warehouses and falls back to selected warehouse',
      () async {
        await database.replaceCachedWarehouses(
          accountId: 'account-1',
          warehouses: <CachedWarehousesCompanion>[
            CachedWarehousesCompanion.insert(
              accountId: 'account-1',
              warehouseId: 'warehouse-2',
              code: 'WH-2',
              name: 'Warehouse Two',
            ),
          ],
        );

        final List<WarehouseSummary> cached = await dataSource
            .fetchCachedWarehouses(
              accountId: 'account-1',
              selectedWarehouse: const WarehouseSummary(
                id: 'warehouse-1',
                code: 'WH-1',
                name: 'Warehouse One',
                isActive: true,
              ),
            );
        final List<WarehouseSummary> fallback = await dataSource
            .fetchCachedWarehouses(
              accountId: null,
              selectedWarehouse: const WarehouseSummary(
                id: 'warehouse-9',
                code: 'WH-9',
                name: 'Warehouse Nine',
                isActive: true,
              ),
            );

        expect(cached.map((WarehouseSummary item) => item.id), <String>[
          'warehouse-1',
          'warehouse-2',
        ]);
        expect(fallback.single.id, 'warehouse-9');
      },
    );

    test(
      'tracks cold-cache vs cached-empty movement and detail snapshots',
      () async {
        final TransferRequestListSnapshot beforeList = await dataSource
            .fetchTransfers(accountId: 'account-1', warehouseId: 'warehouse-1');
        final TransferRequestDetailSnapshot beforeDetail = await dataSource
            .fetchTransferDetail(
              accountId: 'account-1',
              transferId: 'transfer-1',
            );
        final InventoryTransferMovementSnapshot beforeMovements =
            await dataSource.fetchTransferMovements(
              accountId: 'account-1',
              warehouseId: 'warehouse-1',
            );

        expect(beforeList.records, isEmpty);
        expect(beforeList.hasCachedSnapshot, isFalse);
        expect(beforeDetail.detail, isNull);
        expect(beforeDetail.hasCachedSnapshot, isFalse);
        expect(beforeMovements.records, isEmpty);
        expect(beforeMovements.hasCachedSnapshot, isFalse);

        await dataSource.replaceTransfers(
          accountId: 'account-1',
          warehouseId: 'warehouse-1',
          transfers: <TransferRequestSummary>[
            TransferRequestSummary(
              id: 'transfer-1',
              requestCode: 'TR-001',
              fromWarehouseId: 'warehouse-1',
              toWarehouseId: 'warehouse-2',
              fromWarehouseName: 'Warehouse One',
              toWarehouseName: 'Warehouse Two',
              status: 'open',
              createdAt: DateTime(2026, 6, 21, 9),
              updatedAt: DateTime(2026, 6, 21, 10),
            ),
          ],
        );
        await dataSource.replaceTransferDetail(
          accountId: 'account-1',
          detail: _detailOne(),
        );
        await dataSource.replaceTransferMovements(
          accountId: 'account-1',
          warehouseId: 'warehouse-1',
          movementType: null,
          records: const <InventoryTransferMovementRecord>[],
        );

        final TransferRequestListSnapshot afterList = await dataSource
            .fetchTransfers(accountId: 'account-1', warehouseId: 'warehouse-1');
        final TransferRequestDetailSnapshot afterDetail = await dataSource
            .fetchTransferDetail(
              accountId: 'account-1',
              transferId: 'transfer-1',
            );
        final InventoryTransferMovementSnapshot afterMovements =
            await dataSource.fetchTransferMovements(
              accountId: 'account-1',
              warehouseId: 'warehouse-1',
            );

        expect(afterList.hasCachedSnapshot, isTrue);
        expect(afterList.records.single.requestCode, 'TR-001');
        expect(afterDetail.hasCachedSnapshot, isTrue);
        expect(afterDetail.detail?.items, hasLength(2));
        expect(afterMovements.records, isEmpty);
        expect(afterMovements.hasCachedSnapshot, isTrue);
      },
    );

    test('replaces cached detail items and events transactionally', () async {
      await dataSource.replaceTransfers(
        accountId: 'account-1',
        warehouseId: 'warehouse-1',
        transfers: <TransferRequestSummary>[
          TransferRequestSummary(
            id: 'transfer-1',
            requestCode: 'TR-001',
            fromWarehouseId: 'warehouse-1',
            toWarehouseId: 'warehouse-2',
            fromWarehouseName: 'Warehouse One',
            toWarehouseName: 'Warehouse Two',
            status: 'open',
            createdAt: DateTime(2026, 6, 21, 9),
            updatedAt: DateTime(2026, 6, 21, 10),
          ),
        ],
      );
      await dataSource.replaceTransferDetail(
        accountId: 'account-1',
        detail: _detailOne(),
      );
      await dataSource.replaceTransferDetail(
        accountId: 'account-1',
        detail: _detailTwo(),
      );

      final TransferRequestDetailSnapshot snapshot = await dataSource
          .fetchTransferDetail(
            accountId: 'account-1',
            transferId: 'transfer-1',
          );

      expect(snapshot.detail, isNotNull);
      expect(snapshot.detail!.notes, 'Second cache');
      expect(snapshot.detail!.items, hasLength(1));
      expect(snapshot.detail!.items.single.id, 'item-2');
      expect(snapshot.detail!.events, hasLength(1));
      expect(snapshot.detail!.events.single.id, 'event-2');
    });

    test(
      'clears prior transfer cache when a different account becomes owner',
      () async {
        await dataSource.replaceTransfers(
          accountId: 'account-1',
          warehouseId: 'warehouse-1',
          transfers: <TransferRequestSummary>[
            TransferRequestSummary(
              id: 'transfer-1',
              requestCode: 'TR-001',
              fromWarehouseId: 'warehouse-1',
              toWarehouseId: 'warehouse-2',
              fromWarehouseName: 'Warehouse One',
              toWarehouseName: 'Warehouse Two',
              status: 'open',
              createdAt: DateTime(2026, 6, 21, 9),
              updatedAt: DateTime(2026, 6, 21, 10),
            ),
          ],
        );

        final TransferRequestListSnapshot accountOneSnapshot = await dataSource
            .fetchTransfers(accountId: 'account-1', warehouseId: 'warehouse-1');
        expect(accountOneSnapshot.records, hasLength(1));

        await dataSource.replaceTransfers(
          accountId: 'account-2',
          warehouseId: 'warehouse-1',
          transfers: const <TransferRequestSummary>[],
        );

        final TransferRequestListSnapshot accountOneAfterSwitch =
            await dataSource.fetchTransfers(
              accountId: 'account-1',
              warehouseId: 'warehouse-1',
            );
        final TransferRequestListSnapshot accountTwoAfterSwitch =
            await dataSource.fetchTransfers(
              accountId: 'account-2',
              warehouseId: 'warehouse-1',
            );

        expect(accountOneAfterSwitch.records, isEmpty);
        expect(accountOneAfterSwitch.hasCachedSnapshot, isFalse);
        expect(accountTwoAfterSwitch.records, isEmpty);
        expect(accountTwoAfterSwitch.hasCachedSnapshot, isTrue);
      },
    );

    test(
      'creates an offline transfer with zeroed workflow quantities',
      () async {
        await _seedTransferWarehouses(database);
        await _seedTransferInventory(
          database,
          warehouseId: 'warehouse-1',
          variantId: 'variant-1',
          bulkQuantity: 6,
          pickQuantity: 2,
        );

        final String localTransferId = await dataSource.saveTransferOffline(
          accountId: 'account-1',
          actorUserId: 'user-1',
          actorName: 'User One',
          fromWarehouseId: 'warehouse-1',
          toWarehouseId: 'warehouse-2',
          transferId: null,
          notes: 'Offline create',
          items: const <TransferRequestItem>[
            TransferRequestItem(
              id: '',
              productVariantId: 'variant-1',
              sku: 'SKU-1',
              itemName: 'Item One',
              uom: 'pcs',
              qtyRequested: 4,
              qtyApproved: 99,
              qtyDispatched: 99,
              qtyReceived: 99,
              onHandInBulkAndPick: 0,
              reservedForTransfer: 0,
            ),
          ],
        );

        final TransferRequestDetailSnapshot snapshot = await dataSource
            .fetchTransferDetail(
              accountId: 'account-1',
              transferId: localTransferId,
            );

        expect(snapshot.detail, isNotNull);
        expect(snapshot.detail!.status, 'open');
        expect(snapshot.detail!.notes, 'Offline create');
        expect(snapshot.detail!.items.single.qtyRequested, 4);
        expect(snapshot.detail!.items.single.qtyApproved, 0);
        expect(snapshot.detail!.items.single.qtyDispatched, 0);
        expect(snapshot.detail!.items.single.qtyReceived, 0);
        expect(snapshot.detail!.items.single.onHandInBulkAndPick, 8);
        expect(snapshot.detail!.events.first.eventType, 'created');
        expect(
          await dataSource.countPendingSyncQueue(warehouseId: 'warehouse-1'),
          1,
        );
      },
    );

    test(
      'approves offline transfer using bulk and pick availability only',
      () async {
        await _seedTransferWarehouses(database);
        await _seedTransferInventory(
          database,
          warehouseId: 'warehouse-1',
          variantId: 'variant-1',
          bulkQuantity: 5,
          pickQuantity: 1,
        );

        final String localTransferId = await dataSource.saveTransferOffline(
          accountId: 'account-1',
          actorUserId: 'user-1',
          actorName: 'User One',
          fromWarehouseId: 'warehouse-1',
          toWarehouseId: 'warehouse-2',
          transferId: null,
          notes: null,
          items: const <TransferRequestItem>[
            TransferRequestItem(
              id: '',
              productVariantId: 'variant-1',
              sku: 'SKU-1',
              itemName: 'Item One',
              uom: 'pcs',
              qtyRequested: 4,
              qtyApproved: 0,
              qtyDispatched: 0,
              qtyReceived: 0,
              onHandInBulkAndPick: 0,
              reservedForTransfer: 0,
            ),
          ],
        );
        final String itemId = (await dataSource.fetchTransferDetail(
          accountId: 'account-1',
          transferId: localTransferId,
        )).detail!.items.single.id;

        await dataSource.approveTransferOffline(
          accountId: 'account-1',
          actorName: 'User One',
          transferId: localTransferId,
          approvedByItemId: <String, int>{itemId: 4},
        );

        final TransferRequestDetailSnapshot snapshot = await dataSource
            .fetchTransferDetail(
              accountId: 'account-1',
              transferId: localTransferId,
            );
        expect(snapshot.detail!.status, 'approved');
        expect(snapshot.detail!.items.single.qtyApproved, 4);
        expect(
          snapshot.detail!.events.any(
            (TransferRequestEvent event) => event.eventType == 'approved',
          ),
          isTrue,
        );
      },
    );

    test(
      'dispatch and receive offline write movement rows and quantities',
      () async {
        await _seedTransferWarehouses(database);
        await _seedTransferInventory(
          database,
          warehouseId: 'warehouse-1',
          variantId: 'variant-1',
          bulkQuantity: 3,
          pickQuantity: 2,
        );

        final String localTransferId = await dataSource.saveTransferOffline(
          accountId: 'account-1',
          actorUserId: 'user-1',
          actorName: 'User One',
          fromWarehouseId: 'warehouse-1',
          toWarehouseId: 'warehouse-2',
          transferId: null,
          notes: null,
          items: const <TransferRequestItem>[
            TransferRequestItem(
              id: '',
              productVariantId: 'variant-1',
              sku: 'SKU-1',
              itemName: 'Item One',
              uom: 'pcs',
              qtyRequested: 3,
              qtyApproved: 0,
              qtyDispatched: 0,
              qtyReceived: 0,
              onHandInBulkAndPick: 0,
              reservedForTransfer: 0,
            ),
          ],
        );
        final String itemId = (await dataSource.fetchTransferDetail(
          accountId: 'account-1',
          transferId: localTransferId,
        )).detail!.items.single.id;
        await dataSource.approveTransferOffline(
          accountId: 'account-1',
          actorName: 'User One',
          transferId: localTransferId,
          approvedByItemId: <String, int>{itemId: 3},
        );
        await dataSource.transitionTransferOffline(
          accountId: 'account-1',
          actorName: 'User One',
          transferId: localTransferId,
          toStatus: 'in_transit',
        );
        await dataSource.transitionTransferOffline(
          accountId: 'account-1',
          actorName: 'User One',
          transferId: localTransferId,
          toStatus: 'delivered',
        );
        await dataSource.transitionTransferOffline(
          accountId: 'account-1',
          actorName: 'User One',
          transferId: localTransferId,
          toStatus: 'received',
        );

        final TransferRequestDetailSnapshot detail = await dataSource
            .fetchTransferDetail(
              accountId: 'account-1',
              transferId: localTransferId,
            );
        final InventoryTransferMovementSnapshot outbound = await dataSource
            .fetchTransferMovements(
              accountId: 'account-1',
              warehouseId: 'warehouse-1',
              movementType: 'transfer_out',
            );
        final InventoryTransferMovementSnapshot inbound = await dataSource
            .fetchTransferMovements(
              accountId: 'account-1',
              warehouseId: 'warehouse-2',
              movementType: 'transfer_in',
            );

        expect(detail.detail!.status, 'received');
        expect(detail.detail!.items.single.qtyDispatched, 3);
        expect(detail.detail!.items.single.qtyReceived, 3);
        expect(outbound.records.single.quantity, 3);
        expect(inbound.records.single.quantity, 3);
      },
    );
  });
}

TransferRequestDetail _detailOne() {
  return TransferRequestDetail(
    id: 'transfer-1',
    requestCode: 'TR-001',
    fromWarehouseId: 'warehouse-1',
    toWarehouseId: 'warehouse-2',
    fromWarehouseName: 'Warehouse One',
    toWarehouseName: 'Warehouse Two',
    status: 'open',
    notes: 'First cache',
    items: const <TransferRequestItem>[
      TransferRequestItem(
        id: 'item-1',
        productVariantId: 'variant-1',
        sku: 'SKU-1',
        itemName: 'Item One',
        uom: 'pcs',
        qtyRequested: 5,
        qtyApproved: 0,
        qtyDispatched: 0,
        qtyReceived: 0,
        onHandInBulkAndPick: 8,
        reservedForTransfer: 1,
      ),
      TransferRequestItem(
        id: 'item-2',
        productVariantId: 'variant-2',
        sku: 'SKU-2',
        itemName: 'Item Two',
        uom: 'pcs',
        qtyRequested: 2,
        qtyApproved: 1,
        qtyDispatched: 0,
        qtyReceived: 0,
        onHandInBulkAndPick: 3,
        reservedForTransfer: 0,
      ),
    ],
    events: <TransferRequestEvent>[
      TransferRequestEvent(
        id: 'event-1',
        eventType: 'created',
        eventTitle: 'Created',
        eventDetail: 'Transfer created',
        actorName: 'User One',
        createdAt: DateTime(2026, 6, 21, 10),
      ),
    ],
  );
}

TransferRequestDetail _detailTwo() {
  return TransferRequestDetail(
    id: 'transfer-1',
    requestCode: 'TR-001',
    fromWarehouseId: 'warehouse-1',
    toWarehouseId: 'warehouse-2',
    fromWarehouseName: 'Warehouse One',
    toWarehouseName: 'Warehouse Two',
    status: 'approved',
    notes: 'Second cache',
    items: const <TransferRequestItem>[
      TransferRequestItem(
        id: 'item-2',
        productVariantId: 'variant-2',
        sku: 'SKU-2',
        itemName: 'Item Two',
        uom: 'pcs',
        qtyRequested: 3,
        qtyApproved: 3,
        qtyDispatched: 1,
        qtyReceived: 0,
        onHandInBulkAndPick: 4,
        reservedForTransfer: 1,
      ),
    ],
    events: <TransferRequestEvent>[
      TransferRequestEvent(
        id: 'event-2',
        eventType: 'approved',
        eventTitle: 'Approved',
        eventDetail: 'Transfer approved',
        actorName: 'User Two',
        createdAt: DateTime(2026, 6, 21, 11),
      ),
    ],
  );
}

Future<void> _seedTransferWarehouses(AppLocalDatabase database) async {
  await database.replaceCachedWarehouses(
    accountId: 'account-1',
    warehouses: <CachedWarehousesCompanion>[
      CachedWarehousesCompanion.insert(
        accountId: 'account-1',
        warehouseId: 'warehouse-1',
        code: 'WH-1',
        name: 'Warehouse One',
      ),
      CachedWarehousesCompanion.insert(
        accountId: 'account-1',
        warehouseId: 'warehouse-2',
        code: 'WH-2',
        name: 'Warehouse Two',
      ),
    ],
  );
}

Future<void> _seedTransferInventory(
  AppLocalDatabase database, {
  required String warehouseId,
  required String variantId,
  required int bulkQuantity,
  required int pickQuantity,
}) async {
  await database
      .into(database.products)
      .insert(
        ProductsCompanion.insert(
          id: 'product-$variantId',
          productCode: 'P-$variantId',
          productName: 'Product $variantId',
          warehouseId: Value(warehouseId),
        ),
      );
  await database
      .into(database.productVariants)
      .insert(
        ProductVariantsCompanion.insert(
          id: variantId,
          productId: 'product-$variantId',
          sku: 'SKU-1',
          color: 'Black',
          size: 'L',
          unit: const Value('pcs'),
        ),
      );
  await database
      .into(database.warehouseStorageZoneGroups)
      .insert(
        WarehouseStorageZoneGroupsCompanion.insert(
          id: '$warehouseId-bulk-group',
          warehouseId: warehouseId,
          zoneType: 'bulk_zone',
          name: 'Bulk',
          labelPrefix: const Value('BK'),
        ),
      );
  await database
      .into(database.warehouseStorageZoneGroups)
      .insert(
        WarehouseStorageZoneGroupsCompanion.insert(
          id: '$warehouseId-pick-group',
          warehouseId: warehouseId,
          zoneType: 'pick_zone',
          name: 'Pick',
          labelPrefix: const Value('PK'),
        ),
      );
  await database
      .into(database.warehouseStorageBins)
      .insert(
        WarehouseStorageBinsCompanion.insert(
          id: '$warehouseId-bulk-bin',
          warehouseId: warehouseId,
          groupId: '$warehouseId-bulk-group',
          cellLabel: 'A1',
          binCode: 'BK-01',
        ),
      );
  await database
      .into(database.warehouseStorageBins)
      .insert(
        WarehouseStorageBinsCompanion.insert(
          id: '$warehouseId-pick-bin',
          warehouseId: warehouseId,
          groupId: '$warehouseId-pick-group',
          cellLabel: 'P1',
          binCode: 'PK-01',
          currentProductVariantId: Value(variantId),
          packedItemCount: Value(pickQuantity),
        ),
      );
  await database
      .into(database.warehouseBulkEntries)
      .insert(
        WarehouseBulkEntriesCompanion.insert(
          id: '$warehouseId-bulk-entry',
          warehouseId: warehouseId,
          bulkBinId: '$warehouseId-bulk-bin',
          productVariantId: variantId,
          entryCode: 'BULK-1',
          quantity: Value(bulkQuantity),
        ),
      );
}
