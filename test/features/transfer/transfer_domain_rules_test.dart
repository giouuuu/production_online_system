import 'package:flutter_test/flutter_test.dart';
import 'package:production_inventory_system/features/transfer/1_domain/models/transfer_domain_rules.dart';

void main() {
  group('Transfer transition rules', () {
    test('allows only required status transitions', () {
      expect(
        TransferDomainRules.canTransition(
          TransferStatus.open,
          TransferStatus.approved,
        ),
        isTrue,
      );
      expect(
        TransferDomainRules.canTransition(
          TransferStatus.open,
          TransferStatus.cancelled,
        ),
        isTrue,
      );
      expect(
        TransferDomainRules.canTransition(
          TransferStatus.approved,
          TransferStatus.inTransit,
        ),
        isTrue,
      );
      expect(
        TransferDomainRules.canTransition(
          TransferStatus.inTransit,
          TransferStatus.delivered,
        ),
        isTrue,
      );
      expect(
        TransferDomainRules.canTransition(
          TransferStatus.delivered,
          TransferStatus.received,
        ),
        isTrue,
      );

      expect(
        TransferDomainRules.canTransition(
          TransferStatus.approved,
          TransferStatus.received,
        ),
        isFalse,
      );
      expect(
        TransferDomainRules.canTransition(
          TransferStatus.received,
          TransferStatus.open,
        ),
        isFalse,
      );
      expect(
        TransferDomainRules.canTransition(
          TransferStatus.cancelled,
          TransferStatus.open,
        ),
        isFalse,
      );
    });
  });

  group('Transfer approval validation', () {
    test('rejects approved quantity over requested', () {
      expect(
        () => TransferDomainRules.validateApprovedQuantity(
          requestedQty: 10,
          availableToTransfer: 20,
          approvedQty: 11,
        ),
        throwsFormatException,
      );
    });

    test('rejects approved quantity over available_to_transfer', () {
      expect(
        () => TransferDomainRules.validateApprovedQuantity(
          requestedQty: 10,
          availableToTransfer: 8,
          approvedQty: 9,
        ),
        throwsFormatException,
      );
    });
  });

  group('Cancel note validation', () {
    test('requires cancellation note', () {
      expect(
        () => TransferDomainRules.validateCancelNote('  '),
        throwsFormatException,
      );
      expect(
        () => TransferDomainRules.validateCancelNote('Need recount'),
        returnsNormally,
      );
    });
  });

  group('Movement posting quantities', () {
    test('in_transit dispatch equals approved', () {
      expect(TransferDomainRules.dispatchedQtyOnTransit(15), 15);
    });

    test('received qty uses dispatched then approved fallback', () {
      expect(
        TransferDomainRules.receivedQty(dispatchedQty: 6, approvedQty: 8),
        6,
      );
      expect(
        TransferDomainRules.receivedQty(dispatchedQty: 0, approvedQty: 8),
        8,
      );
    });
  });

  group('Reserved quantity computation', () {
    test('counts approved and not dispatched only', () {
      final int reserved = TransferDomainRules.computeReservedForTransfer(
        const <TransferReservationEntry>[
          TransferReservationEntry(
            status: TransferStatus.approved,
            qtyApproved: 10,
            dispatched: false,
          ),
          TransferReservationEntry(
            status: TransferStatus.approved,
            qtyApproved: 5,
            dispatched: true,
          ),
          TransferReservationEntry(
            status: TransferStatus.open,
            qtyApproved: 12,
            dispatched: false,
          ),
        ],
      );
      expect(reserved, 10);
    });
  });
}
