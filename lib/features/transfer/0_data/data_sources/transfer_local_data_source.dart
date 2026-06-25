import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart'
    as db;
import 'package:production_inventory_system/features/transfer/0_data/models/transfer_models.dart';
import 'package:production_inventory_system/features/transfer/1_domain/models/transfer_domain_rules.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

class TransferLocalDataSource {
  const TransferLocalDataSource({required db.AppLocalDatabase database})
    : _database = database;

  final db.AppLocalDatabase _database;

  static const String _transferListCheckpointKey = 'transfer_read_cache_list';
  static const String _transferMovementCheckpointKey =
      'transfer_read_cache_movements';
  static const String _transferCacheOwnerCheckpointKey =
      'transfer_read_cache_owner';

  Future<List<WarehouseSummary>> fetchCachedWarehouses({
    required String? accountId,
    required WarehouseSummary? selectedWarehouse,
  }) async {
    final String normalizedAccountId = accountId?.trim() ?? '';
    final List<WarehouseSummary> cached = normalizedAccountId.isEmpty
        ? <WarehouseSummary>[]
        : (await _database.loadCachedWarehouses(normalizedAccountId))
              .map(
                (db.CachedWarehouse row) => WarehouseSummary(
                  id: row.warehouseId,
                  code: row.code,
                  name: row.name,
                  isActive: row.isActive,
                  membershipStatus: row.membershipStatus,
                ),
              )
              .toList(growable: true);

    if (selectedWarehouse != null &&
        !cached.any(
          (WarehouseSummary item) => item.id == selectedWarehouse.id,
        )) {
      cached.add(selectedWarehouse);
    }

    cached.sort(
      (WarehouseSummary left, WarehouseSummary right) =>
          left.name.toLowerCase().compareTo(right.name.toLowerCase()),
    );
    return cached;
  }

  Future<List<TransferSourceItem>> fetchTransferSourceItems({
    required String accountId,
    required String warehouseId,
    String? search,
  }) async {
    if (!await _isCurrentAccountCacheOwner(accountId)) {
      return const <TransferSourceItem>[];
    }

    final joinedQuery = _database.select(_database.productVariants).join(<Join>[
      leftOuterJoin(
        _database.products,
        _database.products.id.equalsExp(_database.productVariants.productId),
      ),
    ]);
    joinedQuery.where(_database.productVariants.isActive.equals(true));

    final List<TypedResult> rows = await joinedQuery.get();
    final String normalizedSearch = search?.trim().toLowerCase() ?? '';
    final List<TransferSourceItem> items = <TransferSourceItem>[];

    for (final TypedResult row in rows) {
      final db.ProductVariant variant = row.readTable(_database.productVariants);
      final db.Product? product = row.readTableOrNull(_database.products);
      final int onHand = await _bulkAndPickQuantity(
        warehouseId: warehouseId,
        productVariantId: variant.id,
      );
      final int reserved = await _reservedApprovedTransfers(
        transferId: '',
        fromWarehouseId: warehouseId,
        productVariantId: variant.id,
      );
      final int available = TransferDomainRules.computeAvailableToTransfer(
        onHandInBulkAndPick: onHand,
        reservedForTransfer: reserved,
      );
      if (available <= 0) {
        continue;
      }

      final String itemName = product?.productName.trim().isNotEmpty == true
          ? product!.productName
          : variant.sku;
      final String searchIndex =
          '${variant.sku} $itemName ${variant.color} ${variant.size}'
              .toLowerCase();
      if (normalizedSearch.isNotEmpty &&
          !searchIndex.contains(normalizedSearch)) {
        continue;
      }

      items.add(
        TransferSourceItem(
          productVariantId: variant.id,
          sku: variant.sku,
          itemName: itemName,
          uom: variant.unit,
          availableToTransfer: available,
          onHandInBulkAndPick: onHand,
          reservedForTransfer: reserved,
        ),
      );
    }

    items.sort((TransferSourceItem left, TransferSourceItem right) {
      final int bySku = left.sku.toLowerCase().compareTo(
        right.sku.toLowerCase(),
      );
      if (bySku != 0) {
        return bySku;
      }
      return left.itemName.toLowerCase().compareTo(right.itemName.toLowerCase());
    });
    return items;
  }

