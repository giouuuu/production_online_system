part of 'package:production_inventory_system/features/production/2_presentation/screens/production_stage_workspace_screen.dart';

extension _StageWorkspaceQueueLogic on _ProductionStageWorkspaceScreenState {
  bool _usesSummaryFirstWorkspaceFlow() {
    return <String>{
      'embroidery',
      'sewing',
      'qc',
      'printing',
    }.contains(_normalizeStageValue(widget.stageLabel));
  }

  ProductionItemStageSummary? _stageSummaryForLine(String? lineId) {
    if (lineId == null) {
      return null;
    }
    return _stageSummariesByDetailId[lineId];
  }

  int _summaryCountForCurrentStage(ProductionItemStageSummary summary) {
    return switch (_normalizeStageValue(widget.stageLabel)) {
      'cutting' => summary.inCutting,
      'embroidery' => summary.inEmbroidery,
      'sewing' => summary.inSewing,
      'qc' => summary.inQc,
      'packing' => summary.inPacking,
      'printing' => summary.inPrinting,
      _ => 0,
    };
  }

  int _summaryHeldCountForCurrentStage(ProductionItemStageSummary summary) {
    return switch (_normalizeStageValue(widget.stageLabel)) {
      'cutting' => summary.heldInCutting,
      'embroidery' => summary.heldInEmbroidery,
      'sewing' => summary.heldInSewing,
      'qc' => summary.heldInQc,
      'packing' => summary.heldInPacking,
      'printing' => summary.heldInPrinting,
      _ => 0,
    };
  }

  int _summaryActiveCountForCurrentStage(ProductionItemStageSummary summary) {
    return switch (_normalizeStageValue(widget.stageLabel)) {
      'cutting' => summary.activeInCutting,
      'embroidery' => summary.activeInEmbroidery,
      'sewing' => summary.activeInSewing,
      'qc' => summary.activeInQc,
      'packing' => summary.activeInPacking,
      'printing' => summary.activeInPrinting,
      _ => 0,
    };
  }

  String? _summaryActiveLineForCurrentStage(
    ProductionItemStageSummary summary,
  ) {
    return switch (_normalizeStageValue(widget.stageLabel)) {
      'cutting' => summary.activeCuttingWarehouseLineId,
      'embroidery' => summary.activeEmbroideryWarehouseLineId,
      'sewing' => summary.activeSewingWarehouseLineId,
      'qc' => summary.activeQcWarehouseLineId,
      'packing' => summary.activePackingWarehouseLineId,
      'printing' => summary.activePrintingWarehouseLineId,
      _ => null,
    };
  }

  bool _hasAssignableLinesForStage(ProductionOrderDetail order) {
    return _eligibleStageLines(order).isNotEmpty;
  }

  List<ProductionOrderLineDetail> _eligibleStageLines(
    ProductionOrderDetail order,
  ) {
    return order.lines.where(_isEligibleForStage).toList();
  }

  List<ProductionOrderLineDetail> _stageLines(ProductionOrderDetail order) {
    return order.lines.where(_shouldIncludeLineInStageBoard).toList();
  }

  bool _canAssignWholeOrder(ProductionOrderDetail order) {
    return order.lines.isNotEmpty && order.lines.every(_isEligibleForStage);
  }

  bool _isEligibleForStage(ProductionOrderLineDetail line) {
    if (_hasGeneratedItemsForLine(line.id)) {
      return false;
    }

    if (_normalizeStageValue(widget.stageLabel) == 'cutting') {
      return line.assignedStage == null && line.stageStatus == null;
    }

    if (_normalizeStageValue(widget.stageLabel) == 'packing') {
      final String normalizedAssignedStage = _normalizeStageValue(
        line.assignedStage,
      );
      final String normalizedStageStatus = _normalizeStageValue(
        line.stageStatus,
      );
      final bool hasAssignedWarehouseLine =
          line.warehouseLineId?.trim().isNotEmpty == true;
      final bool hasPendingPackingQuantity =
          line.requestedQuantity > line.packedQuantity;
      return (normalizedAssignedStage == 'packing' ||
              normalizedStageStatus == 'packing') &&
          !hasAssignedWarehouseLine &&
          hasPendingPackingQuantity;
    }

    return _normalizeStageValue(line.assignedStage) ==
            _normalizeStageValue(widget.stageLabel) &&
        line.stageStatus == null;
  }

