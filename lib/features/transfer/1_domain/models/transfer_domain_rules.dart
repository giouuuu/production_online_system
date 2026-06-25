enum TransferStatus {
  open,
  approved,
  inTransit,
  delivered,
  received,
  cancelled,
}

final class TransferDomainRules {
  static bool canTransition(TransferStatus from, TransferStatus to) {
    return switch (from) {
      TransferStatus.open =>
        to == TransferStatus.approved || to == TransferStatus.cancelled,
      TransferStatus.approved =>
        to == TransferStatus.inTransit || to == TransferStatus.cancelled,
      TransferStatus.inTransit => to == TransferStatus.delivered,
      TransferStatus.delivered => to == TransferStatus.received,
      TransferStatus.received => false,
      TransferStatus.cancelled => false,
    };
  }

  static int computeAvailableToTransfer({
    required int onHandInBulkAndPick,
    required int reservedForTransfer,
  }) {
    return (onHandInBulkAndPick - reservedForTransfer).clamp(0, 1 << 30);
  }

  static int computeReservedForTransfer(
    List<TransferReservationEntry> entries,
  ) {
    return entries
        .where((TransferReservationEntry entry) {
          return entry.status == TransferStatus.approved && !entry.dispatched;
        })
        .fold<int>(0, (int sum, TransferReservationEntry entry) {
          return sum + entry.qtyApproved;
        });
  }

  static void validateApprovedQuantity({
    required int requestedQty,
    required int availableToTransfer,
    required int approvedQty,
  }) {
    if (approvedQty < 0) {
      throw const FormatException('Approved quantity cannot be negative.');
    }
    if (approvedQty > requestedQty) {
      throw const FormatException(
        'Approved quantity cannot exceed requested quantity.',
      );
    }
    if (approvedQty > availableToTransfer) {
      throw const FormatException(
        'Approved quantity cannot exceed available_to_transfer.',
      );
    }
  }

  static void validateCancelNote(String note) {
    if (note.trim().isEmpty) {
      throw const FormatException('Cancellation note is required.');
    }
  }

  static int dispatchedQtyOnTransit(int approvedQty) {
    return approvedQty;
  }

  static int receivedQty({
    required int dispatchedQty,
    required int approvedQty,
  }) {
    return dispatchedQty > 0 ? dispatchedQty : approvedQty;
  }
}

final class TransferReservationEntry {
  const TransferReservationEntry({
    required this.status,
    required this.qtyApproved,
    required this.dispatched,
  });

  final TransferStatus status;
  final int qtyApproved;
  final bool dispatched;
}
