import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_local_database.g.dart';

mixin OfflineSyncColumns on Table {
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();
  TextColumn get syncAction => text().nullable()();
  DateTimeColumn get localUpdatedAt =>
      dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get lastSyncedAt => dateTime().nullable()();
}

class RememberedCredentials extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get email => text()();
  TextColumn get password => text()();
  DateTimeColumn get updatedAt => dateTime()();
}

class CachedAccounts extends Table {
  TextColumn get accountId => text()();
  TextColumn get email => text().nullable()();
  TextColumn get firstName => text().nullable()();
  TextColumn get middleName => text().nullable()();
  TextColumn get lastName => text().nullable()();
  TextColumn get selectedWarehouseId => text().nullable()();
  DateTimeColumn get lastSyncedAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{accountId};
}

class CachedAccountPins extends Table {
  TextColumn get accountId => text()();
  TextColumn get pinHash => text()();
  TextColumn get pinSalt => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{accountId};
}

class CachedWarehouses extends Table {
  TextColumn get accountId => text()();
  TextColumn get warehouseId => text()();
  TextColumn get code => text()();
  TextColumn get name => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get membershipStatus =>
      text().withDefault(const Constant('active'))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{
    accountId,
    warehouseId,
  };
}

class CachedRouteAccess extends Table {
  TextColumn get accountId => text()();
  TextColumn get warehouseId => text()();
  TextColumn get routeLocation => text()();
  BoolColumn get canView => boolean().withDefault(const Constant(false))();
  BoolColumn get canCreate => boolean().withDefault(const Constant(false))();
  BoolColumn get canUpdate => boolean().withDefault(const Constant(false))();
  BoolColumn get canDelete => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{
    accountId,
    warehouseId,
    routeLocation,
  };
}