  Future<TransferRequestListSnapshot> fetchTransfers({
    required String accountId,
    required String warehouseId,
    String? status,
    String? search,
    String? fromWarehouseId,
    String? toWarehouseId,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    if (!await _isCurrentAccountCacheOwner(accountId)) {
      return const TransferRequestListSnapshot(
        records: <TransferRequestSummary>[],
        hasCachedSnapshot: false,
      );
    }

    final SimpleSelectStatement<
      db.$CachedTransferRequestsTable,
      db.CachedTransferRequest
    >
    query = _database.select(_database.cachedTransferRequests)
      ..where(
        (db.$CachedTransferRequestsTable table) =>
            table.fromWarehouseId.equals(warehouseId) |
            table.toWarehouseId.equals(warehouseId),
      )
      ..orderBy(<OrderingTerm Function(db.$CachedTransferRequestsTable)>[
        (db.$CachedTransferRequestsTable table) =>
            OrderingTerm.desc(table.createdAt),
      ]);

    final String normalizedStatus = status?.trim() ?? '';
    if (normalizedStatus.isNotEmpty) {
      query.where(
        (db.$CachedTransferRequestsTable table) =>
            table.status.equals(normalizedStatus),
      );
    }

    final String normalizedSearch = search?.trim().toLowerCase() ?? '';
    if (normalizedSearch.isNotEmpty) {
      query.where(
        (db.$CachedTransferRequestsTable table) =>
            table.requestCode.lower().contains(normalizedSearch),
      );
    }

    final String normalizedFromWarehouseId = fromWarehouseId?.trim() ?? '';
    if (normalizedFromWarehouseId.isNotEmpty) {
      query.where(
        (db.$CachedTransferRequestsTable table) =>
            table.fromWarehouseId.equals(normalizedFromWarehouseId),
      );
    }

    final String normalizedToWarehouseId = toWarehouseId?.trim() ?? '';
    if (normalizedToWarehouseId.isNotEmpty) {
      query.where(
        (db.$CachedTransferRequestsTable table) =>
            table.toWarehouseId.equals(normalizedToWarehouseId),
      );
    }

    if (dateFrom != null) {
      query.where(
        (db.$CachedTransferRequestsTable table) =>
            table.createdAt.isBiggerOrEqualValue(dateFrom),
      );
    }

    if (dateTo != null) {
      query.where(
        (db.$CachedTransferRequestsTable table) =>
            table.createdAt.isSmallerOrEqualValue(dateTo),
      );
    }

    final List<db.CachedTransferRequest> rows = await query.get();
    return TransferRequestListSnapshot(
      records: rows.map(_mapSummary).toList(growable: false),
      hasCachedSnapshot:
          rows.isNotEmpty ||
          await _hasCheckpoint(
            accountId: accountId,
            warehouseId: warehouseId,
            checkpointKey: _transferListCheckpointKey,
          ),
    );
  }

  Future<void> replaceTransfers({
    required String? accountId,
    required String warehouseId,
    required List<TransferRequestSummary> transfers,
  }) async {
    await _prepareCacheOwner(accountId: accountId);
    await _database.transaction(() async {
      final List<db.TransferIdMapping> mappings = await (_database.select(
        _database.transferIdMappings,
      )).get();
      final Map<String, String> localIdByServerId = <String, String>{
        for (final db.TransferIdMapping mapping in mappings)
          mapping.serverTransferId: mapping.localTransferId,
      };
      final Set<String> incomingLocalIds = transfers
          .map(
            (TransferRequestSummary item) =>
                localIdByServerId[item.id] ?? item.id,
          )
          .toSet();

      final List<db.CachedTransferRequest> scopedExisting =
          await (_database.select(_database.cachedTransferRequests)..where(
                (db.$CachedTransferRequestsTable table) =>
                    table.fromWarehouseId.equals(warehouseId) |
                    table.toWarehouseId.equals(warehouseId),
              ))
              .get();
      final List<String> idsToDelete = scopedExisting
          .where(
            (db.CachedTransferRequest row) =>
                !incomingLocalIds.contains(row.id) &&
                row.isSynced &&
                (row.serverId?.isNotEmpty ?? false),
          )
          .map((db.CachedTransferRequest row) => row.id)
          .toList(growable: false);
      if (idsToDelete.isNotEmpty) {
        await (_database.delete(_database.cachedTransferRequestItems)..where(
              (db.$CachedTransferRequestItemsTable table) =>
                  table.transferRequestId.isIn(idsToDelete),
            ))
            .go();
        await (_database.delete(_database.cachedTransferRequestEvents)..where(
              (db.$CachedTransferRequestEventsTable table) =>
                  table.transferRequestId.isIn(idsToDelete),
            ))
            .go();
        await (_database.delete(_database.cachedTransferRequests)..where(
              (db.$CachedTransferRequestsTable table) =>
                  table.id.isIn(idsToDelete),
            ))
            .go();
      }

      for (final TransferRequestSummary item in transfers) {
        final String localId = localIdByServerId[item.id] ?? item.id;
        final db.CachedTransferRequest? existing =
            await (_database.select(_database.cachedTransferRequests)..where(
                  (db.$CachedTransferRequestsTable table) =>
                      table.id.equals(localId),
                ))
                .getSingleOrNull();
        await _database
            .into(_database.cachedTransferRequests)
            .insertOnConflictUpdate(
              db.CachedTransferRequestsCompanion.insert(
                id: localId,
                serverId: Value(item.id),
                requestCode: item.requestCode,
                fromWarehouseId: item.fromWarehouseId,
                toWarehouseId: item.toWarehouseId,
                fromWarehouseName: item.fromWarehouseName,
                toWarehouseName: item.toWarehouseName,
                status: Value(item.status),
                isSynced: const Value(true),
                syncError: const Value(null),
                createdAt: Value(existing?.createdAt ?? item.createdAt),
                updatedAt: Value(item.updatedAt),
                detailCachedAt: Value(existing?.detailCachedAt),
              ),
            );
      }

      await _saveCheckpoint(
        accountId: accountId,
        warehouseId: warehouseId,
        checkpointKey: _transferListCheckpointKey,
      );
    });
  }

  Future<TransferRequestDetailSnapshot> fetchTransferDetail({
    required String? accountId,
    required String transferId,
  }) async {
    final String normalizedAccountId = accountId?.trim() ?? '';
    if (!await _isCurrentAccountCacheOwner(normalizedAccountId)) {
      return const TransferRequestDetailSnapshot(
        detail: null,
        hasCachedSnapshot: false,
      );
    }

    final db.CachedTransferRequest? row =
        await (_database.select(_database.cachedTransferRequests)..where(
              (db.$CachedTransferRequestsTable table) =>
                  table.id.equals(transferId),
            ))
            .getSingleOrNull();
    if (row == null || row.detailCachedAt == null) {
      return const TransferRequestDetailSnapshot(
        detail: null,
        hasCachedSnapshot: false,
      );
    }

    final List<db.CachedTransferRequestItem> itemRows =
        await (_database.select(_database.cachedTransferRequestItems)
              ..where(
                (db.$CachedTransferRequestItemsTable table) =>
                    table.transferRequestId.equals(transferId),
              )
              ..orderBy(
                <OrderingTerm Function(db.$CachedTransferRequestItemsTable)>[
                  (db.$CachedTransferRequestItemsTable table) =>
                      OrderingTerm.asc(table.sku),
                ],
              ))
            .get();

    final List<db.CachedTransferRequestEvent> eventRows =
        await (_database.select(_database.cachedTransferRequestEvents)
              ..where(
                (db.$CachedTransferRequestEventsTable table) =>
                    table.transferRequestId.equals(transferId),
              )
              ..orderBy(
                <OrderingTerm Function(db.$CachedTransferRequestEventsTable)>[
                  (db.$CachedTransferRequestEventsTable table) =>
                      OrderingTerm.desc(table.createdAt),
                ],
              ))
            .get();

    return TransferRequestDetailSnapshot(
      detail: TransferRequestDetail(
        id: row.id,
        requestCode: row.requestCode,
        fromWarehouseId: row.fromWarehouseId,
        toWarehouseId: row.toWarehouseId,
        fromWarehouseName: row.fromWarehouseName,
        toWarehouseName: row.toWarehouseName,
        status: row.status,
        notes: row.notes,
        items: itemRows.map(_mapItem).toList(growable: false),
        events: eventRows.map(_mapEvent).toList(growable: false),
      ),
      hasCachedSnapshot: true,
    );
  }

  Future<void> replaceTransferDetail({
    required String? accountId,
    required TransferRequestDetail detail,
  }) async {
    await _prepareCacheOwner(accountId: accountId);
    final DateTime now = DateTime.now();
    final db.CachedTransferRequest? existing =
        await (_database.select(_database.cachedTransferRequests)..where(
              (db.$CachedTransferRequestsTable table) =>
                  table.id.equals(detail.id),
            ))
            .getSingleOrNull();

    await _database.transaction(() async {
      await _database
          .into(_database.cachedTransferRequests)
          .insertOnConflictUpdate(
            db.CachedTransferRequestsCompanion.insert(
              id: detail.id,
              serverId: Value(detail.id),
              requestCode: detail.requestCode,
              fromWarehouseId: detail.fromWarehouseId,
              toWarehouseId: detail.toWarehouseId,
              fromWarehouseName: detail.fromWarehouseName,
              toWarehouseName: detail.toWarehouseName,
              status: Value(detail.status),
              notes: Value(detail.notes),
              isSynced: const Value(true),
              syncError: const Value(null),
              createdAt: Value(existing?.createdAt ?? now),
              updatedAt: Value(existing?.updatedAt ?? now),
              detailCachedAt: Value(now),
            ),
          );

      await (_database.delete(_database.cachedTransferRequestItems)..where(
            (db.$CachedTransferRequestItemsTable table) =>
                table.transferRequestId.equals(detail.id),
          ))
          .go();
      await (_database.delete(_database.cachedTransferRequestEvents)..where(
            (db.$CachedTransferRequestEventsTable table) =>
                table.transferRequestId.equals(detail.id),
          ))
          .go();

      if (detail.items.isNotEmpty) {
        await _database.batch((Batch batch) {
          batch.insertAll(
            _database.cachedTransferRequestItems,
            detail.items
                .map(
                  (TransferRequestItem item) =>
                      db.CachedTransferRequestItemsCompanion.insert(
                        id: item.id,
                        serverId: Value(item.id),
                        transferRequestId: detail.id,
                        productVariantId: item.productVariantId,
                        sku: item.sku,
                        itemName: item.itemName,
                        uom: Value(item.uom),
                        qtyRequested: Value(item.qtyRequested),
                        qtyApproved: Value(item.qtyApproved),
                        qtyDispatched: Value(item.qtyDispatched),
                        qtyReceived: Value(item.qtyReceived),
                        onHandInBulkAndPick: Value(item.onHandInBulkAndPick),
                        reservedForTransfer: Value(item.reservedForTransfer),
                      ),
                )
                .toList(growable: false),
          );
        });
      }

      if (detail.events.isNotEmpty) {
        await _database.batch((Batch batch) {
          batch.insertAll(
            _database.cachedTransferRequestEvents,
            detail.events
                .map(
                  (TransferRequestEvent event) =>
                      db.CachedTransferRequestEventsCompanion.insert(
                        id: event.id,
                        serverId: Value(event.id),
                        transferRequestId: detail.id,
                        eventType: event.eventType,
                        eventTitle: event.eventTitle,
                        eventDetail: Value(event.eventDetail),
                        actorName: Value(event.actorName),
                        createdAt: Value(event.createdAt),
                      ),
                )
                .toList(growable: false),
          );
        });
      }
    });
  }

  Future<String> saveTransferOffline({
    required String? accountId,
    required String actorUserId,
    required String actorName,
    required String fromWarehouseId,
    required String toWarehouseId,
    required String? transferId,
    required String? notes,
    required List<TransferRequestItem> items,
  }) async {
    await _prepareCacheOwner(accountId: accountId);
    final String normalizedAccountId = accountId?.trim() ?? '';
    final String normalizedFromWarehouseId = fromWarehouseId.trim();
    final String normalizedToWarehouseId = toWarehouseId.trim();
    if (normalizedFromWarehouseId.isEmpty || normalizedToWarehouseId.isEmpty) {
      throw const FormatException(
        'Source and destination warehouses are required.',
      );
    }
    if (normalizedFromWarehouseId == normalizedToWarehouseId) {
      throw const FormatException(
        'Source and destination warehouses must be different.',
      );
    }

    final String localTransferId = transferId?.trim().isNotEmpty == true
        ? transferId!.trim()
        : _localId('tr');
    final bool isCreate = transferId == null || transferId.trim().isEmpty;
    final DateTime now = DateTime.now();
    final db.CachedTransferRequest? existing =
        await (_database.select(_database.cachedTransferRequests)..where(
              (db.$CachedTransferRequestsTable table) =>
                  table.id.equals(localTransferId),
            ))
            .getSingleOrNull();
    if (!isCreate && existing == null) {
      throw const FormatException('Transfer request not found.');
    }
    if (existing != null && existing.status != 'open') {
      throw const FormatException('Only open transfer requests can be edited.');
    }

    final String requestCode =
        existing?.requestCode ?? 'TR-OFFLINE-${now.millisecondsSinceEpoch}';
    final String normalizedNotes = notes?.trim() ?? '';
    final String fromWarehouseName = await _warehouseNameForId(
      normalizedFromWarehouseId,
    );
    final String toWarehouseName = await _warehouseNameForId(
      normalizedToWarehouseId,
    );
    final List<TransferRequestItem> normalizedItems = await _withAvailability(
      transferId: localTransferId,
      fromWarehouseId: normalizedFromWarehouseId,
      items: items
          .map(
            (TransferRequestItem item) => TransferRequestItem(
              id: item.id.trim().isNotEmpty ? item.id : _localId('tri'),
              productVariantId: item.productVariantId,
              sku: item.sku,
              itemName: item.itemName,
              uom: item.uom,
              qtyRequested: max(0, item.qtyRequested),
              qtyApproved: 0,
              qtyDispatched: 0,
              qtyReceived: 0,
              onHandInBulkAndPick: item.onHandInBulkAndPick,
              reservedForTransfer: item.reservedForTransfer,
            ),
          )
          .toList(growable: false),
    );
    final TransferRequestDetail detail = TransferRequestDetail(
      id: localTransferId,
      requestCode: requestCode,
      fromWarehouseId: normalizedFromWarehouseId,
      toWarehouseId: normalizedToWarehouseId,
      fromWarehouseName: fromWarehouseName,
      toWarehouseName: toWarehouseName,
      status: 'open',
      notes: normalizedNotes.isEmpty ? null : normalizedNotes,
      items: normalizedItems,
      events: <TransferRequestEvent>[
        if (!isCreate && existing != null)
          ...?((await fetchTransferDetail(
            accountId: normalizedAccountId,
            transferId: localTransferId,
          )).detail?.events),
        TransferRequestEvent(
          id: _localId('tre'),
          eventType: isCreate ? 'created' : 'updated',
          eventTitle: isCreate
              ? 'Transfer request created'
              : 'Transfer updated',
          eventDetail: isCreate
              ? 'Created offline and queued for sync.'
              : 'Updated offline and queued for sync.',
          actorName: actorName,
          createdAt: now,
        ),
      ],
    );

    await _database.transaction(() async {
      await _upsertTransferDetail(
        detail: detail,
        existing: existing,
        serverId: existing?.serverId,
        isSynced: false,
        syncError: null,
      );
      await _enqueueTransferAction(
        accountId: normalizedAccountId,
        warehouseId: normalizedFromWarehouseId,
        transferLocalId: localTransferId,
        action: isCreate
            ? TransferSyncAction.create
            : TransferSyncAction.update,
        payload: <String, dynamic>{'notes': detail.notes},
        now: now,
      );
    });

    return localTransferId;
  }

  Future<void> approveTransferOffline({
    required String accountId,
    required String actorName,
    required String transferId,
    required Map<String, int> approvedByItemId,
  }) async {
    final _LoadedTransferSnapshot snapshot = await _loadTransferSnapshot(
      transferId,
    );
    if (snapshot.request.status != 'open') {
      throw const FormatException(
        'Only open transfer requests can be approved.',
      );
    }

    final DateTime now = DateTime.now();
    final List<TransferRequestItem> nextItems = <TransferRequestItem>[];
    for (final db.CachedTransferRequestItem row in snapshot.items) {
      final int approvedQty = approvedByItemId[row.id] ?? row.qtyApproved;
      TransferDomainRules.validateApprovedQuantity(
        requestedQty: row.qtyRequested,
        availableToTransfer: await _availableToPromise(
          transferId: transferId,
          fromWarehouseId: snapshot.request.fromWarehouseId,
          productVariantId: row.productVariantId,
        ),
        approvedQty: approvedQty,
      );
      nextItems.add(
        TransferRequestItem(
          id: row.id,
          productVariantId: row.productVariantId,
          sku: row.sku,
          itemName: row.itemName,
          uom: row.uom,
          qtyRequested: row.qtyRequested,
          qtyApproved: approvedQty,
          qtyDispatched: row.qtyDispatched,
          qtyReceived: row.qtyReceived,
          onHandInBulkAndPick: row.onHandInBulkAndPick,
          reservedForTransfer: row.reservedForTransfer,
        ),
      );
    }

    final TransferRequestDetail detail = TransferRequestDetail(
      id: snapshot.request.id,
      requestCode: snapshot.request.requestCode,
      fromWarehouseId: snapshot.request.fromWarehouseId,
      toWarehouseId: snapshot.request.toWarehouseId,
      fromWarehouseName: snapshot.request.fromWarehouseName,
      toWarehouseName: snapshot.request.toWarehouseName,
      status: 'approved',
      notes: snapshot.request.notes,
      items: await _withAvailability(
        transferId: transferId,
        fromWarehouseId: snapshot.request.fromWarehouseId,
        items: nextItems,
      ),
      events: <TransferRequestEvent>[
        ...snapshot.events.map(_mapEvent),
        TransferRequestEvent(
          id: _localId('tre'),
          eventType: 'approved',
          eventTitle: 'Transfer approved',
          eventDetail: 'Approved offline and queued for sync.',
          actorName: actorName,
          createdAt: now,
        ),
      ],
    );

    await _database.transaction(() async {
      await _upsertTransferDetail(
        detail: detail,
        existing: snapshot.request,
        serverId: snapshot.request.serverId,
        isSynced: false,
        syncError: null,
      );
      await _enqueueTransferAction(
        accountId: accountId,
        warehouseId: snapshot.request.fromWarehouseId,
        transferLocalId: transferId,
        action: TransferSyncAction.approve,
        payload: <String, dynamic>{'approvedByItemId': approvedByItemId},
        now: now,
      );
    });
  }

  Future<void> transitionTransferOffline({
    required String accountId,
    required String actorName,
    required String transferId,
    required String toStatus,
    String? cancellationNote,
  }) async {
    final _LoadedTransferSnapshot snapshot = await _loadTransferSnapshot(
      transferId,
    );
    final TransferStatus fromStatus = _statusFromValue(snapshot.request.status);
    final TransferStatus targetStatus = _statusFromValue(toStatus);
    if (!TransferDomainRules.canTransition(fromStatus, targetStatus)) {
      throw FormatException(
        'Invalid transition from ${snapshot.request.status} to $toStatus.',
      );
    }
    if (targetStatus == TransferStatus.cancelled) {
      TransferDomainRules.validateCancelNote(cancellationNote ?? '');
    }

    final DateTime now = DateTime.now();
    final List<TransferRequestItem> nextItems = <TransferRequestItem>[];
    final List<InventoryTransferMovementRecord> movementRecords =
        <InventoryTransferMovementRecord>[];
    for (final db.CachedTransferRequestItem row in snapshot.items) {
      int qtyDispatched = row.qtyDispatched;
      int qtyReceived = row.qtyReceived;
      if (targetStatus == TransferStatus.inTransit) {
        qtyDispatched = TransferDomainRules.dispatchedQtyOnTransit(
          row.qtyApproved,
        );
        movementRecords.add(
          InventoryTransferMovementRecord(
            id: _localId('tm'),
            transferRequestId: transferId,
            movementType: 'transfer_out',
            warehouseName: snapshot.request.fromWarehouseName,
            sku: row.sku,
            itemName: row.itemName,
            quantity: qtyDispatched,
            movedAt: now,
          ),
        );
      } else if (targetStatus == TransferStatus.received) {
        qtyReceived = TransferDomainRules.receivedQty(
          dispatchedQty: row.qtyDispatched,
          approvedQty: row.qtyApproved,
        );
        movementRecords.add(
          InventoryTransferMovementRecord(
            id: _localId('tm'),
            transferRequestId: transferId,
            movementType: 'transfer_in',
            warehouseName: snapshot.request.toWarehouseName,
            sku: row.sku,
            itemName: row.itemName,
            quantity: qtyReceived,
            movedAt: now,
          ),
        );
      }
      nextItems.add(
        TransferRequestItem(
          id: row.id,
          productVariantId: row.productVariantId,
          sku: row.sku,
          itemName: row.itemName,
          uom: row.uom,
          qtyRequested: row.qtyRequested,
          qtyApproved: row.qtyApproved,
          qtyDispatched: qtyDispatched,
          qtyReceived: qtyReceived,
          onHandInBulkAndPick: row.onHandInBulkAndPick,
          reservedForTransfer: row.reservedForTransfer,
        ),
      );
    }

    final String? nextNotes = targetStatus == TransferStatus.cancelled
        ? _appendCancellationNote(snapshot.request.notes, cancellationNote!)
        : snapshot.request.notes;
    final String eventType = switch (targetStatus) {
      TransferStatus.inTransit => 'in_transit',
      TransferStatus.delivered => 'delivered',
      TransferStatus.received => 'received',
      TransferStatus.cancelled => 'cancelled',
      _ => toStatus,
    };
    final String eventTitle = switch (targetStatus) {
      TransferStatus.inTransit => 'Transfer dispatched',
      TransferStatus.delivered => 'Transfer delivered',
      TransferStatus.received => 'Transfer received',
      TransferStatus.cancelled => 'Transfer cancelled',
      _ => toStatus,
    };

    final TransferRequestDetail detail = TransferRequestDetail(
      id: snapshot.request.id,
      requestCode: snapshot.request.requestCode,
      fromWarehouseId: snapshot.request.fromWarehouseId,
      toWarehouseId: snapshot.request.toWarehouseId,
      fromWarehouseName: snapshot.request.fromWarehouseName,
      toWarehouseName: snapshot.request.toWarehouseName,
      status: toStatus,
      notes: nextNotes,
      items: await _withAvailability(
        transferId: transferId,
        fromWarehouseId: snapshot.request.fromWarehouseId,
        items: nextItems,
      ),
      events: <TransferRequestEvent>[
        ...snapshot.events.map(_mapEvent),
        TransferRequestEvent(
          id: _localId('tre'),
          eventType: eventType,
          eventTitle: eventTitle,
          eventDetail: 'Updated offline and queued for sync.',
          actorName: actorName,
          createdAt: now,
        ),
      ],
    );

    await _database.transaction(() async {
      await _upsertTransferDetail(
        detail: detail,
        existing: snapshot.request,
        serverId: snapshot.request.serverId,
        isSynced: false,
        syncError: null,
      );
      for (final InventoryTransferMovementRecord record in movementRecords) {
        await _database
            .into(_database.cachedInventoryTransferMovements)
            .insertOnConflictUpdate(
              db.CachedInventoryTransferMovementsCompanion.insert(
                id: record.id,
                transferRequestId: transferId,
                warehouseId: targetStatus == TransferStatus.received
                    ? snapshot.request.toWarehouseId
                    : snapshot.request.fromWarehouseId,
                warehouseName: record.warehouseName,
                movementType: record.movementType,
                movedAt: Value(record.movedAt),
                sku: record.sku,
                itemName: record.itemName,
                quantity: Value(record.quantity),
              ),
            );
      }
      await _enqueueTransferAction(
        accountId: accountId,
        warehouseId: snapshot.request.fromWarehouseId,
        transferLocalId: transferId,
        action: switch (targetStatus) {
          TransferStatus.inTransit => TransferSyncAction.dispatch,
          TransferStatus.delivered => TransferSyncAction.deliver,
          TransferStatus.received => TransferSyncAction.receive,
          TransferStatus.cancelled => TransferSyncAction.cancel,
          _ => TransferSyncAction.update,
        },
        payload: <String, dynamic>{
          if (cancellationNote != null) 'cancellationNote': cancellationNote,
          'toStatus': toStatus,
        },
        now: now,
      );
    });
  }

  Future<List<TransferSyncQueueEntry>> loadPendingSyncQueue({
    required String warehouseId,
  }) async {
    final List<db.TransferSyncQueueData> rows = await _database
        .loadPendingTransferSyncQueue(warehouseId: warehouseId);
    return rows
        .map(
          (db.TransferSyncQueueData row) => TransferSyncQueueEntry(
            opId: row.opId,
            accountId: row.accountId,
            warehouseId: row.warehouseId,
            transferLocalId: row.transferLocalId,
            action: TransferSyncAction.fromValue(row.actionType),
            payloadJson: row.payloadJson,
            status: row.status,
            retryCount: row.retryCount,
            createdAt: row.createdAt,
            updatedAt: row.updatedAt,
            errorMessage: row.errorMessage,
            syncedAt: row.syncedAt,
          ),
        )
        .toList(growable: false);
  }

  Future<int> countPendingSyncQueue({required String warehouseId}) async {
    return (await loadPendingSyncQueue(warehouseId: warehouseId)).length;
  }

  Future<void> markSyncQueueEntrySyncing(String opId) {
    final DateTime now = DateTime.now();
    return (_database.update(
          _database.transferSyncQueue,
        )..where((db.$TransferSyncQueueTable table) => table.opId.equals(opId)))
        .write(
          db.TransferSyncQueueCompanion(
            status: const Value('syncing'),
            errorMessage: const Value(null),
            updatedAt: Value(now),
          ),
        );
  }

  Future<void> markSyncQueueEntrySynced(String opId) {
    final DateTime now = DateTime.now();
    return (_database.update(
          _database.transferSyncQueue,
        )..where((db.$TransferSyncQueueTable table) => table.opId.equals(opId)))
        .write(
          db.TransferSyncQueueCompanion(
            status: const Value('synced'),
            errorMessage: const Value(null),
            syncedAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  Future<void> markSyncQueueEntryFailed(String opId, String errorMessage) {
    final DateTime now = DateTime.now();
    return _database.transaction(() async {
      final db.TransferSyncQueueData? current =
          await (_database.select(_database.transferSyncQueue)..where(
                (db.$TransferSyncQueueTable table) => table.opId.equals(opId),
              ))
              .getSingleOrNull();
      await (_database.update(_database.transferSyncQueue)..where(
            (db.$TransferSyncQueueTable table) => table.opId.equals(opId),
          ))
          .write(
            db.TransferSyncQueueCompanion(
              status: const Value('failed'),
              errorMessage: Value(errorMessage),
              retryCount: Value((current?.retryCount ?? 0) + 1),
              updatedAt: Value(now),
            ),
          );
    });
  }

  Future<TransferIdMapping?> findIdMappingByLocalId(
    String localTransferId,
  ) async {
    final db.TransferIdMapping? row =
        await (_database.select(_database.transferIdMappings)..where(
              (db.$TransferIdMappingsTable table) =>
                  table.localTransferId.equals(localTransferId),
            ))
            .getSingleOrNull();
    if (row == null) {
      return null;
    }
    return TransferIdMapping(
      localTransferId: row.localTransferId,
      serverTransferId: row.serverTransferId,
      requestCode: row.requestCode,
      syncedAt: row.syncedAt,
    );
  }

  Future<void> saveIdMapping({
    required String localTransferId,
    required String serverTransferId,
    required String requestCode,
  }) async {
    final DateTime now = DateTime.now();
    await _database.transaction(() async {
      await _database
          .into(_database.transferIdMappings)
          .insertOnConflictUpdate(
            db.TransferIdMappingsCompanion.insert(
              localTransferId: localTransferId,
              serverTransferId: serverTransferId,
              requestCode: requestCode,
              syncedAt: now,
            ),
          );
      await (_database.update(_database.cachedTransferRequests)..where(
            (db.$CachedTransferRequestsTable table) =>
                table.id.equals(localTransferId),
          ))
          .write(
            db.CachedTransferRequestsCompanion(
              serverId: Value(serverTransferId),
              isSynced: const Value(true),
              syncError: const Value(null),
              updatedAt: Value(now),
            ),
          );
    });
  }

  Future<String?> resolveServerId(String transferId) async {
    final TransferIdMapping? mapping = await findIdMappingByLocalId(transferId);
    if (mapping != null) {
      return mapping.serverTransferId;
    }
    final db.CachedTransferRequest? row =
        await (_database.select(_database.cachedTransferRequests)..where(
              (db.$CachedTransferRequestsTable table) =>
                  table.id.equals(transferId),
            ))
            .getSingleOrNull();
    return row?.serverId;
  }

  Future<void> replaceTransferDetailFromRemote({
    required String? accountId,
    required TransferRequestDetail detail,
    String? preferredLocalId,
  }) async {
    await _prepareCacheOwner(accountId: accountId);
    final String localTransferId = preferredLocalId?.trim().isNotEmpty == true
        ? preferredLocalId!.trim()
        : detail.id;
    final _LoadedTransferSnapshot? existing = await _tryLoadTransferSnapshot(
      localTransferId,
    );
    final Map<String, db.CachedTransferRequestItem> existingItemByVariantId =
        <String, db.CachedTransferRequestItem>{
          for (final db.CachedTransferRequestItem row
              in existing?.items ?? <db.CachedTransferRequestItem>[])
            row.productVariantId: row,
        };
    await _database.transaction(() async {
      await _upsertTransferDetail(
        detail: TransferRequestDetail(
          id: localTransferId,
          requestCode: detail.requestCode,
          fromWarehouseId: detail.fromWarehouseId,
          toWarehouseId: detail.toWarehouseId,
          fromWarehouseName: detail.fromWarehouseName,
          toWarehouseName: detail.toWarehouseName,
          status: detail.status,
          notes: detail.notes,
          items: detail.items
              .map(
                (TransferRequestItem item) => TransferRequestItem(
                  id:
                      existingItemByVariantId[item.productVariantId]?.id ??
                      item.id,
                  productVariantId: item.productVariantId,
                  sku: item.sku,
                  itemName: item.itemName,
                  uom: item.uom,
                  qtyRequested: item.qtyRequested,
                  qtyApproved: item.qtyApproved,
                  qtyDispatched: item.qtyDispatched,
                  qtyReceived: item.qtyReceived,
                  onHandInBulkAndPick: item.onHandInBulkAndPick,
                  reservedForTransfer: item.reservedForTransfer,
                ),
              )
              .toList(growable: false),
          events: detail.events,
        ),
        existing: existing?.request,
        serverId: detail.id,
        isSynced: true,
        syncError: null,
        serverItemIdByLocalItemId: <String, String>{
          for (final TransferRequestItem item in detail.items)
            (existingItemByVariantId[item.productVariantId]?.id ?? item.id):
                item.id,
        },
        serverEventIdByLocalEventId: <String, String>{
          for (final TransferRequestEvent event in detail.events)
            event.id: event.id,
        },
      );
      await _database
          .into(_database.transferIdMappings)
          .insertOnConflictUpdate(
            db.TransferIdMappingsCompanion.insert(
              localTransferId: localTransferId,
              serverTransferId: detail.id,
              requestCode: detail.requestCode,
              syncedAt: DateTime.now(),
            ),
          );
    });
  }

  Future<void> markTransferSyncError({
    required String transferId,
    required String errorMessage,
  }) {
    return (_database.update(_database.cachedTransferRequests)..where(
          (db.$CachedTransferRequestsTable table) =>
              table.id.equals(transferId),
        ))
        .write(
          db.CachedTransferRequestsCompanion(
            isSynced: const Value(false),
            syncError: Value(errorMessage),
          ),
        );
  }

  Future<InventoryTransferMovementSnapshot> fetchTransferMovements({
    required String accountId,
    required String warehouseId,
    String? movementType,
  }) async {
    if (!await _isCurrentAccountCacheOwner(accountId)) {
      return const InventoryTransferMovementSnapshot(
        records: <InventoryTransferMovementRecord>[],
        hasCachedSnapshot: false,
      );
    }

    final String normalizedMovementType = movementType?.trim() ?? '';
    final SimpleSelectStatement<
      db.$CachedInventoryTransferMovementsTable,
      db.CachedInventoryTransferMovement
    >
    query = _database.select(_database.cachedInventoryTransferMovements)
      ..where(
        (db.$CachedInventoryTransferMovementsTable table) =>
            table.warehouseId.equals(warehouseId),
      )
      ..orderBy(
        <OrderingTerm Function(db.$CachedInventoryTransferMovementsTable)>[
          (db.$CachedInventoryTransferMovementsTable table) =>
              OrderingTerm.desc(table.movedAt),
        ],
      );

    if (normalizedMovementType.isNotEmpty) {
      query.where(
        (db.$CachedInventoryTransferMovementsTable table) =>
            table.movementType.equals(normalizedMovementType),
      );
    }

    final List<db.CachedInventoryTransferMovement> rows = await query.get();
    final bool hasAnyMovementSnapshot =
        await _hasCheckpoint(
          accountId: accountId,
          warehouseId: warehouseId,
          checkpointKey: _movementCheckpointKeyFor(null),
        ) ||
        await _hasCheckpoint(
          accountId: accountId,
          warehouseId: warehouseId,
          checkpointKey: _movementCheckpointKeyFor(normalizedMovementType),
        );
    return InventoryTransferMovementSnapshot(
      records: rows.map(_mapMovement).toList(growable: false),
      hasCachedSnapshot: rows.isNotEmpty || hasAnyMovementSnapshot,
    );
  }

  Future<void> replaceTransferMovements({
    required String? accountId,
    required String warehouseId,
    required String? movementType,
    required List<InventoryTransferMovementRecord> records,
  }) async {
    await _prepareCacheOwner(accountId: accountId);
    final String normalizedMovementType = movementType?.trim() ?? '';
    await _database.transaction(() async {
      final deleteStatement =
          _database.delete(_database.cachedInventoryTransferMovements)..where(
            (db.$CachedInventoryTransferMovementsTable table) =>
                table.warehouseId.equals(warehouseId),
          );
      if (normalizedMovementType.isNotEmpty) {
        deleteStatement.where(
          (db.$CachedInventoryTransferMovementsTable table) =>
              table.movementType.equals(normalizedMovementType),
        );
      }
      await deleteStatement.go();

      if (records.isNotEmpty) {
        await _database.batch((Batch batch) {
          batch.insertAll(
            _database.cachedInventoryTransferMovements,
            records
                .map(
                  (InventoryTransferMovementRecord record) =>
                      db.CachedInventoryTransferMovementsCompanion.insert(
                        id: record.id,
                        serverId: Value(record.id),
                        transferRequestId: record.transferRequestId,
                        warehouseId: warehouseId,
                        warehouseName: record.warehouseName,
                        movementType: record.movementType,
                        movedAt: Value(record.movedAt),
                        sku: record.sku,
                        itemName: record.itemName,
                        quantity: Value(record.quantity),
                      ),
                )
                .toList(growable: false),
          );
        });
      }

      await _saveCheckpoint(
        accountId: accountId,
        warehouseId: warehouseId,
        checkpointKey: _movementCheckpointKeyFor(normalizedMovementType),
      );
    });
  }

  Future<void> deleteTransferCache({required String transferId}) async {
    await _database.transaction(() async {
      await (_database.delete(_database.cachedTransferRequests)..where(
            (db.$CachedTransferRequestsTable table) =>
                table.id.equals(transferId),
          ))
          .go();
      await (_database.delete(_database.cachedTransferRequestItems)..where(
            (db.$CachedTransferRequestItemsTable table) =>
                table.transferRequestId.equals(transferId),
          ))
          .go();
      await (_database.delete(_database.cachedTransferRequestEvents)..where(
            (db.$CachedTransferRequestEventsTable table) =>
                table.transferRequestId.equals(transferId),
          ))
          .go();
    });
  }

  TransferRequestSummary _mapSummary(db.CachedTransferRequest row) {
    return TransferRequestSummary(
      id: row.id,
      requestCode: row.requestCode,
      fromWarehouseId: row.fromWarehouseId,
      toWarehouseId: row.toWarehouseId,
      fromWarehouseName: row.fromWarehouseName,
      toWarehouseName: row.toWarehouseName,
      status: row.status,
      createdAt: row.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: row.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  TransferRequestItem _mapItem(db.CachedTransferRequestItem row) {
    return TransferRequestItem(
      id: row.id,
      productVariantId: row.productVariantId,
      sku: row.sku,
      itemName: row.itemName,
      uom: row.uom,
      qtyRequested: row.qtyRequested,
      qtyApproved: row.qtyApproved,
      qtyDispatched: row.qtyDispatched,
      qtyReceived: row.qtyReceived,
      onHandInBulkAndPick: row.onHandInBulkAndPick,
      reservedForTransfer: row.reservedForTransfer,
    );
  }

  TransferRequestEvent _mapEvent(db.CachedTransferRequestEvent row) {
    return TransferRequestEvent(
      id: row.id,
      eventType: row.eventType,
      eventTitle: row.eventTitle,
      eventDetail: row.eventDetail,
      actorName: row.actorName,
      createdAt: row.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  InventoryTransferMovementRecord _mapMovement(
    db.CachedInventoryTransferMovement row,
  ) {
    return InventoryTransferMovementRecord(
      id: row.id,
      transferRequestId: row.transferRequestId,
      movementType: row.movementType,
      warehouseName: row.warehouseName,
      sku: row.sku,
      itemName: row.itemName,
      quantity: row.quantity,
      movedAt: row.movedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Future<bool> _hasCheckpoint({
    required String accountId,
    required String warehouseId,
    required String checkpointKey,
  }) async {
    final db.SyncCheckpoint? checkpoint =
        await (_database.select(_database.syncCheckpoints)..where(
              (db.$SyncCheckpointsTable table) =>
                  table.accountId.equals(accountId) &
                  table.warehouseId.equals(warehouseId) &
                  table.checkpointKey.equals(checkpointKey),
            ))
            .getSingleOrNull();
    return checkpoint != null;
  }

  Future<void> _saveCheckpoint({
    required String? accountId,
    required String warehouseId,
    required String checkpointKey,
  }) async {
    final String normalizedAccountId = accountId?.trim() ?? '';
    if (normalizedAccountId.isEmpty) {
      return;
    }
    await _database.saveSyncCheckpoint(
      accountId: normalizedAccountId,
      checkpointKey: checkpointKey,
      warehouseId: warehouseId,
      lastSyncedAt: DateTime.now(),
    );
  }

  Future<bool> _isCurrentAccountCacheOwner(String accountId) async {
    final String normalizedAccountId = accountId.trim();
    if (normalizedAccountId.isEmpty) {
      return false;
    }

    final db.SyncCheckpoint? checkpoint = await _loadOwnerCheckpoint();
    if (checkpoint == null) {
      return false;
    }
    return checkpoint.accountId == normalizedAccountId;
  }

  Future<void> _prepareCacheOwner({required String? accountId}) async {
    final String normalizedAccountId = accountId?.trim() ?? '';
    if (normalizedAccountId.isEmpty) {
      return;
    }

    final db.SyncCheckpoint? ownerCheckpoint = await _loadOwnerCheckpoint();

    if (ownerCheckpoint?.accountId != null &&
        ownerCheckpoint!.accountId != normalizedAccountId) {
      await _clearAllTransferCaches();
    }

    await _database.saveSyncCheckpoint(
      accountId: normalizedAccountId,
      checkpointKey: _transferCacheOwnerCheckpointKey,
      warehouseId: null,
      lastSyncedAt: DateTime.now(),
    );
  }

  Future<void> _clearAllTransferCaches() async {
    await _database.transaction(() async {
      await (_database.delete(_database.syncCheckpoints)..where(
            (db.$SyncCheckpointsTable table) =>
                table.checkpointKey.equals(_transferCacheOwnerCheckpointKey) |
                table.checkpointKey.equals(_transferListCheckpointKey) |
                table.checkpointKey.like('$_transferMovementCheckpointKey%'),
          ))
          .go();
      await _database.delete(_database.transferSyncQueue).go();
      await _database.delete(_database.transferIdMappings).go();
      await _database.delete(_database.cachedTransferRequestItems).go();
      await _database.delete(_database.cachedTransferRequestEvents).go();
      await _database.delete(_database.cachedInventoryTransferMovements).go();
      await _database.delete(_database.cachedTransferRequests).go();
    });
  }

  String _movementCheckpointKeyFor(String? movementType) {
    final String normalized = movementType?.trim() ?? '';
    if (normalized.isEmpty) {
      return _transferMovementCheckpointKey;
    }
    return '$_transferMovementCheckpointKey::$normalized';
  }

  Future<_LoadedTransferSnapshot> _loadTransferSnapshot(
    String transferId,
  ) async {
    final _LoadedTransferSnapshot? snapshot = await _tryLoadTransferSnapshot(
      transferId,
    );
    if (snapshot == null) {
      throw const FormatException('Transfer request not found.');
    }
    return snapshot;
  }

  Future<_LoadedTransferSnapshot?> _tryLoadTransferSnapshot(
    String transferId,
  ) async {
    final db.CachedTransferRequest? request =
        await (_database.select(_database.cachedTransferRequests)..where(
              (db.$CachedTransferRequestsTable table) =>
                  table.id.equals(transferId),
            ))
            .getSingleOrNull();
    if (request == null) {
      return null;
    }
    final List<db.CachedTransferRequestItem> items =
        await (_database.select(_database.cachedTransferRequestItems)..where(
              (db.$CachedTransferRequestItemsTable table) =>
                  table.transferRequestId.equals(transferId),
            ))
            .get();
    final List<db.CachedTransferRequestEvent> events =
        await (_database.select(_database.cachedTransferRequestEvents)..where(
              (db.$CachedTransferRequestEventsTable table) =>
                  table.transferRequestId.equals(transferId),
            ))
            .get();
    return _LoadedTransferSnapshot(
      request: request,
      items: items,
      events: events,
    );
  }

  Future<void> _upsertTransferDetail({
    required TransferRequestDetail detail,
    required db.CachedTransferRequest? existing,
    required String? serverId,
    required bool isSynced,
    required String? syncError,
    Map<String, String>? serverItemIdByLocalItemId,
    Map<String, String>? serverEventIdByLocalEventId,
  }) async {
    final DateTime now = DateTime.now();
    await _database
        .into(_database.cachedTransferRequests)
        .insertOnConflictUpdate(
          db.CachedTransferRequestsCompanion.insert(
            id: detail.id,
            serverId: Value(serverId),
            requestCode: detail.requestCode,
            fromWarehouseId: detail.fromWarehouseId,
            toWarehouseId: detail.toWarehouseId,
            fromWarehouseName: detail.fromWarehouseName,
            toWarehouseName: detail.toWarehouseName,
            status: Value(detail.status),
            notes: Value(detail.notes),
            isSynced: Value(isSynced),
            syncError: Value(syncError),
            createdAt: Value(existing?.createdAt ?? now),
            updatedAt: Value(now),
            detailCachedAt: Value(now),
          ),
        );

    await (_database.delete(_database.cachedTransferRequestItems)..where(
          (db.$CachedTransferRequestItemsTable table) =>
              table.transferRequestId.equals(detail.id),
        ))
        .go();
    await (_database.delete(_database.cachedTransferRequestEvents)..where(
          (db.$CachedTransferRequestEventsTable table) =>
              table.transferRequestId.equals(detail.id),
        ))
        .go();

    if (detail.items.isNotEmpty) {
      await _database.batch((Batch batch) {
        batch.insertAll(
          _database.cachedTransferRequestItems,
          detail.items
              .map(
                (TransferRequestItem item) =>
                    db.CachedTransferRequestItemsCompanion.insert(
                      id: item.id,
                      serverId: Value(
                        serverItemIdByLocalItemId?[item.id] ?? item.id,
                      ),
                      transferRequestId: detail.id,
                      productVariantId: item.productVariantId,
                      sku: item.sku,
                      itemName: item.itemName,
                      uom: Value(item.uom),
                      qtyRequested: Value(item.qtyRequested),
                      qtyApproved: Value(item.qtyApproved),
                      qtyDispatched: Value(item.qtyDispatched),
                      qtyReceived: Value(item.qtyReceived),
                      onHandInBulkAndPick: Value(item.onHandInBulkAndPick),
                      reservedForTransfer: Value(item.reservedForTransfer),
                    ),
              )
              .toList(growable: false),
        );
      });
    }

    if (detail.events.isNotEmpty) {
      await _database.batch((Batch batch) {
        batch.insertAll(
          _database.cachedTransferRequestEvents,
          detail.events
              .map(
                (TransferRequestEvent event) =>
                    db.CachedTransferRequestEventsCompanion.insert(
                      id: event.id,
                      serverId: Value(
                        serverEventIdByLocalEventId?[event.id] ?? event.id,
                      ),
                      transferRequestId: detail.id,
                      eventType: event.eventType,
                      eventTitle: event.eventTitle,
                      eventDetail: Value(event.eventDetail),
                      actorName: Value(event.actorName),
                      createdAt: Value(event.createdAt),
                    ),
              )
              .toList(growable: false),
        );
      });
    }
  }

  Future<void> _enqueueTransferAction({
    required String accountId,
    required String warehouseId,
    required String transferLocalId,
    required TransferSyncAction action,
    required Map<String, dynamic> payload,
    required DateTime now,
  }) {
    final String opId = _localId('tsq');
    return _database
        .into(_database.transferSyncQueue)
        .insert(
          db.TransferSyncQueueCompanion.insert(
            opId: opId,
            accountId: accountId,
            warehouseId: warehouseId,
            transferLocalId: transferLocalId,
            actionType: action.value,
            payloadJson: jsonEncode(<String, dynamic>{
              ...payload,
              'opId': opId,
              'transferLocalId': transferLocalId,
            }),
            status: const Value('pending'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  Future<List<TransferRequestItem>> _withAvailability({
    required String transferId,
    required String fromWarehouseId,
    required List<TransferRequestItem> items,
  }) async {
    final List<TransferRequestItem> hydrated = <TransferRequestItem>[];
    for (final TransferRequestItem item in items) {
      final int onHand = await _bulkAndPickQuantity(
        warehouseId: fromWarehouseId,
        productVariantId: item.productVariantId,
      );
      final int reserved = await _reservedApprovedTransfers(
        transferId: transferId,
        fromWarehouseId: fromWarehouseId,
        productVariantId: item.productVariantId,
      );
      hydrated.add(
        TransferRequestItem(
          id: item.id,
          productVariantId: item.productVariantId,
          sku: item.sku,
          itemName: item.itemName,
          uom: item.uom,
          qtyRequested: item.qtyRequested,
          qtyApproved: item.qtyApproved,
          qtyDispatched: item.qtyDispatched,
          qtyReceived: item.qtyReceived,
          onHandInBulkAndPick: onHand,
          reservedForTransfer: reserved,
        ),
      );
    }
    return hydrated;
  }

  Future<int> _availableToPromise({
    required String transferId,
    required String fromWarehouseId,
    required String productVariantId,
  }) async {
    final int onHand = await _bulkAndPickQuantity(
      warehouseId: fromWarehouseId,
      productVariantId: productVariantId,
    );
    final int reserved = await _reservedApprovedTransfers(
      transferId: transferId,
      fromWarehouseId: fromWarehouseId,
      productVariantId: productVariantId,
    );
    return TransferDomainRules.computeAvailableToTransfer(
      onHandInBulkAndPick: onHand,
      reservedForTransfer: reserved,
    );
  }

  Future<int> _bulkAndPickQuantity({
    required String warehouseId,
    required String productVariantId,
  }) async {
    final List<db.WarehouseStorageZoneGroup> groups =
        await (_database.select(_database.warehouseStorageZoneGroups)..where(
              (db.$WarehouseStorageZoneGroupsTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  (table.zoneType.equals('open_bin') |
                      table.zoneType.equals('bulk_zone') |
                      table.zoneType.equals('pick_zone')),
            ))
            .get();
    if (groups.isEmpty) {
      return 0;
    }
    final Set<String> groupIds = groups
        .map((db.WarehouseStorageZoneGroup row) => row.id)
        .toSet();
    int bulkCount = 0;
    int pickCount = 0;
    final List<db.WarehouseStorageBin> bins =
        await (_database.select(_database.warehouseStorageBins)..where(
              (db.$WarehouseStorageBinsTable table) =>
                  table.groupId.isIn(groupIds),
            ))
            .get();
    final Map<String, String> zoneTypeByGroupId = <String, String>{
      for (final db.WarehouseStorageZoneGroup group in groups)
        group.id: group.zoneType,
    };
    final Set<String> bulkBinIds = bins
        .where(
          (db.WarehouseStorageBin row) =>
              zoneTypeByGroupId[row.groupId] == 'bulk_zone',
        )
        .map((db.WarehouseStorageBin row) => row.id)
        .toSet();
    for (final db.WarehouseStorageBin bin in bins) {
      if (zoneTypeByGroupId[bin.groupId] == 'pick_zone' &&
          bin.currentProductVariantId == productVariantId) {
        pickCount += bin.packedItemCount;
      }
    }
    if (bulkBinIds.isNotEmpty) {
      final List<db.WarehouseBulkEntry> entries =
          await (_database.select(_database.warehouseBulkEntries)..where(
                (db.$WarehouseBulkEntriesTable table) =>
                    table.bulkBinId.isIn(bulkBinIds) &
                    table.productVariantId.equals(productVariantId),
              ))
              .get();
      for (final db.WarehouseBulkEntry entry in entries) {
        bulkCount += entry.quantity;
      }
    }
    return bulkCount + pickCount;
  }

  Future<int> _reservedApprovedTransfers({
    required String transferId,
    required String fromWarehouseId,
    required String productVariantId,
  }) async {
    final joinedRows =
        await (_database.select(_database.cachedTransferRequestItems)..where(
              (db.$CachedTransferRequestItemsTable table) =>
                  table.productVariantId.equals(productVariantId),
            ))
            .get();
    int reserved = 0;
    for (final db.CachedTransferRequestItem item in joinedRows) {
      final db.CachedTransferRequest? request =
          await (_database.select(_database.cachedTransferRequests)..where(
                (db.$CachedTransferRequestsTable table) =>
                    table.id.equals(item.transferRequestId),
              ))
              .getSingleOrNull();
      if (request == null ||
          request.id == transferId ||
          request.fromWarehouseId != fromWarehouseId ||
          request.status != 'approved') {
        continue;
      }
      reserved += item.qtyApproved;
    }
    return reserved;
  }

  Future<String> _warehouseNameForId(String warehouseId) async {
    final List<db.CachedWarehouse> warehouses = await _database
        .loadCachedWarehouses((await _loadOwnerCheckpoint())?.accountId ?? '');
    for (final db.CachedWarehouse warehouse in warehouses) {
      if (warehouse.warehouseId == warehouseId) {
        return warehouse.name;
      }
    }
    return warehouseId;
  }

  String _appendCancellationNote(String? notes, String cancellationNote) {
    final String base = notes?.trim() ?? '';
    final String suffix = 'Cancellation note: ${cancellationNote.trim()}';
    if (base.isEmpty) {
      return suffix;
    }
    return '$base\n$suffix';
  }

  TransferStatus _statusFromValue(String value) {
    return switch (value.trim()) {
      'open' => TransferStatus.open,
      'approved' => TransferStatus.approved,
      'in_transit' => TransferStatus.inTransit,
      'delivered' => TransferStatus.delivered,
      'received' => TransferStatus.received,
      'cancelled' => TransferStatus.cancelled,
      _ => throw FormatException('Unknown transfer status: $value'),
    };
  }

  String _localId(String prefix) {
    final Random random = Random.secure();
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${random.nextInt(1 << 32)}';
  }

  Future<db.SyncCheckpoint?> _loadOwnerCheckpoint() {
    return (_database.select(_database.syncCheckpoints)
          ..where(
            (db.$SyncCheckpointsTable table) =>
                table.checkpointKey.equals(_transferCacheOwnerCheckpointKey) &
                table.warehouseId.isNull(),
          )
          ..orderBy(<OrderingTerm Function(db.$SyncCheckpointsTable)>[
            (db.$SyncCheckpointsTable table) =>
                OrderingTerm.desc(table.updatedAt),
          ])
          ..limit(1))
        .getSingleOrNull();
  }
}

class _LoadedTransferSnapshot {
  const _LoadedTransferSnapshot({
    required this.request,
    required this.items,
    required this.events,
  });

  final db.CachedTransferRequest request;
  final List<db.CachedTransferRequestItem> items;
  final List<db.CachedTransferRequestEvent> events;
}
