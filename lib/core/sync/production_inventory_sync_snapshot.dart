class ProductionInventorySyncSnapshot {
  const ProductionInventorySyncSnapshot({
    required this.productCategories,
    required this.products,
    required this.productVariants,
    required this.productCategoryPanels,
    required this.sizes,
    required this.colors,
    required this.fabrics,
    required this.fabricTypes,
    required this.inventoryStockEntries,
    required this.productionStages,
    required this.productProductionStages,
    required this.productionOrders,
    required this.productionOrderDetails,
    required this.productionItems,
    required this.productionPackingTempBins,
    required this.warehouseLines,
    required this.warehouseLineJobs,
    required this.productionItemStageEvents,
    required this.productionItemRejectedPanels,
    required this.productionItemPanelRepairs,
    required this.warehouseStorageZoneGroups,
    required this.warehouseStorageBins,
    required this.warehouseBulkEntries,
    required this.warehouseInventoryEvents,
  });

  final List<Map<String, dynamic>> productCategories;
  final List<Map<String, dynamic>> products;
  final List<Map<String, dynamic>> productVariants;
  final List<Map<String, dynamic>> productCategoryPanels;
  final List<Map<String, dynamic>> sizes;
  final List<Map<String, dynamic>> colors;
  final List<Map<String, dynamic>> fabrics;
  final List<Map<String, dynamic>> fabricTypes;
  final List<Map<String, dynamic>> inventoryStockEntries;
  final List<Map<String, dynamic>> productionStages;
  final List<Map<String, dynamic>> productProductionStages;
  final List<Map<String, dynamic>> productionOrders;
  final List<Map<String, dynamic>> productionOrderDetails;
  final List<Map<String, dynamic>> productionItems;
  final List<Map<String, dynamic>> productionPackingTempBins;
  final List<Map<String, dynamic>> warehouseLines;
  final List<Map<String, dynamic>> warehouseLineJobs;
  final List<Map<String, dynamic>> productionItemStageEvents;
  final List<Map<String, dynamic>> productionItemRejectedPanels;
  final List<Map<String, dynamic>> productionItemPanelRepairs;
  final List<Map<String, dynamic>> warehouseStorageZoneGroups;
  final List<Map<String, dynamic>> warehouseStorageBins;
  final List<Map<String, dynamic>> warehouseBulkEntries;
  final List<Map<String, dynamic>> warehouseInventoryEvents;
}
