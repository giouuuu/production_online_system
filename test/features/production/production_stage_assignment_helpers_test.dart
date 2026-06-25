import 'package:flutter_test/flutter_test.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_unit_item.dart';
import 'package:production_inventory_system/features/production/0_data/models/warehouse_line_record.dart';
import 'package:production_inventory_system/features/production/1_domain/helpers/production_stage_assignment_helpers.dart';

void main() {
  group('validateWarehouseLineAvailabilityForAssignment', () {
    test('rejects assigning a working line to another detail', () {
      final WarehouseLineRecord line = _buildLine(isWorking: true);

      expect(
        () => validateWarehouseLineAvailabilityForAssignment(
          line: line,
          currentlyAssignedLineId: 'line-2',
        ),
        throwsStateError,
      );
    });

    test('allows the currently assigned working line', () {
      final WarehouseLineRecord line = _buildLine(isWorking: true);

      expect(
        () => validateWarehouseLineAvailabilityForAssignment(
          line: line,
          currentlyAssignedLineId: 'line-1',
        ),
        returnsNormally,
      );
    });

    test('allows idle lines', () {
      final WarehouseLineRecord line = _buildLine(isWorking: false);

      expect(
        () => validateWarehouseLineAvailabilityForAssignment(
          line: line,
          currentlyAssignedLineId: null,
        ),
        returnsNormally,
      );
    });
  });
  group('ProductionUnitItem basics', () {
    test('exposes a stable short id', () {
      const ProductionUnitItem item = ProductionUnitItem(
        id: '1234567890abcdef',
        productionOrderDetailId: 'detail-1',
        unitNumber: 1,
        serialCode: 'PACK-1',
        status: 'pending',
        isHold: false,
        holdReason: null,
        currentStageId: 'stage-packing',
        currentStageCode: 'packing',
        currentStageName: 'Packing',
        warehouseLineId: null,
        isStain: false,
        isRedo: false,
      );

      expect(item.shortId, '12345678');
    });
  });
}

WarehouseLineRecord _buildLine({required bool isWorking}) {
  return WarehouseLineRecord(
    id: 'line-1',
    warehouseId: 'warehouse-1',
    name: 'Line 1',
    productionStageId: 'stage-1',
    stageCode: 'sewing',
    stageName: 'Sewing',
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
    createdBy: 'user-1',
    isWorking: isWorking,
  );
}