class SyncCheckpoints extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text()();
  TextColumn get warehouseId => text().nullable()();
  TextColumn get checkpointKey => text()();
  DateTimeColumn get lastSyncedAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ProductionSyncQueue extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text()();
  TextColumn get warehouseId => text()();
  TextColumn get actionType => text()();
  TextColumn get entityId => text().nullable()();
  TextColumn get payloadJson => text()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get syncedAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ProductCategories extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get normalizedName => text().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class Products extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get productCode => text()();
  TextColumn get productName => text()();
  TextColumn get category => text().nullable()();
  TextColumn get brand => text().nullable()();
  TextColumn get description => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();
  TextColumn get warehouseId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ProductVariants extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get productId => text()();
  TextColumn get sku => text()();
  TextColumn get color => text()();
  TextColumn get size => text()();
  TextColumn get unit => text().withDefault(const Constant('pcs'))();
  RealColumn get costPrice => real().withDefault(const Constant(0))();
  RealColumn get sellingPrice => real().withDefault(const Constant(0))();
  IntColumn get reorderLevel => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class InventoryStockEntries extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get variantId => text()();
  TextColumn get warehouseId => text()();
  IntColumn get quantityOnHand => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get updatedBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ProductionStages extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get code => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ProductProductionStages extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get productId => text()();
  TextColumn get stageId => text()();
  IntColumn get sortOrder => integer()();
  BoolColumn get isRequired => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ProductCategoryPanels extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get productCategoryId => text()();
  TextColumn get panelCode => text()();
  TextColumn get panelName => text()();
  IntColumn get sortOrder => integer()();
  BoolColumn get isRequired => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class Sizes extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get name => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get prefix => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class Colors extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get name => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class Fabrics extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get name => text()();
  RealColumn get gsm => real().withDefault(const Constant(0))();
  TextColumn get note => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class FabricTypes extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get fabricId => text()();
  TextColumn get colorId => text()();
  RealColumn get quantity => real().withDefault(const Constant(0))();
  RealColumn get quantityWarning => real().withDefault(const Constant(0))();
  TextColumn get note => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ProductionOrders extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get poNumber => text()();
  TextColumn get customerReference => text().nullable()();
  TextColumn get customerName => text()();
  TextColumn get priority => text().withDefault(const Constant('Normal'))();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  DateTimeColumn get dueDate => dateTime()();
  TextColumn get notes => text().nullable()();
  IntColumn get totalQuantity => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();
  TextColumn get assignedStage => text().nullable()();
  TextColumn get warehouseId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ProductionOrderDetails extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get productionOrderId => text()();
  IntColumn get lineNumber => integer()();
  TextColumn get productVariantId => text()();
  IntColumn get requestedQuantity => integer().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();
  TextColumn get assignedStage => text().nullable()();
  TextColumn get stageStatus => text().nullable()();
  TextColumn get warehouseLineId => text().nullable()();
  TextColumn get currentStageId => text().nullable()();
  TextColumn get currentStageCode => text().nullable()();
  TextColumn get currentStageStatus => text().nullable()();
  BoolColumn get isClosedShort =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get closedShortAt => dateTime().nullable()();
  TextColumn get closedShortBy => text().nullable()();
  IntColumn get packedQuantity => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class WarehouseLines extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get warehouseId => text()();
  TextColumn get name => text()();
  TextColumn get productionStageId => text().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ProductionItems extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get productionOrderId => text()();
  TextColumn get productionOrderDetailId => text()();
  TextColumn get productVariantId => text()();
  IntColumn get unitNumber => integer()();
  TextColumn get currentStageId => text().nullable()();
  TextColumn get currentStageCode => text().nullable()();
  TextColumn get currentStageName => text().nullable()();
  TextColumn get warehouseLineId => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  BoolColumn get isHold => boolean().withDefault(const Constant(false))();
  TextColumn get holdReason => text().nullable()();
  DateTimeColumn get heldAt => dateTime().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();
  TextColumn get warehouseId => text().nullable()();
  IntColumn get currentStageSortOrder => integer().nullable()();
  TextColumn get serialCode => text().nullable()();
  BoolColumn get isRedo => boolean().withDefault(const Constant(false))();
  IntColumn get redoCount => integer().withDefault(const Constant(0))();
  TextColumn get lastQcResult => text().nullable()();
  DateTimeColumn get rejectedAt => dateTime().nullable()();
  BoolColumn get isStain => boolean().withDefault(const Constant(false))();
  TextColumn get stainReason => text().nullable()();
  DateTimeColumn get stainTaggedAt => dateTime().nullable()();
  TextColumn get redoReturnTargetStageId => text().nullable()();
  TextColumn get redoReturnTargetStageCode => text().nullable()();
  TextColumn get redoReturnTargetStageName => text().nullable()();
  IntColumn get redoReturnTargetStageSortOrder => integer().nullable()();
  TextColumn get rejectReason => text().nullable()();
  TextColumn get rejectedStageId => text().nullable()();
  TextColumn get rejectedStageCode => text().nullable()();
  TextColumn get rejectedStageName => text().nullable()();
  TextColumn get rejectedBy => text().nullable()();
  TextColumn get rejectionStatus => text().nullable()();
  TextColumn get rejectionResolutionNote => text().nullable()();
  TextColumn get sourceProductionItemId => text().nullable()();
  TextColumn get inventoryOrigin =>
      text().withDefault(const Constant('production'))();
  TextColumn get manualInventoryNote => text().nullable()();
  TextColumn get manualInventoryAddedBy => text().nullable()();
  DateTimeColumn get manualInventoryAddedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class WarehouseLineJobs extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get warehouseId => text()();
  TextColumn get warehouseLineId => text()();
  TextColumn get productionOrderId => text()();
  TextColumn get productionOrderDetailId => text()();
  TextColumn get stageCode => text().nullable()();
  TextColumn get stageName => text().nullable()();
  TextColumn get stageStatus => text().nullable()();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  DateTimeColumn get startedAt => dateTime().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  TextColumn get status => text().withDefault(const Constant('active'))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ProductionItemStageEvents extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get productionItemId => text()();
  TextColumn get productionOrderId => text()();
  TextColumn get productionOrderDetailId => text()();
  TextColumn get warehouseId => text().nullable()();
  TextColumn get warehouseLineId => text().nullable()();
  TextColumn get fromStageId => text().nullable()();
  TextColumn get fromStageCode => text().nullable()();
  TextColumn get fromStageName => text().nullable()();
  TextColumn get toStageId => text().nullable()();
  TextColumn get toStageCode => text().nullable()();
  TextColumn get toStageName => text().nullable()();
  TextColumn get eventType => text()();
  TextColumn get eventResult => text().nullable()();
  TextColumn get reason => text().nullable()();
  TextColumn get metadata => text().withDefault(const Constant('{}'))();
  TextColumn get actorUserId => text().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ProductionItemRejectedPanels extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get productionItemId => text()();
  TextColumn get productCategoryPanelId => text().nullable()();
  TextColumn get panelCode => text()();
  TextColumn get panelName => text()();
  TextColumn get problemNote => text().nullable()();
  TextColumn get severity => text().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ProductionItemPanelRepairs extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get recoveredProductionItemId => text()();
  TextColumn get donorProductionItemId => text()();
  TextColumn get productCategoryPanelId => text().nullable()();
  TextColumn get panelKey => text()();
  TextColumn get panelCode => text()();
  TextColumn get panelName => text()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ProductionPackingTempBins extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get warehouseId => text()();
  TextColumn get productionOrderId => text().nullable()();
  TextColumn get productionOrderDetailId => text()();
  TextColumn get productVariantId => text()();
  TextColumn get tempBinCode => text()();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('active'))();
  DateTimeColumn get lastScannedAt => dateTime().nullable()();
  TextColumn get lastScannedBy => text().nullable()();
  TextColumn get transferredOpenBinId => text().nullable()();
  DateTimeColumn get transferredAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class WarehouseStorageZoneGroups extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get warehouseId => text()();
  TextColumn get zoneType => text()();
  TextColumn get name => text()();
  TextColumn get labelPrefix => text().nullable()();
  IntColumn get rowsCount => integer().withDefault(const Constant(0))();
  IntColumn get columnsCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class WarehouseStorageBins extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get warehouseId => text()();
  TextColumn get groupId => text()();
  IntColumn get rowIndex => integer().withDefault(const Constant(0))();
  IntColumn get columnIndex => integer().withDefault(const Constant(0))();
  TextColumn get cellLabel => text()();
  TextColumn get binCode => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get packedItemCount => integer().withDefault(const Constant(0))();
  IntColumn get maxItemCount => integer().withDefault(const Constant(0))();
  TextColumn get currentProductVariantId => text().nullable()();
  TextColumn get currentProductionOrderDetailId => text().nullable()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class WarehouseBulkEntries extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get warehouseId => text()();
  TextColumn get bulkBinId => text()();
  TextColumn get sourceOpenBinId => text().nullable()();
  TextColumn get productVariantId => text()();
  TextColumn get productionOrderDetailId => text().nullable()();
  TextColumn get entryCode => text()();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('active'))();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class WarehouseInventoryEvents extends Table with OfflineSyncColumns {
  TextColumn get id => text()();
  TextColumn get warehouseId => text()();
  TextColumn get eventType => text()();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  TextColumn get productionOrderId => text().nullable()();
  TextColumn get fromZoneType => text().nullable()();
  TextColumn get fromTempBinId => text().nullable()();
  TextColumn get fromBinId => text().nullable()();
  TextColumn get fromLabel => text().nullable()();
  TextColumn get toZoneType => text().nullable()();
  TextColumn get toBinId => text().nullable()();
  TextColumn get toBulkEntryId => text().nullable()();
  TextColumn get toLabel => text().nullable()();
  TextColumn get productVariantId => text().nullable()();
  TextColumn get productionOrderDetailId => text().nullable()();
  TextColumn get productionItemIdsJson => text().nullable()();
  TextColumn get metadataJson => text().nullable()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class CachedTransferRequests extends Table {
  TextColumn get id => text()();
  TextColumn get serverId => text().nullable()();
  TextColumn get requestCode => text()();
  TextColumn get fromWarehouseId => text()();
  TextColumn get toWarehouseId => text()();
  TextColumn get fromWarehouseName => text()();
  TextColumn get toWarehouseName => text()();
  TextColumn get status => text().withDefault(const Constant('open'))();
  TextColumn get notes => text().nullable()();
  BoolColumn get isSynced => boolean().withDefault(const Constant(true))();
  TextColumn get syncError => text().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get detailCachedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class CachedTransferRequestItems extends Table {
  TextColumn get id => text()();
  TextColumn get serverId => text().nullable()();
  TextColumn get transferRequestId => text()();
  TextColumn get productVariantId => text()();
  TextColumn get sku => text()();
  TextColumn get itemName => text()();
  TextColumn get uom => text().nullable()();
  IntColumn get qtyRequested => integer().withDefault(const Constant(0))();
  IntColumn get qtyApproved => integer().withDefault(const Constant(0))();
  IntColumn get qtyDispatched => integer().withDefault(const Constant(0))();
  IntColumn get qtyReceived => integer().withDefault(const Constant(0))();
  IntColumn get onHandInBulkAndPick =>
      integer().withDefault(const Constant(0))();
  IntColumn get reservedForTransfer =>
      integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class CachedTransferRequestEvents extends Table {
  TextColumn get id => text()();
  TextColumn get serverId => text().nullable()();
  TextColumn get transferRequestId => text()();
  TextColumn get eventType => text()();
  TextColumn get eventTitle => text()();
  TextColumn get eventDetail => text().nullable()();
  TextColumn get actorName => text().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class CachedInventoryTransferMovements extends Table {
  TextColumn get id => text()();
  TextColumn get serverId => text().nullable()();
  TextColumn get transferRequestId => text()();
  TextColumn get warehouseId => text()();
  TextColumn get warehouseName => text()();
  TextColumn get movementType => text()();
  DateTimeColumn get movedAt => dateTime().nullable()();
  TextColumn get sku => text()();
  TextColumn get itemName => text()();
  IntColumn get quantity => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class TransferIdMappings extends Table {
  TextColumn get localTransferId => text()();
  TextColumn get serverTransferId => text()();
  TextColumn get requestCode => text()();
  DateTimeColumn get syncedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{localTransferId};
}

class TransferSyncQueue extends Table {
  TextColumn get opId => text()();
  TextColumn get accountId => text()();
  TextColumn get warehouseId => text()();
  TextColumn get transferLocalId => text()();
  TextColumn get actionType => text()();
  TextColumn get payloadJson => text()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get errorMessage => text().nullable()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get syncedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{opId};
}

@DriftDatabase(
  tables: <Type>[
    RememberedCredentials,
    CachedAccounts,
    CachedAccountPins,
    CachedWarehouses,
    CachedRouteAccess,
    SyncCheckpoints,
    ProductionSyncQueue,
    ProductCategories,
    Products,
    ProductVariants,
    ProductCategoryPanels,
    Sizes,
    Colors,
    Fabrics,
    FabricTypes,
    InventoryStockEntries,
    ProductionStages,
    ProductProductionStages,
    ProductionOrders,
    ProductionOrderDetails,
    WarehouseLines,
    ProductionItems,
    WarehouseLineJobs,
    ProductionItemStageEvents,
    ProductionItemRejectedPanels,
    ProductionItemPanelRepairs,
    ProductionPackingTempBins,
    WarehouseStorageZoneGroups,
    WarehouseStorageBins,
    WarehouseBulkEntries,
    WarehouseInventoryEvents,
    CachedTransferRequests,
    CachedTransferRequestItems,
    CachedTransferRequestEvents,
    CachedInventoryTransferMovements,
    TransferIdMappings,
    TransferSyncQueue,
  ],
)
class AppLocalDatabase extends _$AppLocalDatabase {
  AppLocalDatabase() : super(_openConnection());
  AppLocalDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 16;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await m.createTable(productCategories);
        await m.createTable(products);
        await m.createTable(productVariants);
        await m.createTable(inventoryStockEntries);
        await m.createTable(productionStages);
        await m.createTable(productProductionStages);
        await m.createTable(productionOrders);
        await m.createTable(productionOrderDetails);
        await m.createTable(warehouseLines);
        await m.createTable(productionItems);
        await m.createTable(warehouseLineJobs);
        await m.createTable(productionItemStageEvents);
      }
      if (from < 3) {
        await m.createTable(cachedAccounts);
        await m.createTable(cachedAccountPins);
        await m.createTable(cachedWarehouses);
        await m.createTable(cachedRouteAccess);
        await m.createTable(syncCheckpoints);
      }
      if (from >= 3 && from < 4) {
        await m.addColumn(cachedAccounts, cachedAccounts.email);
        await m.createTable(cachedAccountPins);
      }
      if (from < 5) {
        await m.addColumn(warehouseLines, warehouseLines.productionStageId);
      }
      if (from < 6) {
        await m.createTable(productionSyncQueue);
      }
      if (from < 7) {
        await m.createTable(productionPackingTempBins);
      }
      if (from < 8) {
        await m.createTable(warehouseStorageZoneGroups);
        await m.createTable(warehouseStorageBins);
        await m.createTable(warehouseBulkEntries);
      }
      if (from >= 2 && from < 9) {
        await m.addColumn(
          productionOrderDetails,
          productionOrderDetails.requestedQuantity,
        );
        await m.addColumn(
          productionOrderDetails,
          productionOrderDetails.isClosedShort,
        );
        await m.addColumn(
          productionOrderDetails,
          productionOrderDetails.closedShortAt,
        );
        await m.addColumn(
          productionOrderDetails,
          productionOrderDetails.closedShortBy,
        );
        await m.addColumn(
          productionOrderDetails,
          productionOrderDetails.packedQuantity,
        );
        await customStatement('''
          update production_order_details
          set
            requested_quantity = coalesce(planned_quantity, quantity, requested_quantity, 0),
            packed_quantity = coalesce(completed_quantity, packed_quantity, 0),
            is_closed_short = case
              when lower(coalesce(stage_status, current_stage_status, '')) = 'closed_short'
              then 1
              else coalesce(is_closed_short, 0)
            end
        ''');

        await m.addColumn(
          productionItems,
          productionItems.redoReturnTargetStageId,
        );
        await m.addColumn(
          productionItems,
          productionItems.redoReturnTargetStageCode,
        );
        await m.addColumn(
          productionItems,
          productionItems.redoReturnTargetStageName,
        );
        await m.addColumn(
          productionItems,
          productionItems.redoReturnTargetStageSortOrder,
        );
        await m.addColumn(productionItems, productionItems.rejectReason);
        await m.addColumn(productionItems, productionItems.rejectedStageId);
        await m.addColumn(productionItems, productionItems.rejectedStageCode);
        await m.addColumn(productionItems, productionItems.rejectedStageName);
        await m.addColumn(productionItems, productionItems.rejectedBy);
        await m.addColumn(productionItems, productionItems.rejectionStatus);
        await m.addColumn(
          productionItems,
          productionItems.rejectionResolutionNote,
        );
        await m.addColumn(
          productionItems,
          productionItems.sourceProductionItemId,
        );
        await m.addColumn(productionItems, productionItems.inventoryOrigin);
        await m.addColumn(productionItems, productionItems.manualInventoryNote);
        await m.addColumn(
          productionItems,
          productionItems.manualInventoryAddedBy,
        );
        await m.addColumn(
          productionItems,
          productionItems.manualInventoryAddedAt,
        );
      }
      if (from < 10) {
        await m.createTable(productCategoryPanels);
        await m.createTable(sizes);
        await m.createTable(colors);
        await m.createTable(fabrics);
        await m.createTable(fabricTypes);
        await m.createTable(productionItemRejectedPanels);
        await m.createTable(productionItemPanelRepairs);
      }
      if (from < 11) {
        await m.createTable(warehouseInventoryEvents);
      }
      if (from < 12) {
        await m.addColumn(
          warehouseInventoryEvents,
          warehouseInventoryEvents.productionOrderId,
        );
        await m.addColumn(
          warehouseInventoryEvents,
          warehouseInventoryEvents.fromLabel,
        );
        await m.addColumn(
          warehouseInventoryEvents,
          warehouseInventoryEvents.toLabel,
        );
        await m.addColumn(
          warehouseInventoryEvents,
          warehouseInventoryEvents.metadataJson,
        );
      }
      if (from < 13) {
        await m.createTable(cachedTransferRequests);
        await m.createTable(cachedTransferRequestItems);
        await m.createTable(cachedTransferRequestEvents);
        await m.createTable(cachedInventoryTransferMovements);
      }
      if (from < 14) {
        await customStatement(
          'alter table production_packing_temp_bins add column quantity integer not null default 0;',
        );
        await customStatement(
          'alter table production_packing_temp_bins add column last_scanned_at integer null;',
        );
        await customStatement(
          'alter table production_packing_temp_bins add column last_scanned_by text null;',
        );
        await customStatement(
          'drop table if exists production_packing_temp_bin_items;',
        );
        await customStatement(
          'alter table production_items drop column open_bin_id;',
        );
        await customStatement(
          'alter table production_items drop column packed_into_open_bin_at;',
        );
        await customStatement(
          'alter table production_items drop column bulk_entry_id;',
        );
        await customStatement(
          'alter table production_items drop column packing_staged_at;',
        );
        await customStatement(
          'alter table production_items drop column packing_staged_by;',
        );
        await customStatement(
          'alter table production_items drop column packing_staging_key;',
        );
        await customStatement(
          'alter table production_items drop column packing_staging_code;',
        );
      }
      if (from < 15) {
        await m.addColumn(
          warehouseBulkEntries,
          warehouseBulkEntries.sourceOpenBinId,
        );
        await m.addColumn(
          warehouseBulkEntries,
          warehouseBulkEntries.productionOrderDetailId,
        );
        await m.addColumn(warehouseBulkEntries, warehouseBulkEntries.note);
        await m.addColumn(warehouseBulkEntries, warehouseBulkEntries.updatedAt);
        await m.addColumn(warehouseBulkEntries, warehouseBulkEntries.createdBy);
      }
      if (from < 16) {
        await m.addColumn(
          cachedTransferRequests,
          cachedTransferRequests.serverId,
        );
        await m.addColumn(
          cachedTransferRequests,
          cachedTransferRequests.isSynced,
        );
        await m.addColumn(
          cachedTransferRequests,
          cachedTransferRequests.syncError,
        );
        await m.addColumn(
          cachedTransferRequestItems,
          cachedTransferRequestItems.serverId,
        );
        await m.addColumn(
          cachedTransferRequestEvents,
          cachedTransferRequestEvents.serverId,
        );
        await m.addColumn(
          cachedInventoryTransferMovements,
          cachedInventoryTransferMovements.serverId,
        );
        await m.createTable(transferIdMappings);
        await m.createTable(transferSyncQueue);
      }
    },
  );

  Future<RememberedCredential?> loadRememberedCredentials() {
    return (select(rememberedCredentials)
          ..orderBy(<OrderingTerm Function($RememberedCredentialsTable)>[
            ($RememberedCredentialsTable table) =>
                OrderingTerm.desc(table.updatedAt),
          ])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> saveRememberedCredentials({
    required String email,
    required String passwordHash,
  }) async {
    await transaction(() async {
      await delete(rememberedCredentials).go();
      await into(rememberedCredentials).insert(
        RememberedCredentialsCompanion.insert(
          email: email.trim(),
          password: passwordHash,
          updatedAt: DateTime.now(),
        ),
      );
    });
  }

  Future<void> clearRememberedCredentials() {
    return delete(rememberedCredentials).go();
  }

  Future<void> saveCachedAccount({
    required String accountId,
    required String? email,
    required String? firstName,
    required String? middleName,
    required String? lastName,
    required String? selectedWarehouseId,
    required DateTime? lastSyncedAt,
  }) {
    return into(cachedAccounts).insertOnConflictUpdate(
      CachedAccountsCompanion.insert(
        accountId: accountId,
        email: Value(email),
        firstName: Value(firstName),
        middleName: Value(middleName),
        lastName: Value(lastName),
        selectedWarehouseId: Value(selectedWarehouseId),
        lastSyncedAt: Value(lastSyncedAt),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<List<CachedAccount>> loadCachedAccounts() {
    return (select(cachedAccounts)
          ..orderBy(<OrderingTerm Function($CachedAccountsTable)>[
            ($CachedAccountsTable table) => OrderingTerm.desc(table.updatedAt),
          ]))
        .get();
  }

  Future<CachedAccount?> loadCachedAccount(String accountId) {
    return (select(cachedAccounts)..where(
          ($CachedAccountsTable table) => table.accountId.equals(accountId),
        ))
        .getSingleOrNull();
  }

  Future<CachedAccount?> loadCachedAccountByEmail(String email) {
    final String normalizedEmail = email.trim().toLowerCase();
    return (select(cachedAccounts)..where(
          ($CachedAccountsTable table) =>
              table.email.lower().equals(normalizedEmail),
        ))
        .getSingleOrNull();
  }

  Future<CachedAccountPin?> loadCachedAccountPin(String accountId) {
    return (select(cachedAccountPins)..where(
          ($CachedAccountPinsTable table) => table.accountId.equals(accountId),
        ))
        .getSingleOrNull();
  }

  Future<void> saveCachedAccountPin({
    required String accountId,
    required String pinHash,
    required String pinSalt,
  }) {
    return into(cachedAccountPins).insertOnConflictUpdate(
      CachedAccountPinsCompanion.insert(
        accountId: accountId,
        pinHash: pinHash,
        pinSalt: pinSalt,
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> replaceCachedWarehouses({
    required String accountId,
    required List<CachedWarehousesCompanion> warehouses,
  }) async {
    await transaction(() async {
      await (delete(cachedWarehouses)..where(
            ($CachedWarehousesTable table) => table.accountId.equals(accountId),
          ))
          .go();
      if (warehouses.isNotEmpty) {
        await batch((Batch batch) {
          batch.insertAll(cachedWarehouses, warehouses);
        });
      }
    });
  }

  Future<List<CachedWarehouse>> loadCachedWarehouses(String accountId) {
    return (select(cachedWarehouses)
          ..where(
            ($CachedWarehousesTable table) => table.accountId.equals(accountId),
          )
          ..orderBy(<OrderingTerm Function($CachedWarehousesTable)>[
            ($CachedWarehousesTable table) => OrderingTerm.asc(table.name),
          ]))
        .get();
  }

  Future<void> replaceCachedRouteAccess({
    required String accountId,
    required String warehouseId,
    required List<CachedRouteAccessCompanion> accessRows,
  }) async {
    await transaction(() async {
      await (delete(cachedRouteAccess)..where(
            ($CachedRouteAccessTable table) =>
                table.accountId.equals(accountId) &
                table.warehouseId.equals(warehouseId),
          ))
          .go();
      if (accessRows.isNotEmpty) {
        await batch((Batch batch) {
          batch.insertAll(cachedRouteAccess, accessRows);
        });
      }
    });
  }

  Future<List<CachedRouteAccessData>> loadCachedRouteAccess({
    required String accountId,
    required String warehouseId,
  }) {
    return (select(cachedRouteAccess)
          ..where(
            ($CachedRouteAccessTable table) =>
                table.accountId.equals(accountId) &
                table.warehouseId.equals(warehouseId),
          )
          ..orderBy(<OrderingTerm Function($CachedRouteAccessTable)>[
            ($CachedRouteAccessTable table) =>
                OrderingTerm.asc(table.routeLocation),
          ]))
        .get();
  }

  Future<void> saveSyncCheckpoint({
    required String accountId,
    required String checkpointKey,
    required String? warehouseId,
    required DateTime? lastSyncedAt,
  }) {
    final String normalizedWarehouseId = warehouseId?.trim() ?? '';
    return into(syncCheckpoints).insertOnConflictUpdate(
      SyncCheckpointsCompanion.insert(
        id: '$accountId|$checkpointKey|${normalizedWarehouseId.isEmpty ? 'global' : normalizedWarehouseId}',
        accountId: accountId,
        warehouseId: Value(
          normalizedWarehouseId.isEmpty ? null : normalizedWarehouseId,
        ),
        checkpointKey: checkpointKey,
        lastSyncedAt: Value(lastSyncedAt),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<DateTime?> loadSyncCheckpoint({
    required String accountId,
    required String checkpointKey,
    required String? warehouseId,
  }) async {
    final String normalizedWarehouseId = warehouseId?.trim() ?? '';
    final SyncCheckpoint? checkpoint =
        await (select(syncCheckpoints)..where(
              ($SyncCheckpointsTable table) =>
                  table.accountId.equals(accountId) &
                  table.checkpointKey.equals(checkpointKey) &
                  (normalizedWarehouseId.isEmpty
                      ? table.warehouseId.isNull()
                      : table.warehouseId.equals(normalizedWarehouseId)),
            ))
            .getSingleOrNull();
    return checkpoint?.lastSyncedAt;
  }

  Future<List<ProductionSyncQueueData>> loadPendingProductionSyncQueue({
    String? warehouseId,
  }) {
    final String normalizedWarehouseId = warehouseId?.trim() ?? '';
    final query = select(productionSyncQueue)
      ..where(
        ($ProductionSyncQueueTable table) =>
            table.status.equals('pending') |
            table.status.equals('failed') |
            table.status.equals('syncing'),
      )
      ..orderBy(<OrderingTerm Function($ProductionSyncQueueTable)>[
        ($ProductionSyncQueueTable table) => OrderingTerm.asc(table.createdAt),
      ]);
    if (normalizedWarehouseId.isNotEmpty) {
      query.where(
        ($ProductionSyncQueueTable table) =>
            table.warehouseId.equals(normalizedWarehouseId),
      );
    }
    return query.get();
  }

  Future<List<TransferSyncQueueData>> loadPendingTransferSyncQueue({
    String? warehouseId,
  }) {
    final String normalizedWarehouseId = warehouseId?.trim() ?? '';
    final query = select(transferSyncQueue)
      ..where(
        ($TransferSyncQueueTable table) =>
            table.status.equals('pending') |
            table.status.equals('failed') |
            table.status.equals('syncing'),
      )
      ..orderBy(<OrderingTerm Function($TransferSyncQueueTable)>[
        ($TransferSyncQueueTable table) => OrderingTerm.asc(table.createdAt),
      ]);
    if (normalizedWarehouseId.isNotEmpty) {
      query.where(
        ($TransferSyncQueueTable table) =>
            table.warehouseId.equals(normalizedWarehouseId),
      );
    }
    return query.get();
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final Directory directory = await getApplicationDocumentsDirectory();
    final File file = File(p.join(directory.path, 'ua_local.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
