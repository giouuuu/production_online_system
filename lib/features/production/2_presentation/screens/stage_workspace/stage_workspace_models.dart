part of 'package:production_inventory_system/features/production/2_presentation/screens/production_stage_workspace_screen.dart';

class _StageQueueDetailEntry {
  const _StageQueueDetailEntry({required this.order, required this.line});

  final ProductionOrderDetail order;
  final ProductionOrderLineDetail line;
}

class _PriorityLineCandidate {
  const _PriorityLineCandidate({
    required this.warehouseLine,
    required this.workingEntry,
    required this.goodItems,
  });

  final WarehouseLine warehouseLine;
  final _StageQueueDetailEntry workingEntry;
  final List<ProductionUnitItem> goodItems;
}

class _WorkingStageLineEntry {
  const _WorkingStageLineEntry({
    required this.warehouseLine,
    required this.detailEntry,
    required this.queueItems,
    required this.redoItems,
  });

  final WarehouseLine warehouseLine;
  final _StageQueueDetailEntry detailEntry;
  final List<ProductionUnitItem> queueItems;
  final List<ProductionUnitItem> redoItems;
}

class _PriorityDetailRow extends StatelessWidget {
  const _PriorityDetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
          ),
          Expanded(
            child: Text(value, style: context.theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

class _StageIssueItemEntry {
  const _StageIssueItemEntry({
    required this.order,
    required this.line,
    required this.item,
    required this.lineEntry,
  });

  final ProductionOrderDetail order;
  final ProductionOrderLineDetail line;
  final ProductionUnitItem item;
  final _StageQueueDetailEntry lineEntry;
}

class _PackingTempBinGroup {
  const _PackingTempBinGroup({
    required this.tempBinId,
    required this.tempBinCode,
    required this.warehouseId,
    required this.productionOrderId,
    required this.productionOrderDetailId,
    required this.productVariantId,
    required this.poNumber,
    required this.customerName,
    required this.lineNumber,
    required this.requestedQuantity,
    required this.sku,
    required this.productName,
    required this.productCode,
    required this.variantLabel,
    required this.stagedCount,
    required this.tempBinCreatedAt,
    required this.firstScannedAt,
    required this.lastScannedAt,
    required this.items,
  });

  final String tempBinId;
  final String tempBinCode;
  final String warehouseId;
  final String? productionOrderId;
  final String productionOrderDetailId;
  final String productVariantId;
  final String poNumber;
  final String? customerName;
  final int lineNumber;
  final int requestedQuantity;
  final String sku;
  final String productName;
  final String productCode;
  final String variantLabel;
  final int stagedCount;
  final DateTime? tempBinCreatedAt;
  final DateTime? firstScannedAt;
  final DateTime? lastScannedAt;
  final List<ProductionPackingTempBinItemRecord> items;
}

enum _StageScannedItemActionKind {
  done,
  rejectItem,
  sendToStain,
  inspect,
  passRemaining,
  packItem,
}

class _StageScannedItemActionRequest {
  const _StageScannedItemActionRequest({
    required this.entry,
    required this.action,
  });

  final _StageIssueItemEntry entry;
  final _StageScannedItemActionKind action;
}