  bool _shouldIncludeLineInStageBoard(ProductionOrderLineDetail line) {
    if (_activeStageQueueItemsForLine(line.id).isNotEmpty) {
      return true;
    }

    // Lightweight stage summaries may omit the full item list, so use the
    // aggregated item counters from the RPC as the fallback source of truth.
    if (line.generatedItemCount > 0 || line.heldQuantity > 0) {
      return true;
    }

    // Fallback to detail summary fields only when no generated items exist yet.
    if (_isEligibleForStage(line)) {
      return true;
    }

    if (_isCuttingDetailVisibleWithoutItems(line)) {
      return true;
    }

    if (_normalizeStageValue(widget.stageLabel) == 'packing') {
      final String normalizedAssignedStage = _normalizeStageValue(
        line.assignedStage,
      );
      final String normalizedStageStatus = _normalizeStageValue(
        line.stageStatus,
      );
      final bool hasPendingPackingQuantity =
          line.requestedQuantity > line.packedQuantity;
      if ((normalizedAssignedStage == 'packing' ||
              normalizedStageStatus == 'packing') &&
          hasPendingPackingQuantity) {
        return true;
      }
    }

    final List<ProductionUnitItem> stageItems = _stageItemsForLine(line.id);
    return stageItems.any((ProductionUnitItem item) => item.isHold);
  }

  String _stageStatusForActions(ProductionOrderLineDetail line) {
    final List<ProductionUnitItem> activeItems = _activeStageQueueItemsForLine(
      line.id,
    );
    if (activeItems.any(
      (ProductionUnitItem item) => item.warehouseLineId != null,
    )) {
      return _activeStageStatusForStageLabel(widget.stageLabel);
    }

    final ProductionItemStageSummary? summary = _stageSummaryForLine(line.id);
    if (summary != null && _summaryActiveCountForCurrentStage(summary) > 0) {
      return _activeStageStatusForStageLabel(widget.stageLabel);
    }

    return line.stageStatus ?? '';
  }

  String _stageStatusLabelForLine(ProductionOrderLineDetail line) {
    final List<ProductionUnitItem> stageItems = _stageItemsForLine(line.id);
    if (stageItems.isEmpty) {
      final ProductionItemStageSummary? summary = _stageSummaryForLine(line.id);
      final int stageCount = summary == null
          ? 0
          : _summaryCountForCurrentStage(summary);
      if (summary != null && stageCount > 0) {
        final int heldCount = _summaryHeldCountForCurrentStage(summary);
        final int activeCount = _summaryActiveCountForCurrentStage(summary);
        final bool allHeld = heldCount == stageCount;
        final bool allRedo = summary.redoCount == stageCount;
        final bool allActive = activeCount == stageCount;
        if (allHeld && heldCount > 0) {
          return 'Hold';
        }
        if (allRedo && summary.redoCount > 0) {
          return 'Redo';
        }
        if (allActive && activeCount > 0) {
          return _formatStageStatus(_stageStatusForActions(line));
        }
        return 'Mixed';
      }
      return _formatStageStatus(line.stageStatus);
    }

    final Set<String> labels = stageItems.map((ProductionUnitItem item) {
      if (item.isHold) {
        return 'Hold';
      }
      if (_isRedoItem(item)) {
        return 'Redo';
      }
      if (item.isStain) {
        return 'Stain';
      }
      final String status = item.status.trim();
      return status.isEmpty ? 'Pending' : _formatStageStatus(status);
    }).toSet();

    if (labels.length == 1) {
      return labels.single;
    }
    return 'Mixed';
  }

  String _completedStageStatus() {
    return switch (widget.stageLabel) {
      'Cutting' => 'cutted',
      'Embroidery' => 'embroidered',
      'Sewing' => 'sewed',
      'Printing' => 'printed',
      'QC' => 'qc_done',
      _ => '',
    };
  }

  List<_StageQueueDetailEntry> _buildQueueEntries() {
    final String query = _searchQuery.trim().toLowerCase();
    final List<_StageQueueDetailEntry> entries = <_StageQueueDetailEntry>[];

    for (final ProductionOrderDetail order in _orders) {
      if (_selectedPoNumber != null && order.poNumber != _selectedPoNumber) {
        continue;
      }
      for (final ProductionOrderLineDetail line in _stageLines(order)) {
        final String statusLabel = _stageStatusLabelForLine(line);
        final bool matches =
            query.isEmpty ||
            <String>[
              order.poNumber,
              order.customerName,
              order.customerReference ?? '',
              line.productName,
              line.productCode,
              line.sku,
              line.color,
              line.size,
              statusLabel,
            ].any((String value) => value.toLowerCase().contains(query));

        if (!matches) {
          continue;
        }

        entries.add(_StageQueueDetailEntry(order: order, line: line));
      }
    }

    entries.sort(
      (_StageQueueDetailEntry left, _StageQueueDetailEntry right) =>
          left.order.dueDate.compareTo(right.order.dueDate),
    );

    return entries;
  }

