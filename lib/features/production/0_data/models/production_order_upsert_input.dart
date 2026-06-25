class ProductionOrderUpsertInput {
  const ProductionOrderUpsertInput({
    required this.warehouseId,
    required this.poNumber,
    required this.customerReference,
    required this.customerName,
    required this.priority,
    required this.status,
    required this.dueDate,
    required this.notes,
    required this.lines,
  });

  final String warehouseId;
  final String poNumber;
  final String? customerReference;
  final String customerName;
  final String priority;
  final String status;
  final DateTime dueDate;
  final String? notes;
  final List<ProductionOrderLineUpsertInput> lines;
}

class ProductionOrderLineUpsertInput {
  const ProductionOrderLineUpsertInput({
    required this.productVariantId,
    required this.quantity,
    this.notes,
  });

  final String productVariantId;
  final int quantity;
  final String? notes;
}
