import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart'
    as db;
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_storage_zone.dart';
import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart';

class WarehouseLocalDataSource {
  static const String actionCreateWarehouseLine = 'warehouse_create_line';
  static const String actionUpdateWarehouseLine = 'warehouse_update_line';
  static const String actionCreateStorageZoneGroup =
      'warehouse_create_open_bin_group';
  static const String actionUpdateStorageZoneGroup =
      'warehouse_update_open_bin_group';
  static const String actionUpdateStorageBin = 'warehouse_update_storage_bin';
  static const String actionAssignPickZoneVariant =
      'warehouse_assign_pick_zone_variant';
  static const String actionMoveOpenBinToBulkZone =
      'warehouse_move_open_bin_to_bulk_zone';
  static const String actionReplenishPickZoneFromBulk =
      'warehouse_replenish_pick_zone_from_bulk';
  static const String actionManualAddProductionItems =
      'warehouse_manual_add_production_items';
  static const String actionManualAddBulkEntries =
      'warehouse_manual_add_bulk_entries';

  const WarehouseLocalDataSource({required db.AppLocalDatabase database})
    : _database = database;

  final db.AppLocalDatabase _database;

  Future<List<WarehouseStorageZoneGroupRecord>> fetchStorageZoneGroups({
    required String warehouseId,
    List<WarehouseZoneType>? zoneTypes,
  }) async {
    final List<String> requestedZoneTypes =
        (zoneTypes == null || zoneTypes.isEmpty)
        ? <String>['open_bin', 'pick_zone', 'bulk_zone']
        : zoneTypes.map((WarehouseZoneType type) => type.dbValue).toList();

    final List<db.WarehouseStorageZoneGroup> groupRows =
        await (_database.select(_database.warehouseStorageZoneGroups)..where(
              (db.$WarehouseStorageZoneGroupsTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.zoneType.isIn(requestedZoneTypes) &
                  table.isDeleted.equals(false),
            ))
            .get();
    if (groupRows.isEmpty) {
      return const <WarehouseStorageZoneGroupRecord>[];
    }

    final Set<String> groupIds = groupRows
        .map((db.WarehouseStorageZoneGroup row) => row.id)
        .toSet();
    final List<db.WarehouseStorageBin> binRows =
        await (_database.select(_database.warehouseStorageBins)..where(
              (db.$WarehouseStorageBinsTable table) =>
                  table.groupId.isIn(groupIds) & table.isDeleted.equals(false),
            ))
            .get();
    final Set<String> binIds = binRows
        .map((db.WarehouseStorageBin row) => row.id)
        .toSet();
    final List<db.WarehouseBulkEntry> bulkEntryRows = binIds.isEmpty
        ? const <db.WarehouseBulkEntry>[]
        : await (_database.select(_database.warehouseBulkEntries)..where(
                (db.$WarehouseBulkEntriesTable table) =>
                    table.bulkBinId.isIn(binIds) &
                    table.isDeleted.equals(false),
              ))
              .get();

    final Set<String> variantIds = <String>{
      for (final db.WarehouseStorageBin row in binRows)
        if ((row.currentProductVariantId ?? '').trim().isNotEmpty)
          row.currentProductVariantId!,
      for (final db.WarehouseBulkEntry row in bulkEntryRows)
        if (row.productVariantId.trim().isNotEmpty) row.productVariantId,
    };
    final Map<String, _WarehouseVariantSummary> variantSummaryById =
        await _variantSummaryById(
      variantIds,
    );

    final Map<String, WarehouseZoneType> zoneTypeByGroupId =
        <String, WarehouseZoneType>{
          for (final db.WarehouseStorageZoneGroup row in groupRows)
            row.id: _parseZoneType(row.zoneType),
        };

    final Map<String, List<WarehouseBulkEntryRecord>> bulkEntriesByBinId =
        <String, List<WarehouseBulkEntryRecord>>{};
    for (final db.WarehouseBulkEntry row in bulkEntryRows) {
      if (row.status != 'active') {
        continue;
      }
      bulkEntriesByBinId
          .putIfAbsent(row.bulkBinId, () => <WarehouseBulkEntryRecord>[])
          .add(
            WarehouseBulkEntryRecord(
              id: row.id,
              entryCode: row.entryCode,
              quantity: row.quantity,
              status: row.status,
              productVariantId: row.productVariantId,
              productVariantSku: variantSummaryById[row.productVariantId]?.sku,
              productVariantLabel:
                  variantSummaryById[row.productVariantId]?.label,
              createdAt: row.createdAt,
            ),
          );
    }

    final Map<String, List<WarehouseStorageBinRecord>> binsByGroupId =
        <String, List<WarehouseStorageBinRecord>>{};
    for (final db.WarehouseStorageBin row in binRows) {
      final WarehouseZoneType zoneType =
          zoneTypeByGroupId[row.groupId] ?? WarehouseZoneType.openBin;
      final List<WarehouseBulkEntryRecord> bulkEntries =
          bulkEntriesByBinId[row.id] ?? const <WarehouseBulkEntryRecord>[];
      final bool deriveFromProductionItems =
          zoneType == WarehouseZoneType.openBin ||
          zoneType == WarehouseZoneType.pickZone;
      final bool deriveFromBulkEntries = zoneType == WarehouseZoneType.bulkZone;
      final String? currentProductVariantId = deriveFromProductionItems
          ? row.currentProductVariantId
          : deriveFromBulkEntries && bulkEntries.isNotEmpty
          ? bulkEntries.first.productVariantId
          : null;
      final int packedItemCount = deriveFromProductionItems
          ? row.packedItemCount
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

      binsByGroupId
          .putIfAbsent(row.groupId, () => <WarehouseStorageBinRecord>[])
          .add(
            WarehouseStorageBinRecord(
              id: row.id,
              warehouseId: row.warehouseId,
              groupId: row.groupId,
              rowIndex: row.rowIndex,
              columnIndex: row.columnIndex,
              cellLabel: row.cellLabel,
              binCode: row.binCode,
              isActive: row.isActive,
              isOccupied: isOccupied,
              packedItemCount: packedItemCount,
              maxItemCount: row.maxItemCount,
              currentProductVariantId: currentProductVariantId,
              currentProductVariantLabel: currentProductVariantId == null
                  ? null
                  : variantSummaryById[currentProductVariantId]?.label,
              currentProductionOrderDetailId: deriveFromProductionItems
                  ? row.currentProductionOrderDetailId
                  : null,
              bulkEntryCount: bulkEntries.length,
              bulkEntries: bulkEntries,
              note: row.note,
              createdAt: row.createdAt,
              updatedAt: row.updatedAt,
            ),
          );
    }

    final List<WarehouseStorageZoneGroupRecord> groups = groupRows
        .map((db.WarehouseStorageZoneGroup row) {
          final List<WarehouseStorageBinRecord> bins =
              binsByGroupId[row.id] ?? const <WarehouseStorageBinRecord>[];
          bins.sort((
            WarehouseStorageBinRecord left,
            WarehouseStorageBinRecord right,
          ) {
            final int byRow = left.rowIndex.compareTo(right.rowIndex);
            if (byRow != 0) {
              return byRow;
            }
            return left.columnIndex.compareTo(right.columnIndex);
          });
          return WarehouseStorageZoneGroupRecord(
            id: row.id,
            warehouseId: row.warehouseId,
            zoneType: _parseZoneType(row.zoneType),
            name: row.name,
            labelPrefix: row.labelPrefix ?? '',
            rowsCount: row.rowsCount,
            columnsCount: row.columnsCount,
            createdAt: row.createdAt,
            updatedAt: row.updatedAt,
            createdBy: row.createdBy,
            totalBins: bins.length,
            occupiedBins: bins
                .where((WarehouseStorageBinRecord bin) => bin.isOccupied)
                .length,
            activeBins: bins
                .where((WarehouseStorageBinRecord bin) => bin.isActive)
                .length,
            bins: bins,
          );
        })
        .toList(growable: false);

    groups.sort(
      (
        WarehouseStorageZoneGroupRecord left,
        WarehouseStorageZoneGroupRecord right,
      ) => left.name.compareTo(right.name),
    );
    return groups;
  }

  Future<List<WarehouseBinEventLogRecord>> fetchBinEventLog({
    required String binId,
    int limit = 50,
  }) async {
    final List<db.WarehouseInventoryEvent> rows =
        await (_database.select(_database.warehouseInventoryEvents)
              ..where(
                (db.$WarehouseInventoryEventsTable table) =>
                    table.fromBinId.equals(binId) | table.toBinId.equals(binId),
              )
              ..orderBy(
                <OrderingTerm Function(db.$WarehouseInventoryEventsTable)>[
                  (db.$WarehouseInventoryEventsTable table) =>
                      OrderingTerm.desc(table.createdAt),
                  (db.$WarehouseInventoryEventsTable table) =>
                      OrderingTerm.desc(table.localUpdatedAt),
                ],
              )
              ..limit(limit))
            .get();

    final Set<String> variantIds = rows
        .map((db.WarehouseInventoryEvent row) => row.productVariantId?.trim())
        .whereType<String>()
        .where((String value) => value.isNotEmpty)
        .toSet();
    final Map<String, _WarehouseVariantSummary> variantSummaryById =
        await _variantSummaryById(
      variantIds,
    );

    return rows
        .map(
          (db.WarehouseInventoryEvent row) => WarehouseBinEventLogRecord(
            id: row.id,
            eventType: row.eventType,
            quantity: row.quantity,
            fromZoneType: row.fromZoneType,
            fromLabel: row.fromLabel,
            toZoneType: row.toZoneType,
            toLabel: row.toLabel,
            productVariantLabel: row.productVariantId == null
                ? null
                : variantSummaryById[row.productVariantId!]?.label,
            note: row.note,
            createdAt: row.createdAt,
          ),
        )
        .toList(growable: false);
  }

  Future<List<WarehouseBulkEntryRecord>> fetchBulkEntriesForBin({
    required String binId,
  }) async {
    final List<db.WarehouseBulkEntry> rows =
        await (_database.select(_database.warehouseBulkEntries)
              ..where(
                (db.$WarehouseBulkEntriesTable table) =>
                    table.bulkBinId.equals(binId) &
                    table.isDeleted.equals(false),
              )
              ..orderBy(<OrderingTerm Function(db.$WarehouseBulkEntriesTable)>[
                (db.$WarehouseBulkEntriesTable table) =>
                    OrderingTerm.desc(table.createdAt),
                (db.$WarehouseBulkEntriesTable table) =>
                    OrderingTerm.desc(table.localUpdatedAt),
              ]))
            .get();

    final Set<String> variantIds = rows
        .map((db.WarehouseBulkEntry row) => row.productVariantId.trim())
        .where((String value) => value.isNotEmpty)
        .toSet();
    final Map<String, _WarehouseVariantSummary> variantSummaryById =
        await _variantSummaryById(
      variantIds,
    );

    return rows
        .map(
          (db.WarehouseBulkEntry row) => WarehouseBulkEntryRecord(
            id: row.id,
            entryCode: row.entryCode,
            quantity: row.quantity,
            status: row.status,
            productVariantId: row.productVariantId,
            productVariantSku: variantSummaryById[row.productVariantId]?.sku,
            productVariantLabel:
                variantSummaryById[row.productVariantId]?.label,
            createdAt: row.createdAt,
          ),
        )
        .toList(growable: false);
  }

  Future<void> cacheStorageZoneGroups({
    required String warehouseId,
    required List<WarehouseZoneType> zoneTypes,
    required List<WarehouseStorageZoneGroupRecord> groups,
  }) async {
    final List<String> requestedZoneTypes = zoneTypes
        .map((WarehouseZoneType type) => type.dbValue)
        .toList(growable: false);

    await _database.transaction(() async {
      final List<db.WarehouseStorageZoneGroup> existingGroups =
          await (_database.select(_database.warehouseStorageZoneGroups)..where(
                (db.$WarehouseStorageZoneGroupsTable table) =>
                    table.warehouseId.equals(warehouseId) &
                    table.zoneType.isIn(requestedZoneTypes),
              ))
              .get();
      final Set<String> existingGroupIds = existingGroups
          .map((db.WarehouseStorageZoneGroup row) => row.id)
          .toSet();

      if (existingGroupIds.isNotEmpty) {
        final List<db.WarehouseStorageBin> existingBins =
            await (_database.select(_database.warehouseStorageBins)..where(
                  (db.$WarehouseStorageBinsTable table) =>
                      table.groupId.isIn(existingGroupIds),
                ))
                .get();
        final Set<String> existingBinIds = existingBins
            .map((db.WarehouseStorageBin row) => row.id)
            .toSet();

        if (existingBinIds.isNotEmpty) {
          await (_database.delete(_database.warehouseBulkEntries)..where(
                (db.$WarehouseBulkEntriesTable table) =>
                    table.bulkBinId.isIn(existingBinIds),
              ))
              .go();
        }

        await (_database.delete(_database.warehouseStorageBins)..where(
              (db.$WarehouseStorageBinsTable table) =>
                  table.groupId.isIn(existingGroupIds),
            ))
            .go();
        await (_database.delete(_database.warehouseStorageZoneGroups)..where(
              (db.$WarehouseStorageZoneGroupsTable table) =>
                  table.id.isIn(existingGroupIds),
            ))
            .go();
      }

      if (groups.isEmpty) {
        return;
      }

      await _database.batch((Batch batch) {
        for (final WarehouseStorageZoneGroupRecord group in groups) {
          batch.insert(
            _database.warehouseStorageZoneGroups,
            db.WarehouseStorageZoneGroupsCompanion.insert(
              id: group.id,
              warehouseId: group.warehouseId,
              zoneType: group.zoneType.dbValue,
              name: group.name,
              labelPrefix: Value(group.labelPrefix),
              rowsCount: Value(group.rowsCount),
              columnsCount: Value(group.columnsCount),
              createdAt: Value(group.createdAt),
              updatedAt: Value(group.updatedAt),
              createdBy: Value(group.createdBy),
              isDeleted: const Value(false),
              isSynced: const Value(true),
              syncAction: const Value(null),
              localUpdatedAt: Value(DateTime.now()),
              lastSyncedAt: Value(DateTime.now()),
            ),
          );

          for (final WarehouseStorageBinRecord bin in group.bins) {
            batch.insert(
              _database.warehouseStorageBins,
              db.WarehouseStorageBinsCompanion.insert(
                id: bin.id,
                warehouseId: bin.warehouseId,
                groupId: bin.groupId,
                rowIndex: Value(bin.rowIndex),
                columnIndex: Value(bin.columnIndex),
                cellLabel: bin.cellLabel,
                binCode: bin.binCode,
                isActive: Value(bin.isActive),
                packedItemCount: Value(bin.packedItemCount),
                maxItemCount: Value(bin.maxItemCount),
                currentProductVariantId: Value(bin.currentProductVariantId),
                currentProductionOrderDetailId: Value(
                  bin.currentProductionOrderDetailId,
                ),
                note: Value(bin.note),
                createdAt: Value(bin.createdAt),
                updatedAt: Value(bin.updatedAt),
                isDeleted: const Value(false),
                isSynced: const Value(true),
                syncAction: const Value(null),
                localUpdatedAt: Value(DateTime.now()),
                lastSyncedAt: Value(DateTime.now()),
              ),
            );

            for (final WarehouseBulkEntryRecord entry in bin.bulkEntries) {
              batch.insert(
                _database.warehouseBulkEntries,
                db.WarehouseBulkEntriesCompanion.insert(
                  id: entry.id,
                  warehouseId: bin.warehouseId,
                  bulkBinId: bin.id,
                  productVariantId: entry.productVariantId,
                  entryCode: entry.entryCode,
                  quantity: Value(entry.quantity),
                  status: Value(entry.status),
                  createdAt: Value(entry.createdAt),
                  isDeleted: const Value(false),
                  isSynced: const Value(true),
                  syncAction: const Value('cache'),
                  localUpdatedAt: Value(DateTime.now()),
                  lastSyncedAt: Value(DateTime.now()),
                ),
              );
            }
          }
        }
      });
    });
  }

  Future<Map<String, _WarehouseVariantSummary>> _variantSummaryById(
    Set<String> variantIds,
  ) async {
    if (variantIds.isEmpty) {
      return <String, _WarehouseVariantSummary>{};
    }

    final List<db.ProductVariant> rows =
        await (_database.select(_database.productVariants)..where(
              (db.$ProductVariantsTable table) => table.id.isIn(variantIds),
            ))
            .get();

    return <String, _WarehouseVariantSummary>{
      for (final db.ProductVariant row in rows)
        row.id: _WarehouseVariantSummary(
          sku: row.sku.trim().isEmpty ? null : row.sku,
          label: <String>[
            row.sku,
            row.color,
            row.size,
            row.unit,
          ].where((String value) => value.trim().isNotEmpty).join(' / '),
        ),
    };
  }

  WarehouseZoneType _parseZoneType(String value) {
    return switch (value) {
      'pick_zone' => WarehouseZoneType.pickZone,
      'bulk_zone' => WarehouseZoneType.bulkZone,
      _ => WarehouseZoneType.openBin,
    };
  }

  Future<void> createWarehouseLine({
    required String accountId,
    required String warehouseId,
    required String name,
    required String stageId,
  }) async {
    final String normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw StateError('Warehouse line name is required.');
    }
    await _requireActiveStage(stageId);
    await _ensureWarehouseLineNameAvailable(
      warehouseId: warehouseId,
      name: normalizedName,
    );
    final DateTime now = DateTime.now();
    await _database
        .into(_database.warehouseLines)
        .insert(
          db.WarehouseLinesCompanion.insert(
            id: _localUuid(),
            warehouseId: warehouseId,
            name: normalizedName,
            productionStageId: Value(stageId),
            createdAt: Value(now),
            updatedAt: Value(now),
            createdBy: Value(accountId),
            isDeleted: const Value(false),
            isSynced: const Value(false),
            syncAction: const Value(actionCreateWarehouseLine),
            localUpdatedAt: Value(now),
          ),
        );
  }