  List<_StageQueueDetailEntry> _filterQueueEntries(
    List<_StageQueueDetailEntry> entries,
  ) {
    final Set<String> activeCuttingDetailIds = _activeCuttingJobDetailIds();
    return entries.where((_StageQueueDetailEntry entry) {
      final bool hasSummaryStageItems =
          entry.line.generatedItemCount > 0 || entry.line.heldQuantity > 0;
      return switch (_queueTableTab) {
        _QueueTableTab.queue =>
          !activeCuttingDetailIds.contains(entry.line.id) &&
              (_queueItemCountForLine(entry.line.id) > 0 ||
                  hasSummaryStageItems ||
                  _isCuttingDetailVisibleWithoutItems(entry.line) ||
                  (!_hasGeneratedItemsForLine(entry.line.id) &&
                      _isEligibleForStage(entry.line))),
        _QueueTableTab.redo => _redoItemCountForLine(entry.line.id) > 0,
        _QueueTableTab.tempBinItems => false,
        _QueueTableTab.cuttingJobs => false,
      };
    }).toList();
  }

  bool _isCuttingDetailVisibleWithoutItems(ProductionOrderLineDetail line) {
    if (_normalizeStageValue(widget.stageLabel) != 'cutting') {
      return false;
    }
    if (_hasGeneratedItemsForLine(line.id)) {
      return false;
    }

    final String normalizedStageStatus = _normalizeStageValue(line.stageStatus);
    return normalizedStageStatus.isEmpty || normalizedStageStatus == 'cutting';
  }

  Set<String> _activeCuttingJobDetailIds() {
    if (widget.stageLabel != 'Cutting') {
      return const <String>{};
    }
    return _cuttingJobs
        .where((ProductionCuttingJob job) => job.isActive)
        .map((ProductionCuttingJob job) => job.productionOrderDetailId)
        .where((String id) => id.isNotEmpty)
        .toSet();
  }

  _StageQueueDetailEntry? _resolveSelectedEntry({
    required List<_StageQueueDetailEntry> visibleQueueEntries,
    required List<_StageIssueItemEntry> visibleIssueEntries,
  }) {
    if (_queueTableTab == _QueueTableTab.queue) {
      if (_usesSummaryFirstWorkspaceFlow() && _selectedDetailLineId == null) {
        return null;
      }
      return visibleQueueEntries
          .where(
            (_StageQueueDetailEntry entry) =>
                entry.line.id == _selectedDetailLineId,
          )
          .cast<_StageQueueDetailEntry?>()
          .firstWhere(
            (_StageQueueDetailEntry? entry) => entry != null,
            orElse: () => visibleQueueEntries.isNotEmpty
                ? visibleQueueEntries.first
                : null,
          );
    }

    if (_queueTableTab == _QueueTableTab.tempBinItems) {
      return null;
    }

    final _StageIssueItemEntry? selectedIssueEntry = visibleIssueEntries
        .where(
          (_StageIssueItemEntry entry) => entry.item.id == _selectedIssueItemId,
        )
        .cast<_StageIssueItemEntry?>()
        .firstWhere(
          (_StageIssueItemEntry? entry) => entry != null,
          orElse: () =>
              visibleIssueEntries.isNotEmpty ? visibleIssueEntries.first : null,
        );

    return selectedIssueEntry?.lineEntry;
  }

