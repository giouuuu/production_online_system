import 'package:flutter/foundation.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_stage_queue_item.dart';
import 'package:production_inventory_system/features/production/0_data/models/warehouse_line_record.dart';

class WarehouseLineCandidate {
  const WarehouseLineCandidate({
    required this.line,
    required this.isAssigned,
    required this.isUnavailable,
  });

  final WarehouseLineRecord line;
  final bool isAssigned;
  final bool isUnavailable;
}

void validateWarehouseLineAvailabilityForAssignment({
  required WarehouseLineRecord line,
  required String? currentlyAssignedLineId,
}) {
  final String normalizedCurrentLineId = currentlyAssignedLineId?.trim() ?? '';
  final bool isAlreadyAssignedHere =
      normalizedCurrentLineId.isNotEmpty && normalizedCurrentLineId == line.id;
  if (line.isWorking && !isAlreadyAssignedHere) {
    throw StateError(
      'Warehouse line ${line.name} is currently working and cannot be assigned.',
    );
  }
}

String resolveStageCodeFromRoute(String route) {
  final String normalized = route.trim().toLowerCase();
  return switch (normalized) {
    '/production/cutting' => 'cutting',
    '/production/embroidery' => 'embroidery',
    '/production/sewing' => 'sewing',
    '/production/printing' => 'printing',
    '/production/qc-alerts' => 'qc',
    '/production/packing' => 'packing',
    _ => 'cutting',
  };
}

String resolveStageStatus(String stageCodeOrName) {
  final String normalized = stageCodeOrName.trim().toLowerCase();
  if (normalized.contains('embroidery')) {
    return 'embroidering';
  }
  if (normalized.contains('sewing')) {
    return 'sewing';
  }
  if (normalized.contains('qc') || normalized.contains('quality')) {
    return 'qc';
  }
  if (normalized.contains('printing')) {
    return 'printing';
  }
  if (normalized.contains('packing')) {
    return 'packing';
  }
  return 'cutting';
}

String sanitizeQueueType(String queueType) {
  final String normalized = queueType.trim().toLowerCase();
  return normalized == 'redo' ? 'redo' : 'normal';
}

List<WarehouseLineRecord> getAvailableLinesForItem(
  ProductionStageQueueItem item,
  List<WarehouseLineRecord> lines,
) {
  String normalizeStage(String? value) {
    final String normalized = value?.trim().toLowerCase() ?? '';
    if (normalized.contains('embroidery') || normalized == 'embro') {
      return 'embroidery';
    }
    if (normalized.contains('sewing')) {
      return 'sewing';
    }
    if (normalized.contains('printing')) {
      return 'printing';
    }
    if (normalized.contains('packing')) {
      return 'packing';
    }
    if (normalized.contains('qc') || normalized.contains('quality')) {
      return 'qc';
    }
    if (normalized.contains('cutting')) {
      return 'cutting';
    }
    return normalized;
  }

  final String itemStageCode = normalizeStage(item.stageCode);
  final List<WarehouseLineRecord> candidates = <WarehouseLineRecord>[];

  for (final WarehouseLineRecord line in lines) {
    final String lineStageCode = normalizeStage(
      line.stageCode ?? line.stageName,
    );
    String? rejectedReason;

    if (line.warehouseId != item.warehouseId) {
      rejectedReason =
          'warehouse mismatch lineWarehouse=${line.warehouseId} itemWarehouse=${item.warehouseId}';
    } else if (item.stageId != null && line.productionStageId == item.stageId) {
      candidates.add(line);
      debugPrint(
        '[StageAssign] candidate accepted line=${line.name} reason=stageId match lineStageId=${line.productionStageId} itemStageId=${item.stageId} itemStageCode=$itemStageCode',
      );
      continue;
    } else if (lineStageCode.isNotEmpty && lineStageCode == itemStageCode) {
      candidates.add(line);
      debugPrint(
        '[StageAssign] candidate accepted line=${line.name} reason=stageCode match lineStageCode=$lineStageCode itemStageCode=$itemStageCode lineStageId=${line.productionStageId} itemStageId=${item.stageId}',
      );
      continue;
    } else {
      rejectedReason =
          'stage mismatch lineStageId=${line.productionStageId} itemStageId=${item.stageId} lineStageCode=$lineStageCode itemStageCode=$itemStageCode';
    }

    debugPrint(
      '[StageAssign] candidate rejected line=${line.name} reason=$rejectedReason',
    );
  }

  return candidates;
}

List<WarehouseLineCandidate> getWarehouseLineCandidatesForItem(
  ProductionStageQueueItem item,
  List<WarehouseLineRecord> lines,
) {
  return getAvailableLinesForItem(item, lines)
      .map((WarehouseLineRecord line) {
        final bool isAssigned = line.id == item.warehouseLineId;
        final bool isUnavailable = line.isWorking && !isAssigned;
        debugPrint(
          '[StageAssign] candidate state line=${line.name} isAssigned=$isAssigned isUnavailable=$isUnavailable lineIsWorking=${line.isWorking} itemWarehouseLineId=${item.warehouseLineId}',
        );
        return WarehouseLineCandidate(
          line: line,
          isAssigned: isAssigned,
          isUnavailable: isUnavailable,
        );
      })
      .toList(growable: false);
}
