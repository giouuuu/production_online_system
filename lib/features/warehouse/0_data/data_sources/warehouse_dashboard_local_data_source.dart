import 'package:drift/drift.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart'
    as db;
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_dashboard_snapshot.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_line_job_record.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_production_stage_option.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

class WarehouseDashboardLocalDataSource {
  const WarehouseDashboardLocalDataSource({
    required db.AppLocalDatabase database,
  }) : _database = database;

  final db.AppLocalDatabase _database;

  Future<WarehouseDashboardSnapshot> fetchWarehouseDashboardSnapshot({
    required String warehouseId,
    required WarehouseSummary? selectedWarehouse,
  }) async {
    final int productCount =
        await (_database.select(_database.inventoryStockEntries)..where(
              (db.$InventoryStockEntriesTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .get()
            .then((List<db.InventoryStockEntry> rows) => rows.length);
    final int warehouseLineCount =
        await (_database.select(_database.warehouseLines)..where(
              (db.$WarehouseLinesTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.isDeleted.equals(false),
            ))
            .get()
            .then((List<db.WarehouseLine> rows) => rows.length);
    final List<db.WarehouseStorageZoneGroup> openBinGroups =
        await (_database.select(_database.warehouseStorageZoneGroups)..where(
              (db.$WarehouseStorageZoneGroupsTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.zoneType.equals('open_bin') &
                  table.isDeleted.equals(false),
            ))
            .get();
    final int openBinCount = openBinGroups.isEmpty
        ? 0
        : await (_database.select(_database.warehouseStorageBins)..where(
                (db.$WarehouseStorageBinsTable table) =>
                    table.groupId.isIn(
                      openBinGroups
                          .map((db.WarehouseStorageZoneGroup row) => row.id)
                          .toList(growable: false),
                    ) &
                    table.isDeleted.equals(false),
              ))
              .get()
              .then((List<db.WarehouseStorageBin> rows) => rows.length);
    final int productionOrderCount =
        await (_database.select(_database.productionOrders)..where(
              (db.$ProductionOrdersTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .get()
            .then((List<db.ProductionOrder> rows) => rows.length);

    return WarehouseDashboardSnapshot(
      id: warehouseId,
      code: selectedWarehouse?.code ?? '',
      name: selectedWarehouse?.name ?? 'Warehouse',
      isActive: selectedWarehouse?.isActive ?? true,
      createdAt: null,
      xCoordinate: null,
      yCoordinate: null,
      productCount: productCount,
      warehouseLineCount: warehouseLineCount,
      openBinCount: openBinCount,
      productionOrderCount: productionOrderCount,
      notificationCount: 0,
      deviceCount: 0,
    );
  }

  Future<WarehouseLineJobsResult> fetchWarehouseLineJobs({
    required String warehouseId,
  }) async {
    final List<db.WarehouseLineJob> lineJobRows =
        await (_database.select(_database.warehouseLineJobs)..where(
              (db.$WarehouseLineJobsTable table) =>
                  table.warehouseId.equals(warehouseId),
            ))
            .get();
    if (lineJobRows.isEmpty) {
      return const WarehouseLineJobsResult(
        records: <WarehouseLineJobRecord>[],
        isAvailable: true,
      );
    }

    final Set<String> orderIds = lineJobRows
        .map((db.WarehouseLineJob row) => row.productionOrderId)
        .toSet();
    final Set<String> detailIds = lineJobRows
        .map((db.WarehouseLineJob row) => row.productionOrderDetailId)
        .toSet();

    final List<db.ProductionOrder> orderRows =
        await (_database.select(_database.productionOrders)..where(
              (db.$ProductionOrdersTable table) => table.id.isIn(orderIds),
            ))
            .get();
    final List<db.ProductionOrderDetail> detailRows =
        await (_database.select(_database.productionOrderDetails)..where(
              (db.$ProductionOrderDetailsTable table) =>
                  table.id.isIn(detailIds),
            ))
            .get();
    final Set<String> variantIds = detailRows
        .map((db.ProductionOrderDetail row) => row.productVariantId)
        .toSet();
    final List<db.ProductVariant> variantRows =
        await (_database.select(_database.productVariants)..where(
              (db.$ProductVariantsTable table) => table.id.isIn(variantIds),
            ))
            .get();
    final Set<String> productIds = variantRows
        .map((db.ProductVariant row) => row.productId)
        .toSet();
    final List<db.Product> productRows = await (_database.select(
      _database.products,
    )..where((db.$ProductsTable table) => table.id.isIn(productIds))).get();

    final Map<String, db.ProductionOrder> ordersById =
        <String, db.ProductionOrder>{
          for (final db.ProductionOrder row in orderRows) row.id: row,
        };
    final Map<String, db.ProductionOrderDetail> detailsById =
        <String, db.ProductionOrderDetail>{
          for (final db.ProductionOrderDetail row in detailRows) row.id: row,
        };
    final Map<String, db.ProductVariant> variantsById =
        <String, db.ProductVariant>{
          for (final db.ProductVariant row in variantRows) row.id: row,
        };
    final Map<String, db.Product> productsById = <String, db.Product>{
      for (final db.Product row in productRows) row.id: row,
    };

    final List<WarehouseLineJobRecord> records =
        lineJobRows
            .map((db.WarehouseLineJob row) {
              final db.ProductionOrder? order =
                  ordersById[row.productionOrderId];
              final db.ProductionOrderDetail? detail =
                  detailsById[row.productionOrderDetailId];
              final db.ProductVariant? variant = detail == null
                  ? null
                  : variantsById[detail.productVariantId];
              final db.Product? product = variant == null
                  ? null
                  : productsById[variant.productId];
              return WarehouseLineJobRecord(
                id: row.id,
                warehouseId: row.warehouseId,
                warehouseLineId: row.warehouseLineId,
                productionOrderId: row.productionOrderId,
                productionOrderDetailId: row.productionOrderDetailId,
                poNumber: order?.poNumber ?? 'Unknown PO',
                customerName: order?.customerName ?? 'Unknown customer',
                dueDate: order?.dueDate,
                lineNumber: detail?.lineNumber ?? 0,
                quantity: row.quantity,
                sku: variant?.sku,
                productName: product?.productName,
                productCode: product?.productCode,
                variantLabel: _variantLabel(variant),
                stageCode: row.stageCode,
                stageName: row.stageName,
                stageStatus: row.stageStatus,
                startedAt: row.startedAt,
                completedAt: row.completedAt,
                status: row.status,
              );
            })
            .toList(growable: false)
          ..sort((WarehouseLineJobRecord left, WarehouseLineJobRecord right) {
            final DateTime leftDate =
                left.startedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            final DateTime rightDate =
                right.startedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            return rightDate.compareTo(leftDate);
          });

    return WarehouseLineJobsResult(records: records, isAvailable: true);
  }

  Future<List<WarehouseProductionStageOption>>
  fetchActiveProductionStages() async {
    final List<db.ProductionStage> rows =
        await (_database.select(_database.productionStages)..where(
              (db.$ProductionStagesTable table) => table.isActive.equals(true),
            ))
            .get();
    rows.sort((db.ProductionStage left, db.ProductionStage right) {
      return left.name.toLowerCase().compareTo(right.name.toLowerCase());
    });

    return rows
        .map(
          (db.ProductionStage row) => WarehouseProductionStageOption(
            id: row.id,
            code: row.code,
            name: row.name,
          ),
        )
        .toList(growable: false);
  }

  String _variantLabel(db.ProductVariant? variant) {
    if (variant == null) {
      return '';
    }
    return <String>[
      variant.sku,
      variant.color,
      variant.size,
      variant.unit,
    ].where((String value) => value.trim().isNotEmpty).join(' / ');
  }
}