  List<_StageIssueItemEntry> _buildIssueItemEntries(_QueueTableTab tab) {
    final String query = _searchQuery.trim().toLowerCase();
    final List<_StageIssueItemEntry> entries = <_StageIssueItemEntry>[];

    for (final ProductionOrderDetail order in _orders) {
      if (_selectedPoNumber != null && order.poNumber != _selectedPoNumber) {
        continue;
      }
      for (final ProductionOrderLineDetail line in order.lines) {
        final _StageQueueDetailEntry lineEntry = _StageQueueDetailEntry(
          order: order,
          line: line,
        );
        final List<ProductionUnitItem> stageItems = _stageItemsForLine(line.id);

        for (final ProductionUnitItem item in stageItems) {
          if (!_isRedoItem(item)) {
            continue;
          }

          final bool matchesQuery =
              query.isEmpty ||
              <String>[
                order.poNumber,
                order.customerName,
                order.customerReference ?? '',
                line.productName,
                line.productCode,
                line.sku,
                line.color,
                line.size,
                item.shortId,
                'unit ${item.unitNumber}',
                item.currentStageName ?? '',
                item.currentStageCode ?? '',
                item.holdReason ?? '',
                item.status,
              ].any((String value) => value.toLowerCase().contains(query));

          if (!matchesQuery) {
            continue;
          }

          entries.add(
            _StageIssueItemEntry(
              order: order,
              line: line,
              item: item,
              lineEntry: lineEntry,
            ),
          );
        }
      }
    }

    entries.sort(
      (_StageIssueItemEntry left, _StageIssueItemEntry right) =>
          left.order.dueDate.compareTo(right.order.dueDate),
    );

    return entries;
  }

  int _queueItemCountForLine(String lineId) {
    final List<ProductionUnitItem> loadedItems = _stageItemsForLine(lineId);
    if (loadedItems.isNotEmpty) {
      return _queueItemsForLine(lineId).length;
    }
    final ProductionItemStageSummary? summary = _stageSummaryForLine(lineId);
    return summary == null ? 0 : _summaryActiveCountForCurrentStage(summary);
  }

  int _redoItemCountForLine(String lineId) {
    final List<ProductionUnitItem> loadedItems = _stageItemsForLine(lineId);
    if (loadedItems.isNotEmpty) {
      return _redoItemsForLine(lineId).length;
    }
    return _stageSummaryForLine(lineId)?.redoCount ?? 0;
  }

  int _actualItemCountForLine(ProductionOrderLineDetail line) {
    if (_hasGeneratedItemsForLine(line.id)) {
      return _stageItemsForLine(line.id).length;
    }
    final ProductionItemStageSummary? summary = _stageSummaryForLine(line.id);
    if (summary != null) {
      final int stageCount = _summaryCountForCurrentStage(summary);
      if (stageCount > 0) {
        return stageCount;
      }
    }
    if (line.generatedItemCount > 0) {
      return line.generatedItemCount;
    }
    return line.packedQuantity > 0 ? line.packedQuantity : line.actualQuantity;
  }

  bool _hasAssignedWarehouseLineForLine(String lineId) {
    final ProductionOrderLineDetail? line = _lineById(lineId);
    final List<ProductionUnitItem> items =
        _itemsByDetailId[lineId] ?? const <ProductionUnitItem>[];
    if (items.isNotEmpty) {
      return items.any(
        (ProductionUnitItem item) =>
            _itemBelongsToCurrentStage(item) && item.warehouseLineId != null,
      );
    }

    final ProductionItemStageSummary? summary = _stageSummaryForLine(lineId);
    final String? summaryWarehouseLineId = summary == null
        ? null
        : _summaryActiveLineForCurrentStage(summary);
    if (summaryWarehouseLineId != null && summaryWarehouseLineId.isNotEmpty) {
      return true;
    }

    return line != null && _lineHasCurrentStageAssignment(line);
  }

  bool _isWarehouseLineWorking(String warehouseLineId) {
    if (widget.stageLabel == 'Cutting' &&
        _cuttingJobs.any(
          (ProductionCuttingJob job) =>
              job.isActive &&
              job.warehouseLineId == warehouseLineId &&
              job.remainingCount > 0,
        )) {
      return true;
    }

    for (final List<ProductionUnitItem> items in _itemsByDetailId.values) {
      for (final ProductionUnitItem item in items) {
        if (item.warehouseLineId != warehouseLineId) {
          continue;
        }
        if (!_itemBelongsToCurrentStage(item)) {
          continue;
        }
        if (item.isHold || item.isStain) {
          continue;
        }
        final String status = item.status.trim().toLowerCase();
        if (status == 'completed' || status == 'rejected') {
          continue;
        }
        return true;
      }
    }

    for (final ProductionItemStageSummary summary
        in _stageSummariesByDetailId.values) {
      if (_summaryActiveLineForCurrentStage(summary) == warehouseLineId &&
          _summaryActiveCountForCurrentStage(summary) > 0) {
        return true;
      }
    }

    for (final ProductionOrderDetail order in _orders) {
      for (final ProductionOrderLineDetail line in order.lines) {
        if (line.warehouseLineId != warehouseLineId ||
            !_lineHasActiveCurrentStageAssignment(line)) {
          continue;
        }
        return true;
      }
    }

    return false;
  }

