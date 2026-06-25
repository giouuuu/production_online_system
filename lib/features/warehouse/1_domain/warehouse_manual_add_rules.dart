class WarehouseManualAddBulkEntryDraft {
  const WarehouseManualAddBulkEntryDraft({
    required this.quantity,
    required this.note,
  });

  final int quantity;
  final String note;
}

String? validateWarehouseManualAddQuantity(int? quantity) {
  if (quantity == null || quantity < 1) {
    return 'Quantity must be at least 1.';
  }

  return null;
}

String? validateWarehouseManualAddCapacity({
  required int remainingCapacity,
  required int requestedQuantity,
}) {
  if (requestedQuantity > remainingCapacity) {
    return 'Quantity exceeds the remaining slot capacity.';
  }

  return null;
}

int calculateWarehouseManualAddAfterCount({
  required int currentLoad,
  required int quantityToAdd,
}) {
  return currentLoad + quantityToAdd;
}

int calculateWarehouseManualAddBulkTotal(
  Iterable<WarehouseManualAddBulkEntryDraft> entries,
) {
  return entries.fold<int>(
    0,
    (int total, WarehouseManualAddBulkEntryDraft entry) =>
        total + entry.quantity,
  );
}

List<Map<String, dynamic>> mapWarehouseManualAddBulkEntriesPayload({
  required String productVariantId,
  required Iterable<WarehouseManualAddBulkEntryDraft> entries,
}) {
  return entries
      .map(
        (WarehouseManualAddBulkEntryDraft entry) => <String, dynamic>{
          'productVariantId': productVariantId,
          'quantity': entry.quantity,
          'note': entry.note.trim(),
        },
      )
      .toList(growable: false);
}
