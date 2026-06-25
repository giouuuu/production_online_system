import 'package:drift/drift.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart'
    as db;

class MobileSyncStatusService {
  const MobileSyncStatusService({required db.AppLocalDatabase database})
    : _database = database;

  final db.AppLocalDatabase _database;

  Future<MobileSyncStatusSnapshot> loadSnapshot() async {
    final List<MobileSyncTableStat> tableStats = await _loadTableStats();

    return MobileSyncStatusSnapshot(
      tableStats: tableStats,
    );
  }

  Future<List<MobileSyncTableStat>> _loadTableStats() async {
    return <MobileSyncTableStat>[
      MobileSyncTableStat(
        label: 'Production Orders',
        tableName: 'production_orders',
        dirtyRowCount: await _countDirtyRows(
          _database.productionOrders,
          _database.productionOrders.id,
          _database.productionOrders.isSynced.equals(false),
        ),
      ),
      MobileSyncTableStat(
        label: 'Production Order Details',
        tableName: 'production_order_details',
        dirtyRowCount: await _countDirtyRows(
          _database.productionOrderDetails,
          _database.productionOrderDetails.id,
          _database.productionOrderDetails.isSynced.equals(false),
        ),
      ),
      MobileSyncTableStat(
        label: 'Production Items',
        tableName: 'production_items',
        dirtyRowCount: await _countDirtyRows(
          _database.productionItems,
          _database.productionItems.id,
          _database.productionItems.isSynced.equals(false),
        ),
      ),
      MobileSyncTableStat(
        label: 'Warehouse Lines',
        tableName: 'warehouse_lines',
        dirtyRowCount: await _countDirtyRows(
          _database.warehouseLines,
          _database.warehouseLines.id,
          _database.warehouseLines.isSynced.equals(false),
        ),
      ),
      MobileSyncTableStat(
        label: 'Warehouse Line Jobs',
        tableName: 'warehouse_line_jobs',
        dirtyRowCount: await _countDirtyRows(
          _database.warehouseLineJobs,
          _database.warehouseLineJobs.id,
          _database.warehouseLineJobs.isSynced.equals(false),
        ),
      ),
      MobileSyncTableStat(
        label: 'Production Stage Events',
        tableName: 'production_item_stage_events',
        dirtyRowCount: await _countDirtyRows(
          _database.productionItemStageEvents,
          _database.productionItemStageEvents.id,
          _database.productionItemStageEvents.isSynced.equals(false),
        ),
      ),
      MobileSyncTableStat(
        label: 'Rejected Panels',
        tableName: 'production_item_rejected_panels',
        dirtyRowCount: await _countDirtyRows(
          _database.productionItemRejectedPanels,
          _database.productionItemRejectedPanels.id,
          _database.productionItemRejectedPanels.isSynced.equals(false),
        ),
      ),
      MobileSyncTableStat(
        label: 'Panel Repairs',
        tableName: 'production_item_panel_repairs',
        dirtyRowCount: await _countDirtyRows(
          _database.productionItemPanelRepairs,
          _database.productionItemPanelRepairs.id,
          _database.productionItemPanelRepairs.isSynced.equals(false),
        ),
      ),
      MobileSyncTableStat(
        label: 'Packing Temp Bins',
        tableName: 'production_packing_temp_bins',
        dirtyRowCount: await _countDirtyRows(
          _database.productionPackingTempBins,
          _database.productionPackingTempBins.id,
          _database.productionPackingTempBins.isSynced.equals(false),
        ),
      ),
      MobileSyncTableStat(
        label: 'Storage Zone Groups',
        tableName: 'warehouse_storage_zone_groups',
        dirtyRowCount: await _countDirtyRows(
          _database.warehouseStorageZoneGroups,
          _database.warehouseStorageZoneGroups.id,
          _database.warehouseStorageZoneGroups.isSynced.equals(false),
        ),
      ),
      MobileSyncTableStat(
        label: 'Storage Bins',
        tableName: 'warehouse_storage_bins',
        dirtyRowCount: await _countDirtyRows(
          _database.warehouseStorageBins,
          _database.warehouseStorageBins.id,
          _database.warehouseStorageBins.isSynced.equals(false),
        ),
      ),
      MobileSyncTableStat(
        label: 'Bulk Entries',
        tableName: 'warehouse_bulk_entries',
        dirtyRowCount: await _countDirtyRows(
          _database.warehouseBulkEntries,
          _database.warehouseBulkEntries.id,
          _database.warehouseBulkEntries.isSynced.equals(false),
        ),
      ),
      MobileSyncTableStat(
        label: 'Inventory Events',
        tableName: 'warehouse_inventory_events',
        dirtyRowCount: await _countDirtyRows(
          _database.warehouseInventoryEvents,
          _database.warehouseInventoryEvents.id,
          _database.warehouseInventoryEvents.isSynced.equals(false),
        ),
      ),
      MobileSyncTableStat(
        label: 'Transfer Requests',
        tableName: 'cached_transfer_requests',
        dirtyRowCount: await _countDirtyRows(
          _database.cachedTransferRequests,
          _database.cachedTransferRequests.id,
          _database.cachedTransferRequests.isSynced.equals(false),
        ),
      ),
    ];
  }

  Future<int> _countDirtyRows<T extends Table, D>(
    TableInfo<T, D> table,
    Expression<Object> idColumn,
    Expression<bool> predicate,
  ) async {
    final Expression<int> countExpression = idColumn.count();
    final JoinedSelectStatement<T, D> query = _database.selectOnly(table)
      ..addColumns(<Expression<Object>>[countExpression])
      ..where(predicate);
    final int? count = await query
        .map((TypedResult row) => row.read(countExpression) ?? 0)
        .getSingleOrNull();
    return count ?? 0;
  }
}

class MobileSyncStatusSnapshot {
  const MobileSyncStatusSnapshot({required this.tableStats});

  final List<MobileSyncTableStat> tableStats;

  int get totalDirtyRows => tableStats.fold<int>(
    0,
    (int total, MobileSyncTableStat stat) => total + stat.dirtyRowCount,
  );
}

class MobileSyncTableStat {
  const MobileSyncTableStat({
    required this.label,
    required this.tableName,
    required this.dirtyRowCount,
  });

  final String label;
  final String tableName;
  final int dirtyRowCount;
}