  bool _detailIsOnWorkingLine(ProductionOrderLineDetail line) {
    final List<ProductionUnitItem> activeItems = _activeStageQueueItemsForLine(
      line.id,
    );
    if (activeItems.isNotEmpty) {
      return activeItems.any((ProductionUnitItem item) {
        final String? warehouseLineId = item.warehouseLineId;
        return warehouseLineId != null &&
            _isWarehouseLineWorking(warehouseLineId);
      });
    }

    final ProductionItemStageSummary? summary = _stageSummaryForLine(line.id);
    final String? warehouseLineId = summary == null
        ? line.warehouseLineId
        : _summaryActiveLineForCurrentStage(summary) ?? line.warehouseLineId;
    final bool hasActiveStageStatus = summary != null
        ? _summaryActiveCountForCurrentStage(summary) > 0
        : _lineHasActiveCurrentStageAssignment(line);
    return warehouseLineId != null &&
        hasActiveStageStatus &&
        _isWarehouseLineWorking(warehouseLineId);
  }

  ProductionOrderLineDetail? _lineById(String lineId) {
    for (final ProductionOrderDetail order in _orders) {
      for (final ProductionOrderLineDetail line in order.lines) {
        if (line.id == lineId) {
          return line;
        }
      }
    }
    return null;
  }

  bool _lineHasCurrentStageAssignment(ProductionOrderLineDetail line) {
    final String? warehouseLineId = line.warehouseLineId?.trim();
    if (warehouseLineId == null || warehouseLineId.isEmpty) {
      return false;
    }

    return _normalizeStageValue(line.assignedStage) ==
            _normalizeStageValue(widget.stageLabel) ||
        _lineHasActiveCurrentStageAssignment(line);
  }

  bool _lineHasActiveCurrentStageAssignment(ProductionOrderLineDetail line) {
    final String stageStatus = line.stageStatus?.trim().toLowerCase() ?? '';
    if (stageStatus.isEmpty) {
      return false;
    }

    return stageStatus == _activeStageStatusForStageLabel(widget.stageLabel);
  }

  bool _usesPackingWorkingLineMenu() => widget.stageLabel == 'Packing';

  List<PopupMenuEntry<_StageRowAction>> _packingWorkingLineMenuItems() {
    return const <PopupMenuEntry<_StageRowAction>>[
      PopupMenuItem<_StageRowAction>(
        enabled: false,
        height: 32,
        child: Text('Stage action'),
      ),
      PopupMenuItem<_StageRowAction>(
        value: _StageRowAction.packItem(),
        child: Row(
          children: <Widget>[
            Icon(Icons.inventory_2_rounded, size: 18),
            SizedBox(width: 10),
            Text('Packed item'),
          ],
        ),
      ),
      PopupMenuDivider(),
      PopupMenuItem<_StageRowAction>(
        enabled: false,
        height: 32,
        child: Text('Item action'),
      ),
      PopupMenuItem<_StageRowAction>(
        value: _StageRowAction.holdItem(),
        child: Text('Hold item'),
      ),
      PopupMenuItem<_StageRowAction>(
        value: _StageRowAction.rejectItem(),
        child: Text('Reject item'),
      ),
      PopupMenuItem<_StageRowAction>(
        value: _StageRowAction.sendToStain(),
        child: Text('Send to stain'),
      ),
    ];
  }

  Widget _buildPackingWorkingLineActionButton({
    required _StageQueueDetailEntry entry,
    required Widget child,
    VoidCallback? onOpened,
    VoidCallback? onActionHandled,
  }) {
    return PopupMenuButton<_StageRowAction>(
      enabled: !_isSaving,
      onOpened: onOpened,
      onSelected: (_StageRowAction action) async {
        await _handleStageRowAction(entry, action);
        onActionHandled?.call();
      },
      itemBuilder: (BuildContext context) => _packingWorkingLineMenuItems(),
      child: child,
    );
  }