  Future<void> updateWarehouseLine({
    required String lineId,
    required String warehouseId,
    required String name,
    required String stageId,
  }) async {
    final db.WarehouseLine? currentLine =
        await (_database.select(_database.warehouseLines)..where(
              (db.$WarehouseLinesTable table) => table.id.equals(lineId),
            ))
            .getSingleOrNull();
    if (currentLine == null || currentLine.isDeleted) {
      throw StateError('Warehouse line could not be found.');
    }
    final String normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw StateError('Warehouse line name is required.');
    }
    await _requireActiveStage(stageId);
    await _ensureWarehouseLineNameAvailable(
      warehouseId: warehouseId,
      name: normalizedName,
      excludeLineId: lineId,
    );
    final DateTime now = DateTime.now();
    await (_database.update(
      _database.warehouseLines,
    )..where((db.$WarehouseLinesTable table) => table.id.equals(lineId))).write(
      db.WarehouseLinesCompanion(
        warehouseId: Value(warehouseId),
        name: Value(normalizedName),
        productionStageId: Value(stageId),
        updatedAt: Value(now),
        localUpdatedAt: Value(now),
        isSynced: const Value(false),
        syncAction: const Value(actionUpdateWarehouseLine),
      ),
    );
  }

  Future<void> createStorageZoneGroup({
    required String accountId,
    required String warehouseId,
    required WarehouseZoneType zoneType,
    required String name,
    required int rowsCount,
    required int columnsCount,
    required String? labelPrefix,
  }) async {
    final String normalizedName = name.trim();
    _validateStorageZoneGroupDraft(
      name: normalizedName,
      rowsCount: rowsCount,
      columnsCount: columnsCount,
    );
    final String resolvedLabelPrefix = _resolveLabelPrefix(
      name: normalizedName,
      labelPrefix: labelPrefix,
    );
    await _ensureStorageZoneGroupNameAvailable(
      warehouseId: warehouseId,
      name: normalizedName,
    );
    await _ensureWarehouseBinCodesAvailable(
      warehouseId: warehouseId,
      labelPrefix: resolvedLabelPrefix,
      rowsCount: rowsCount,
      columnsCount: columnsCount,
    );

    final DateTime now = DateTime.now();
    final String groupId = _localUuid();
    final List<db.WarehouseStorageBinsCompanion> bins = _buildGroupBins(
      warehouseId: warehouseId,
      groupId: groupId,
      labelPrefix: resolvedLabelPrefix,
      rowsCount: rowsCount,
      columnsCount: columnsCount,
      now: now,
      syncAction: actionCreateStorageZoneGroup,
    );

    await _database.transaction(() async {
      await _database
          .into(_database.warehouseStorageZoneGroups)
          .insert(
            db.WarehouseStorageZoneGroupsCompanion.insert(
              id: groupId,
              warehouseId: warehouseId,
              zoneType: zoneType.dbValue,
              name: normalizedName,
              labelPrefix: Value(resolvedLabelPrefix),
              rowsCount: Value(rowsCount),
              columnsCount: Value(columnsCount),
              createdAt: Value(now),
              updatedAt: Value(now),
              createdBy: Value(accountId),
              isDeleted: const Value(false),
              isSynced: const Value(false),
              syncAction: const Value(actionCreateStorageZoneGroup),
              localUpdatedAt: Value(now),
            ),
          );
      await _database.batch((Batch batch) {
        batch.insertAll(_database.warehouseStorageBins, bins);
      });
    });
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
    final db.WarehouseStorageZoneGroup? currentGroup =
        await (_database.select(_database.warehouseStorageZoneGroups)..where(
              (db.$WarehouseStorageZoneGroupsTable table) =>
                  table.id.equals(groupId),
            ))
            .getSingleOrNull();
    if (currentGroup == null || currentGroup.isDeleted) {
      throw StateError('Storage zone was not found.');
    }

    final String normalizedName = name.trim();
    _validateStorageZoneGroupDraft(
      name: normalizedName,
      rowsCount: rowsCount,
      columnsCount: columnsCount,
    );
    final String resolvedLabelPrefix = _resolveLabelPrefix(
      name: normalizedName,
      labelPrefix: labelPrefix,
    );
    await _ensureStorageZoneGroupNameAvailable(
      warehouseId: warehouseId,
      name: normalizedName,
      excludeGroupId: groupId,
    );
    await _ensureWarehouseBinCodesAvailable(
      warehouseId: warehouseId,
      labelPrefix: resolvedLabelPrefix,
      rowsCount: rowsCount,
      columnsCount: columnsCount,
      excludeGroupId: groupId,
    );

    final DateTime now = DateTime.now();
    final List<db.WarehouseStorageBin> existingBins =
        await (_database.select(_database.warehouseStorageBins)..where(
              (db.$WarehouseStorageBinsTable table) =>
                  table.groupId.equals(groupId) & table.isDeleted.equals(false),
            ))
            .get();
    final Map<String, db.WarehouseStorageBin> existingBinsByCell =
        <String, db.WarehouseStorageBin>{
          for (final db.WarehouseStorageBin bin in existingBins)
            '${bin.rowIndex}:${bin.columnIndex}': bin,
        };
    final Set<String> targetKeys = <String>{};

    await _database.transaction(() async {
      await (_database.update(_database.warehouseStorageZoneGroups)..where(
            (db.$WarehouseStorageZoneGroupsTable table) =>
                table.id.equals(groupId),
          ))
          .write(
            db.WarehouseStorageZoneGroupsCompanion(
              warehouseId: Value(warehouseId),
              zoneType: Value(zoneType.dbValue),
              name: Value(normalizedName),
              labelPrefix: Value(resolvedLabelPrefix),
              rowsCount: Value(rowsCount),
              columnsCount: Value(columnsCount),
              updatedAt: Value(now),
              localUpdatedAt: Value(now),
              isSynced: const Value(false),
              syncAction: const Value(actionUpdateStorageZoneGroup),
            ),
          );

      for (int rowIndex = 1; rowIndex <= rowsCount; rowIndex += 1) {
        for (
          int columnIndex = 1;
          columnIndex <= columnsCount;
          columnIndex += 1
        ) {
          final String key = '$rowIndex:$columnIndex';
          targetKeys.add(key);
          final String cellLabel = _rowLabel(rowIndex) + columnIndex.toString();
          final String binCode = '$resolvedLabelPrefix-$cellLabel';
          final db.WarehouseStorageBin? existingBin = existingBinsByCell[key];
          if (existingBin == null) {
            await _database
                .into(_database.warehouseStorageBins)
                .insert(
                  db.WarehouseStorageBinsCompanion.insert(
                    id: _localUuid(),
                    warehouseId: warehouseId,
                    groupId: groupId,
                    rowIndex: Value(rowIndex),
                    columnIndex: Value(columnIndex),
                    cellLabel: cellLabel,
                    binCode: binCode,
                    isActive: const Value(true),
                    packedItemCount: const Value(0),
                    maxItemCount: const Value(100),
                    currentProductVariantId: const Value(null),
                    currentProductionOrderDetailId: const Value(null),
                    note: const Value(null),
                    createdAt: Value(now),
                    updatedAt: Value(now),
                    isDeleted: const Value(false),
                    isSynced: const Value(false),
                    syncAction: const Value(actionUpdateStorageZoneGroup),
                    localUpdatedAt: Value(now),
                  ),
                );
            continue;
          }
          await (_database.update(_database.warehouseStorageBins)..where(
                (db.$WarehouseStorageBinsTable table) =>
                    table.id.equals(existingBin.id),
              ))
              .write(
                db.WarehouseStorageBinsCompanion(
                  warehouseId: Value(warehouseId),
                  cellLabel: Value(cellLabel),
                  binCode: Value(binCode),
                  updatedAt: Value(now),
                  localUpdatedAt: Value(now),
                  isDeleted: const Value(false),
                  isSynced: const Value(false),
                  syncAction: const Value(actionUpdateStorageZoneGroup),
                ),
              );
        }
      }

      for (final db.WarehouseStorageBin existingBin in existingBins) {
        final String key = '${existingBin.rowIndex}:${existingBin.columnIndex}';
        if (targetKeys.contains(key)) {
          continue;
        }
        if (existingBin.packedItemCount > 0) {
          throw StateError(
            'Cannot shrink this section while ${existingBin.binCode} still has items.',
          );
        }
        final Expression<int> bulkEntryCountExpression = _database
            .warehouseBulkEntries
            .id
            .count();
        final int relatedBulkEntries =
            await (_database.selectOnly(_database.warehouseBulkEntries)
                  ..addColumns(<Expression<Object>>[bulkEntryCountExpression])
                  ..where(
                    _database.warehouseBulkEntries.bulkBinId.equals(
                          existingBin.id,
                        ) &
                        _database.warehouseBulkEntries.isDeleted.equals(false),
                  ))
                .map(
                  (TypedResult row) => row.read(bulkEntryCountExpression) ?? 0,
                )
                .getSingle();
        if (relatedBulkEntries > 0) {
          throw StateError(
            'Cannot shrink this section while ${existingBin.binCode} still has bulk entries.',
          );
        }
        await (_database.update(_database.warehouseStorageBins)..where(
              (db.$WarehouseStorageBinsTable table) =>
                  table.id.equals(existingBin.id),
            ))
            .write(
              db.WarehouseStorageBinsCompanion(
                isDeleted: const Value(true),
                updatedAt: Value(now),
                localUpdatedAt: Value(now),
                isSynced: const Value(false),
                syncAction: const Value(actionUpdateStorageZoneGroup),
              ),
            );
      }
    });
  }

  Future<void> queueUpdateStorageBin({
    required String accountId,
    required String warehouseId,
    required String binId,
    required int maxItemCount,
    required String? note,
  }) async {
    final db.WarehouseStorageBin? currentBin =
        await (_database.select(_database.warehouseStorageBins)..where(
              (db.$WarehouseStorageBinsTable table) => table.id.equals(binId),
            ))
            .getSingleOrNull();
    if (currentBin == null) {
      throw StateError('The selected storage bin is not available offline.');
    }
    if (maxItemCount < currentBin.packedItemCount) {
      throw StateError(
        'Max item count cannot be lower than the current packed items (${currentBin.packedItemCount}).',
      );
    }

    final DateTime now = DateTime.now();
    await _updateBin(
      binId,
      db.WarehouseStorageBinsCompanion(
        maxItemCount: Value(maxItemCount),
        note: Value(note?.trim().isEmpty == true ? null : note?.trim()),
        updatedAt: Value(now),
        localUpdatedAt: Value(now),
        isSynced: const Value(false),
        syncAction: const Value(actionUpdateStorageBin),
      ),
    );
    await _enqueueAction(
      accountId: accountId,
      warehouseId: warehouseId,
      actionType: actionUpdateStorageBin,
      entityId: binId,
      payload: <String, dynamic>{
        'binId': binId,
        'maxItemCount': maxItemCount,
        'note': note?.trim(),
      },
      now: now,
    );
  }

  Future<void> queueAssignPickZoneVariant({
    required String accountId,
    required String warehouseId,
    required String binId,
    required String productVariantId,
  }) async {
    final DateTime now = DateTime.now();
    await _updateBin(
      binId,
      db.WarehouseStorageBinsCompanion(
        currentProductVariantId: Value(productVariantId),
        updatedAt: Value(now),
        localUpdatedAt: Value(now),
        isSynced: const Value(false),
        syncAction: const Value(actionAssignPickZoneVariant),
      ),
    );
    await _enqueueAction(
      accountId: accountId,
      warehouseId: warehouseId,
      actionType: actionAssignPickZoneVariant,
      entityId: binId,
      payload: <String, dynamic>{
        'binId': binId,
        'productVariantId': productVariantId,
      },
      now: now,
    );
  }

  Future<void> queueManualAddProductionItems({
    required String accountId,
    required String warehouseId,
    required String binId,
    required String productVariantId,
    required int quantity,
    required String? note,
  }) async {
    final DateTime now = DateTime.now();
    final db.WarehouseStorageBin bin = await _requireBin(binId);
    final db.WarehouseStorageZoneGroup group = await _requireGroup(bin.groupId);
    await _updateBin(
      binId,
      db.WarehouseStorageBinsCompanion(
        packedItemCount: Value(bin.packedItemCount + quantity),
        currentProductVariantId: Value(productVariantId),
        note: Value(_mergeNote(bin.note, note)),
        updatedAt: Value(now),
        localUpdatedAt: Value(now),
        isSynced: const Value(false),
        syncAction: const Value(actionManualAddProductionItems),
      ),
    );
    await _enqueueAction(
      accountId: accountId,
      warehouseId: warehouseId,
      actionType: actionManualAddProductionItems,
      entityId: binId,
      payload: <String, dynamic>{
        'binId': binId,
        'productVariantId': productVariantId,
        'quantity': quantity,
        'note': note?.trim(),
      },
      now: now,
    );
    await _insertWarehouseInventoryEvent(
      id: _localInventoryEventId(),
      warehouseId: warehouseId,
      eventType: 'manual_add',
      quantity: quantity,
      fromZoneType: null,
      fromBinId: null,
      fromLabel: null,
      toZoneType: group.zoneType,
      toBinId: binId,
      toBulkEntryId: null,
      toLabel: bin.binCode,
      productVariantId: productVariantId,
      productionItemIds: const <String>[],
      metadata: <String, dynamic>{
        'offline_action': actionManualAddProductionItems,
        'note': note?.trim(),
      },
      createdBy: accountId,
      note: note?.trim(),
      now: now,
    );
  }

  Future<void> queueManualAddBulkEntries({
    required String accountId,
    required String warehouseId,
    required String binId,
    required List<Map<String, dynamic>> entries,
  }) async {
    final DateTime now = DateTime.now();
    final db.WarehouseStorageBin bin = await _requireBin(binId);
    final db.WarehouseStorageZoneGroup group = await _requireGroup(bin.groupId);
    for (final Map<String, dynamic> entry in entries) {
      final String productVariantId =
          entry['productVariantId'] as String? ?? '';
      final int quantity = (entry['quantity'] as num?)?.toInt() ?? 0;
      if (productVariantId.isEmpty || quantity <= 0) {
        continue;
      }
      final String localBulkEntryId = _localBulkEntryId();
      await _database
          .into(_database.warehouseBulkEntries)
          .insert(
            db.WarehouseBulkEntriesCompanion.insert(
              id: localBulkEntryId,
              warehouseId: warehouseId,
              bulkBinId: binId,
              sourceOpenBinId: const Value(null),
              productVariantId: productVariantId,
              productionOrderDetailId: const Value(null),
              entryCode: _localBulkEntryCode(),
              quantity: Value(quantity),
              status: const Value('active'),
              note: const Value(null),
              createdAt: Value(now),
              updatedAt: Value(now),
              createdBy: Value(accountId),
              isDeleted: const Value(false),
              isSynced: const Value(false),
              syncAction: const Value(actionManualAddBulkEntries),
              localUpdatedAt: Value(now),
            ),
          );
      await _insertWarehouseInventoryEvent(
        id: _localInventoryEventId(),
        warehouseId: warehouseId,
        eventType: 'manual_add',
        quantity: quantity,
        fromZoneType: null,
        fromBinId: null,
        fromLabel: null,
        toZoneType: group.zoneType,
        toBinId: binId,
        toBulkEntryId: localBulkEntryId,
        toLabel: bin.binCode,
        productVariantId: productVariantId,
        productionItemIds: const <String>[],
        metadata: <String, dynamic>{
          'offline_action': actionManualAddBulkEntries,
          'bulk_entry_quantity': quantity,
        },
        createdBy: accountId,
        note: null,
        now: now,
      );
    }
    await _enqueueAction(
      accountId: accountId,
      warehouseId: warehouseId,
      actionType: actionManualAddBulkEntries,
      entityId: binId,
      payload: <String, dynamic>{'binId': binId, 'entries': entries},
      now: now,
    );
  }

  Future<void> queueMoveOpenBinToBulkZone({
    required String accountId,
    required String warehouseId,
    required String sourceBinId,
    required String targetBinId,
  }) async {
    final DateTime now = DateTime.now();
    final db.WarehouseStorageBin sourceBin = await _requireBin(sourceBinId);
    final db.WarehouseStorageBin targetBin = await _requireBin(targetBinId);
    final String? variantId = sourceBin.currentProductVariantId;
    final int quantity = sourceBin.packedItemCount;

    await _updateBin(
      sourceBinId,
      db.WarehouseStorageBinsCompanion(
        packedItemCount: const Value(0),
        currentProductVariantId: const Value(null),
        currentProductionOrderDetailId: const Value(null),
        updatedAt: Value(now),
        localUpdatedAt: Value(now),
        isSynced: const Value(false),
        syncAction: const Value(actionMoveOpenBinToBulkZone),
      ),
    );

    if (variantId != null && variantId.trim().isNotEmpty && quantity > 0) {
      final String localBulkEntryId = _localBulkEntryId();
      await _database
          .into(_database.warehouseBulkEntries)
          .insert(
            db.WarehouseBulkEntriesCompanion.insert(
              id: localBulkEntryId,
              warehouseId: warehouseId,
              bulkBinId: targetBinId,
              sourceOpenBinId: Value(sourceBinId),
              productVariantId: variantId,
              productionOrderDetailId: Value(
                sourceBin.currentProductionOrderDetailId,
              ),
              entryCode: _localBulkEntryCode(),
              quantity: Value(quantity),
              status: const Value('active'),
              note: Value('Moved from open bin ${sourceBin.binCode}.'),
              createdAt: Value(now),
              updatedAt: Value(now),
              createdBy: Value(accountId),
              isDeleted: const Value(false),
              isSynced: const Value(false),
              syncAction: const Value(actionMoveOpenBinToBulkZone),
              localUpdatedAt: Value(now),
            ),
          );
      await _insertWarehouseInventoryEvent(
        id: _localInventoryEventId(),
        warehouseId: warehouseId,
        eventType: 'open_bin_to_bulk',
        quantity: quantity,
        fromZoneType: 'open_bin',
        fromBinId: sourceBinId,
        fromLabel: sourceBin.binCode,
        toZoneType: 'bulk_zone',
        toBinId: targetBinId,
        toBulkEntryId: localBulkEntryId,
        toLabel: targetBin.binCode,
        productVariantId: variantId,
        productionItemIds: const <String>[],
        metadata: <String, dynamic>{
          'offline_action': actionMoveOpenBinToBulkZone,
        },
        createdBy: accountId,
        note: null,
        now: now,
      );
    }

    await _enqueueAction(
      accountId: accountId,
      warehouseId: warehouseId,
      actionType: actionMoveOpenBinToBulkZone,
      entityId: sourceBinId,
      payload: <String, dynamic>{
        'sourceBinId': sourceBinId,
        'targetBinId': targetBinId,
      },
      now: now,
    );
  }

  Future<void> queueReplenishPickZoneFromBulk({
    required String accountId,
    required String warehouseId,
    required String pickBinId,
    required String bulkEntryId,
  }) async {
    final DateTime now = DateTime.now();
    final db.WarehouseStorageBin pickBin = await _requireBin(pickBinId);
    final db.WarehouseBulkEntry bulkEntry = await _requireBulkEntry(
      bulkEntryId,
    );
    final int remainingCapacity =
        pickBin.maxItemCount - pickBin.packedItemCount;
    final int movedQuantity = min(remainingCapacity, bulkEntry.quantity);
    if (movedQuantity <= 0) {
      throw StateError('No quantity can be replenished into this pick bin.');
    }

    final db.WarehouseStorageBin bulkBin = await _requireBin(
      bulkEntry.bulkBinId,
    );
    await _updateBin(
      pickBinId,
      db.WarehouseStorageBinsCompanion(
        packedItemCount: Value(pickBin.packedItemCount + movedQuantity),
        currentProductVariantId: Value(bulkEntry.productVariantId),
        updatedAt: Value(now),
        localUpdatedAt: Value(now),
        isSynced: const Value(false),
        syncAction: const Value(actionReplenishPickZoneFromBulk),
      ),
    );

    if (bulkEntry.quantity - movedQuantity <= 0) {
      await (_database.delete(_database.warehouseBulkEntries)..where(
            (db.$WarehouseBulkEntriesTable table) =>
                table.id.equals(bulkEntryId),
          ))
          .go();
    } else {
      await (_database.update(_database.warehouseBulkEntries)..where(
            (db.$WarehouseBulkEntriesTable table) =>
                table.id.equals(bulkEntryId),
          ))
          .write(
            db.WarehouseBulkEntriesCompanion(
              quantity: Value(bulkEntry.quantity - movedQuantity),
              localUpdatedAt: Value(now),
              isSynced: const Value(false),
              syncAction: const Value(actionReplenishPickZoneFromBulk),
            ),
          );
    }

    await _enqueueAction(
      accountId: accountId,
      warehouseId: warehouseId,
      actionType: actionReplenishPickZoneFromBulk,
      entityId: pickBinId,
      payload: <String, dynamic>{
        'pickBinId': pickBinId,
        'bulkEntryId': bulkEntryId,
      },
      now: now,
    );
    await _insertWarehouseInventoryEvent(
      id: _localInventoryEventId(),
      warehouseId: warehouseId,
      eventType: 'bulk_to_pick',
      quantity: movedQuantity,
      fromZoneType: 'bulk_zone',
      fromBinId: bulkEntry.bulkBinId,
      fromLabel: bulkBin.binCode,
      toZoneType: 'pick_zone',
      toBinId: pickBinId,
      toBulkEntryId: null,
      toLabel: pickBin.binCode,
      productVariantId: bulkEntry.productVariantId,
      productionItemIds: const <String>[],
      metadata: <String, dynamic>{
        'offline_action': actionReplenishPickZoneFromBulk,
        'bulk_entry_id': bulkEntryId,
      },
      createdBy: accountId,
      note: null,
      now: now,
    );
  }

  Future<void> syncPendingActions({
    required String warehouseId,
    required WarehouseRemoteDataSource remoteDataSource,
  }) async {
    remoteDataSource.hashCode;
    final List<db.ProductionSyncQueueData> queue = await _database
        .loadPendingProductionSyncQueue(warehouseId: warehouseId);
    for (final db.ProductionSyncQueueData item in queue) {
      if (item.status == 'synced' || !_isWarehouseAction(item.actionType)) {
        continue;
      }
      await _markQueueItemStatus(
        item.id,
        status: 'synced',
        errorMessage: null,
        syncedAt: DateTime.now(),
      );
    }
  }

  Future<int> countPendingActionsForWarehouse(String warehouseId) async {
    final List<db.ProductionSyncQueueData> queue = await _database
        .loadPendingProductionSyncQueue(warehouseId: warehouseId);
    return queue
        .where(
          (db.ProductionSyncQueueData item) =>
              _isWarehouseAction(item.actionType) &&
              (item.status == 'pending' ||
                  item.status == 'failed' ||
                  item.status == 'syncing'),
        )
        .length;
  }

  bool _isWarehouseAction(String actionType) {
    return <String>{
      actionUpdateStorageBin,
      actionAssignPickZoneVariant,
      actionMoveOpenBinToBulkZone,
      actionReplenishPickZoneFromBulk,
      actionManualAddProductionItems,
      actionManualAddBulkEntries,
    }.contains(actionType);
  }

  Future<db.WarehouseStorageBin> _requireBin(String id) async {
    final db.WarehouseStorageBin? row =
        await (_database.select(_database.warehouseStorageBins)..where(
              (db.$WarehouseStorageBinsTable table) => table.id.equals(id),
            ))
            .getSingleOrNull();
    if (row == null) {
      throw StateError('Storage bin is not available in local cache.');
    }
    return row;
  }

  Future<db.WarehouseBulkEntry> _requireBulkEntry(String id) async {
    final db.WarehouseBulkEntry? row =
        await (_database.select(_database.warehouseBulkEntries)..where(
              (db.$WarehouseBulkEntriesTable table) => table.id.equals(id),
            ))
            .getSingleOrNull();
    if (row == null) {
      throw StateError('Bulk entry is not available in local cache.');
    }
    return row;
  }

  Future<db.WarehouseStorageZoneGroup> _requireGroup(String id) async {
    final db.WarehouseStorageZoneGroup? row =
        await (_database.select(_database.warehouseStorageZoneGroups)..where(
              (db.$WarehouseStorageZoneGroupsTable table) =>
                  table.id.equals(id),
            ))
            .getSingleOrNull();
    if (row == null) {
      throw StateError('Storage zone group is not available in local mirror.');
    }
    return row;
  }

  Future<void> _updateBin(
    String binId,
    db.WarehouseStorageBinsCompanion companion,
  ) {
    return (_database.update(_database.warehouseStorageBins)..where(
          (db.$WarehouseStorageBinsTable table) => table.id.equals(binId),
        ))
        .write(companion);
  }

  Future<void> _enqueueAction({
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

  Future<void> _markQueueItemStatus(
    String id, {
    required String status,
    String? errorMessage,
    DateTime? syncedAt,
  }) {
    return (_database.update(_database.productionSyncQueue)
          ..where((db.$ProductionSyncQueueTable table) => table.id.equals(id)))
        .write(
          db.ProductionSyncQueueCompanion(
            status: Value(status),
            errorMessage: Value(errorMessage),
            syncedAt: Value(syncedAt),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  String? _mergeNote(String? current, String? next) {
    final String normalizedNext = next?.trim() ?? '';
    if (normalizedNext.isEmpty) {
      return current;
    }
    final String normalizedCurrent = current?.trim() ?? '';
    if (normalizedCurrent.isEmpty) {
      return normalizedNext;
    }
    return '$normalizedCurrent\n$normalizedNext';
  }

  String _queueId() {
    final Random random = Random.secure();
    final int seed = random.nextInt(1 << 32);
    return 'wsq_${DateTime.now().microsecondsSinceEpoch}_$seed';
  }

  String _localBulkEntryId() {
    return _localUuid();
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

  String _localBulkEntryCode() {
    final int micros = DateTime.now().microsecondsSinceEpoch;
    return 'LOCAL-$micros';
  }

  Future<void> _insertWarehouseInventoryEvent({
    required String id,
    required String warehouseId,
    required String eventType,
    required int quantity,
    required String? fromZoneType,
    required String? fromBinId,
    required String? fromLabel,
    required String? toZoneType,
    required String? toBinId,
    required String? toBulkEntryId,
    required String? toLabel,
    required String? productVariantId,
    required List<String> productionItemIds,
    required Map<String, dynamic> metadata,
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
            productionItemIdsJson: Value(jsonEncode(productionItemIds)),
            metadataJson: Value(jsonEncode(metadata)),
            fromZoneType: Value(fromZoneType),
            fromBinId: Value(fromBinId),
            fromLabel: Value(fromLabel),
            toZoneType: Value(toZoneType),
            toBinId: Value(toBinId),
            toBulkEntryId: Value(toBulkEntryId),
            toLabel: Value(toLabel),
            productVariantId: Value(productVariantId),
            note: Value(note),
            createdAt: Value(now),
            createdBy: Value(createdBy),
            isSynced: const Value(false),
            syncAction: Value(eventType),
            localUpdatedAt: Value(now),
          ),
        );
  }

  String _localInventoryEventId() {
    return _localUuid();
  }

  Future<void> _requireActiveStage(String stageId) async {
    final db.ProductionStage? stage =
        await (_database.select(_database.productionStages)..where(
              (db.$ProductionStagesTable table) =>
                  table.id.equals(stageId) & table.isActive.equals(true),
            ))
            .getSingleOrNull();
    if (stage == null) {
      throw StateError('The selected production stage is not available.');
    }
  }

  Future<void> _ensureWarehouseLineNameAvailable({
    required String warehouseId,
    required String name,
    String? excludeLineId,
  }) async {
    final String normalizedName = name.trim().toLowerCase();
    final List<db.WarehouseLine> rows =
        await (_database.select(_database.warehouseLines)..where(
              (db.$WarehouseLinesTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.isDeleted.equals(false),
            ))
            .get();
    final bool exists = rows.any((db.WarehouseLine row) {
      if (excludeLineId != null && row.id == excludeLineId) {
        return false;
      }
      return row.name.trim().toLowerCase() == normalizedName;
    });
    if (exists) {
      throw StateError(
        'A warehouse line with this name already exists in the warehouse.',
      );
    }
  }

  void _validateStorageZoneGroupDraft({
    required String name,
    required int rowsCount,
    required int columnsCount,
  }) {
    if (name.isEmpty) {
      throw StateError('Storage zone name is required.');
    }
    if (rowsCount < 1 || rowsCount > 26) {
      throw StateError('Rows count must be between 1 and 26.');
    }
    if (columnsCount < 1 || columnsCount > 99) {
      throw StateError('Columns count must be between 1 and 99.');
    }
  }

  Future<void> _ensureStorageZoneGroupNameAvailable({
    required String warehouseId,
    required String name,
    String? excludeGroupId,
  }) async {
    final String normalizedName = name.trim().toLowerCase();
    final List<db.WarehouseStorageZoneGroup> rows =
        await (_database.select(_database.warehouseStorageZoneGroups)..where(
              (db.$WarehouseStorageZoneGroupsTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.isDeleted.equals(false),
            ))
            .get();
    final bool exists = rows.any((db.WarehouseStorageZoneGroup row) {
      if (excludeGroupId != null && row.id == excludeGroupId) {
        return false;
      }
      return row.name.trim().toLowerCase() == normalizedName;
    });
    if (exists) {
      throw StateError('A section with this name already exists.');
    }
  }

  Future<void> _ensureWarehouseBinCodesAvailable({
    required String warehouseId,
    required String labelPrefix,
    required int rowsCount,
    required int columnsCount,
    String? excludeGroupId,
  }) async {
    final Set<String> desiredCodes = <String>{
      for (int rowIndex = 1; rowIndex <= rowsCount; rowIndex += 1)
        for (int columnIndex = 1; columnIndex <= columnsCount; columnIndex += 1)
          '$labelPrefix-${_rowLabel(rowIndex)}$columnIndex',
    };
    final List<db.WarehouseStorageBin> rows =
        await (_database.select(_database.warehouseStorageBins)..where(
              (db.$WarehouseStorageBinsTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.isDeleted.equals(false),
            ))
            .get();
    final bool exists = rows.any((db.WarehouseStorageBin row) {
      if (excludeGroupId != null && row.groupId == excludeGroupId) {
        return false;
      }
      return desiredCodes.contains(row.binCode.trim().toUpperCase());
    });
    if (exists) {
      throw StateError(
        'One of the generated zone labels already exists in this warehouse.',
      );
    }
  }

  String _resolveLabelPrefix({
    required String name,
    required String? labelPrefix,
  }) {
    final String cleanedPrefix = _cleanAlphaNumericUpper(labelPrefix);
    if (cleanedPrefix.isNotEmpty) {
      return cleanedPrefix.substring(0, min(12, cleanedPrefix.length));
    }
    final String cleanedName = _cleanAlphaNumericUpper(name);
    if (cleanedName.isNotEmpty) {
      return cleanedName.substring(0, min(6, cleanedName.length));
    }
    return 'BIN';
  }

  String _cleanAlphaNumericUpper(String? value) {
    return (value ?? '').toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]+'), '');
  }

  String _rowLabel(int rowIndex) {
    return String.fromCharCode(64 + max(rowIndex, 1));
  }

  List<db.WarehouseStorageBinsCompanion> _buildGroupBins({
    required String warehouseId,
    required String groupId,
    required String labelPrefix,
    required int rowsCount,
    required int columnsCount,
    required DateTime now,
    required String syncAction,
  }) {
    final List<db.WarehouseStorageBinsCompanion> bins =
        <db.WarehouseStorageBinsCompanion>[];
    for (int rowIndex = 1; rowIndex <= rowsCount; rowIndex += 1) {
      for (int columnIndex = 1; columnIndex <= columnsCount; columnIndex += 1) {
        final String cellLabel = _rowLabel(rowIndex) + columnIndex.toString();
        bins.add(
          db.WarehouseStorageBinsCompanion.insert(
            id: _localUuid(),
            warehouseId: warehouseId,
            groupId: groupId,
            rowIndex: Value(rowIndex),
            columnIndex: Value(columnIndex),
            cellLabel: cellLabel,
            binCode: '$labelPrefix-$cellLabel',
            isActive: const Value(true),
            packedItemCount: const Value(0),
            maxItemCount: const Value(100),
            currentProductVariantId: const Value(null),
            currentProductionOrderDetailId: const Value(null),
            note: const Value(null),
            createdAt: Value(now),
            updatedAt: Value(now),
            isDeleted: const Value(false),
            isSynced: const Value(false),
            syncAction: Value(syncAction),
            localUpdatedAt: Value(now),
          ),
        );
      }
    }
    return bins;
  }
}

class _WarehouseVariantSummary {
  const _WarehouseVariantSummary({required this.sku, required this.label});

  final String? sku;
  final String label;
}
