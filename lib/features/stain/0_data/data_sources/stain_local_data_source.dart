import 'package:drift/drift.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart'
    as db;
import 'package:production_inventory_system/features/stain/0_data/models/stain_item.dart';

class StainLocalDataSource {
  const StainLocalDataSource({required db.AppLocalDatabase database})
    : _database = database;

  final db.AppLocalDatabase _database;

  Future<List<StainItem>> fetchStainItems({required String warehouseId}) async {
    final List<db.ProductionItem> itemRows =
        await (_database.select(_database.productionItems)..where(
              (db.$ProductionItemsTable table) =>
                  table.warehouseId.equals(warehouseId) &
                  table.isStain.equals(true) &
                  table.isDeleted.equals(false),
            ))
            .get();
    if (itemRows.isEmpty) {
      return const <StainItem>[];
    }

    final Set<String> orderIds = itemRows
        .map((db.ProductionItem row) => row.productionOrderId)
        .toSet();
    final Set<String> detailIds = itemRows
        .map((db.ProductionItem row) => row.productionOrderDetailId)
        .toSet();

    final List<db.ProductionOrder> orderRows = await (_database
            .select(_database.productionOrders)
          ..where((db.$ProductionOrdersTable table) => table.id.isIn(orderIds)))
        .get();
    final List<db.ProductionOrderDetail> detailRows = await (_database
            .select(_database.productionOrderDetails)
          ..where(
            (db.$ProductionOrderDetailsTable table) => table.id.isIn(detailIds),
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
    final List<db.Product> productRows =
        await (_database.select(_database.products)..where(
              (db.$ProductsTable table) => table.id.isIn(productIds),
            ))
            .get();

    final Map<String, db.ProductionOrder> ordersById =
        <String, db.ProductionOrder>{
          for (final db.ProductionOrder row in orderRows) row.id: row,
        };
    final Map<String, db.ProductionOrderDetail> detailsById =
        <String, db.ProductionOrderDetail>{
          for (final db.ProductionOrderDetail row in detailRows) row.id: row,
        };
    final Map<String, db.ProductVariant> variantsById = <String, db.ProductVariant>{
      for (final db.ProductVariant row in variantRows) row.id: row,
    };
    final Map<String, db.Product> productsById = <String, db.Product>{
      for (final db.Product row in productRows) row.id: row,
    };

    final List<StainItem> items = itemRows.map((db.ProductionItem row) {
      final db.ProductionOrder? order = ordersById[row.productionOrderId];
      final db.ProductionOrderDetail? detail =
          detailsById[row.productionOrderDetailId];
      final db.ProductVariant? variant = detail == null
          ? null
          : variantsById[detail.productVariantId];
      final db.Product? product = variant == null
          ? null
          : productsById[variant.productId];

      return StainItem(
        id: row.id,
        poNumber: order?.poNumber ?? 'Unknown PO',
        lineNumber: detail?.lineNumber,
        productName: product?.productName ?? 'Unknown product',
        sku: variant?.sku ?? 'No SKU',
        unitNumber: row.unitNumber,
        serialCode: row.serialCode,
        reason: row.stainReason,
        status: row.status,
        currentStageName: row.currentStageName,
        taggedAt: row.stainTaggedAt,
      );
    }).toList(growable: false)
      ..sort((StainItem left, StainItem right) {
        final DateTime leftDate =
            left.taggedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final DateTime rightDate =
            right.taggedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return rightDate.compareTo(leftDate);
      });

    return items;
  }
}