  Widget? _buildSelectedDetailHeaderAction(_StageQueueDetailEntry? entry) {
    if (entry == null) {
      return null;
    }

    if (_detailIsOnWorkingLine(entry.line)) {
      if (_usesPackingWorkingLineMenu()) {
        return _buildPackingWorkingLineActionButton(
          entry: entry,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: _isSaving
                  ? context.shellPanelMutedColor
                  : context.theme.colorScheme.primary,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.inventory_2_rounded,
                  size: 18,
                  color: _isSaving
                      ? context.shellMutedTextColor
                      : context.theme.colorScheme.onPrimary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Packed item',
                  style: context.theme.textTheme.labelLarge?.copyWith(
                    color: _isSaving
                        ? context.shellMutedTextColor
                        : context.theme.colorScheme.onPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_drop_down_rounded,
                  color: _isSaving
                      ? context.shellMutedTextColor
                      : context.theme.colorScheme.onPrimary,
                ),
              ],
            ),
          ),
        );
      }

      return FilledButton.icon(
        onPressed: _isSaving
            ? null
            : () => _markLineDone(orderId: entry.order.id, line: entry.line),
        icon: const Icon(Icons.done_rounded),
        label: const Text('Done'),
      );
    }

    if (!_canPrioritizeEntry(entry)) {
      return null;
    }

    return PopupMenuButton<_StageRowAction>(
      enabled: !_isSaving,
      onSelected: (_StageRowAction action) {
        _handleStageRowAction(entry, action);
      },
      itemBuilder: (BuildContext context) =>
          const <PopupMenuEntry<_StageRowAction>>[
            PopupMenuItem<_StageRowAction>(
              value: _StageRowAction.prioritizeLine(),
              child: Text('Prioritize Line'),
            ),
          ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: context.shellPanelColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.shellBorderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.priority_high_rounded,
              size: 18,
              color: context.shellPrimaryTextColor,
            ),
            const SizedBox(width: 8),
            Text(
              'Prioritize',
              style: context.theme.textTheme.labelLarge?.copyWith(
                color: context.shellPrimaryTextColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.arrow_drop_down_rounded,
              size: 18,
              color: context.shellPrimaryTextColor,
            ),
          ],
        ),
      ),
    );
  }

  List<_PackingTempBinGroup> _buildPackingTempBinGroups() {
    if (widget.stageLabel != 'Packing') {
      return const <_PackingTempBinGroup>[];
    }

    final String query = _searchQuery.trim().toLowerCase();
    final Map<String, List<ProductionPackingTempBinItemRecord>>
    rowsByTempBinId = <String, List<ProductionPackingTempBinItemRecord>>{};

    for (final ProductionPackingTempBinItemRecord item
        in _packingTempBinItems) {
      if (_selectedPoNumber != null && item.poNumber != _selectedPoNumber) {
        continue;
      }
      rowsByTempBinId
          .putIfAbsent(
            item.tempBinId,
            () => <ProductionPackingTempBinItemRecord>[],
          )
          .add(item);
    }

    final List<_PackingTempBinGroup> groups = <_PackingTempBinGroup>[];
    for (final List<ProductionPackingTempBinItemRecord> items
        in rowsByTempBinId.values) {
      if (items.isEmpty) {
        continue;
      }

      final ProductionPackingTempBinItemRecord first = items.first;

      final _PackingTempBinGroup group = _PackingTempBinGroup(
        tempBinId: first.tempBinId,
        tempBinCode: first.tempBinCode,
        warehouseId: first.warehouseId,
        productionOrderId: first.productionOrderId,
        productionOrderDetailId: first.productionOrderDetailId,
        productVariantId: first.productVariantId,
        poNumber: first.poNumber,
        customerName: first.customerName,
        lineNumber: first.lineNumber,
        requestedQuantity: first.requestedQuantity,
        sku: first.sku,
        productName: first.productName,
        productCode: first.productCode,
        variantLabel: first.variantLabel,
        stagedCount: first.quantity,
        tempBinCreatedAt: first.tempBinCreatedAt,
        firstScannedAt: first.tempBinCreatedAt ?? first.lastScannedAt,
        lastScannedAt: first.lastScannedAt ?? first.tempBinCreatedAt,
        items: List<ProductionPackingTempBinItemRecord>.unmodifiable(items),
      );

      final bool matches =
          query.isEmpty ||
          <String>[
            group.tempBinCode,
            group.poNumber,
            group.customerName ?? '',
            group.productName,
            group.productCode,
            group.sku,
            group.variantLabel,
            'line ${group.lineNumber}',
          ].any((String value) => value.toLowerCase().contains(query));
      if (matches) {
        groups.add(group);
      }
    }

    groups.sort((_PackingTempBinGroup left, _PackingTempBinGroup right) {
      final DateTime leftTime =
          left.lastScannedAt ??
          left.tempBinCreatedAt ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final DateTime rightTime =
          right.lastScannedAt ??
          right.tempBinCreatedAt ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return rightTime.compareTo(leftTime);
    });

    return groups;
  }
}
