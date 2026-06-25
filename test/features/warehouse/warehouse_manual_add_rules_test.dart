import 'package:flutter_test/flutter_test.dart';
import 'package:production_inventory_system/features/warehouse/1_domain/warehouse_manual_add_rules.dart';

void main() {
  group('warehouse manual add rules', () {
    test('validates quantity must be at least 1', () {
      expect(validateWarehouseManualAddQuantity(0), isNotNull);
      expect(validateWarehouseManualAddQuantity(1), isNull);
    });

    test('validates total quantity does not exceed remaining capacity', () {
      expect(
        validateWarehouseManualAddCapacity(
          remainingCapacity: 5,
          requestedQuantity: 6,
        ),
        isNotNull,
      );
      expect(
        validateWarehouseManualAddCapacity(
          remainingCapacity: 5,
          requestedQuantity: 5,
        ),
        isNull,
      );
    });

    test('calculates bulk total quantity', () {
      final int total = calculateWarehouseManualAddBulkTotal(
        const <WarehouseManualAddBulkEntryDraft>[
          WarehouseManualAddBulkEntryDraft(quantity: 2, note: 'Legacy'),
          WarehouseManualAddBulkEntryDraft(quantity: 3, note: 'Audit'),
        ],
      );

      expect(total, 5);
    });

    test('maps bulk payload entries', () {
      final List<Map<String, dynamic>> payload =
          mapWarehouseManualAddBulkEntriesPayload(
            productVariantId: 'variant-1',
            entries: const <WarehouseManualAddBulkEntryDraft>[
              WarehouseManualAddBulkEntryDraft(quantity: 2, note: ' Legacy '),
              WarehouseManualAddBulkEntryDraft(quantity: 1, note: ''),
            ],
          );

      expect(payload, <Map<String, dynamic>>[
        <String, dynamic>{
          'productVariantId': 'variant-1',
          'quantity': 2,
          'note': 'Legacy',
        },
        <String, dynamic>{
          'productVariantId': 'variant-1',
          'quantity': 1,
          'note': '',
        },
      ]);
    });
  });
}
