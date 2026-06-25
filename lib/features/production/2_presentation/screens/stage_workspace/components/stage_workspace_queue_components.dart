part of 'package:production_inventory_system/features/production/2_presentation/screens/production_stage_workspace_screen.dart';

class _StageQueueTable extends StatelessWidget {
  const _StageQueueTable({
    required this.stageLabel,
    required this.selectedTab,
    required this.entries,
    required this.issueEntries,
    required this.tempBinGroups,
    required this.isLoadingTempBinItems,
    required this.tempBinError,
    required this.cuttingJobs,
    required this.isLoadingCuttingJobs,
    required this.cuttingJobsError,
    required this.emptyMessage,
    required this.selectedLineId,
    required this.selectedIssueItemId,
    required this.warehouseName,
    required this.currentWarehouseId,
    required this.warehouseLines,
    required this.warehouseLineRecords,
    required this.stageQueueItemByDetailId,
    required this.actualItemCountForLine,
    required this.hasQueueActionsForLine,
    required this.hasAssignedWarehouseLineForLine,
    required this.isWarehouseLineWorking,
    required this.requireSelectionForQueueActions,
    required this.canUpdateProductionOrders,
    required this.stageStatusForActions,
    required this.canPrioritizeLine,
    required this.onSelect,
    required this.onHighlightEntry,
    required this.onIssueSelect,
    required this.onHighlightIssueEntry,
    required this.onCuttingJobAction,
    required this.onMultipleCuttingPartialDone,
    required this.onStageActionSelected,
    required this.onIssueActionSelected,
    required this.onMoveTempBinToOpenBin,
    this.expandBody = true,
  });

  final String stageLabel;
  final _QueueTableTab selectedTab;
  final List<_StageQueueDetailEntry> entries;
  final List<_StageIssueItemEntry> issueEntries;
  final List<_PackingTempBinGroup> tempBinGroups;
  final bool isLoadingTempBinItems;
  final String? tempBinError;
  final List<ProductionCuttingJob> cuttingJobs;
  final bool isLoadingCuttingJobs;
  final String? cuttingJobsError;
  final String emptyMessage;
  final String? selectedLineId;
  final String? selectedIssueItemId;
  final String warehouseName;
  final String currentWarehouseId;
  final List<WarehouseLine> warehouseLines;
  final List<WarehouseLineRecord> warehouseLineRecords;
  final Map<String, ProductionStageQueueItem> stageQueueItemByDetailId;
  final int Function(ProductionOrderLineDetail line) actualItemCountForLine;
  final bool Function(String lineId) hasQueueActionsForLine;
  final bool Function(String lineId) hasAssignedWarehouseLineForLine;
  final bool Function(String warehouseLineId) isWarehouseLineWorking;
  final bool requireSelectionForQueueActions;
  final bool canUpdateProductionOrders;
  final String Function(ProductionOrderLineDetail line) stageStatusForActions;
  final bool Function(_StageQueueDetailEntry entry) canPrioritizeLine;
  final ValueChanged<_StageQueueDetailEntry> onSelect;
  final ValueChanged<_StageQueueDetailEntry> onHighlightEntry;
  final ValueChanged<_StageIssueItemEntry> onIssueSelect;
  final ValueChanged<_StageIssueItemEntry> onHighlightIssueEntry;
  final Future<void> Function(ProductionCuttingJob, _CuttingJobAction)
  onCuttingJobAction;
  final Future<void> Function(List<ProductionCuttingJob>)
  onMultipleCuttingPartialDone;
  final Future<void> Function(_StageQueueDetailEntry, _StageRowAction)
  onStageActionSelected;
  final Future<void> Function(_StageIssueItemEntry, _IssueItemAction)
  onIssueActionSelected;
  final Future<void> Function(_PackingTempBinGroup) onMoveTempBinToOpenBin;
  final bool expandBody;

  @override
  Widget build(BuildContext context) {
    final bool hideActionColumnForCutting = stageLabel == 'Cutting';

    if (selectedTab == _QueueTableTab.cuttingJobs) {
      return _CuttingJobsTable(
        jobs: cuttingJobs,
        isLoading: isLoadingCuttingJobs,
        errorMessage: cuttingJobsError,
        onActionSelected: onCuttingJobAction,
        onMultiplePartialDone: onMultipleCuttingPartialDone,
        expandBody: expandBody,
      );
    }

    if (selectedTab == _QueueTableTab.tempBinItems) {
      return _PackingTempBinGroupsTable(
        groups: tempBinGroups,
        isLoading: isLoadingTempBinItems,
        errorMessage: tempBinError,
        emptyMessage: emptyMessage,
        onMoveToOpenBin: onMoveTempBinToOpenBin,
        expandBody: expandBody,
      );
    }

    if (selectedTab != _QueueTableTab.queue) {
      return _StageIssueItemTable(
        tab: selectedTab,
        entries: issueEntries,
        emptyMessage: emptyMessage,
        selectedIssueItemId: selectedIssueItemId,
        warehouseName: warehouseName,
        onSelect: onIssueSelect,
        onHighlightEntry: onHighlightIssueEntry,
        onActionSelected: onIssueActionSelected,
        expandBody: expandBody,
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            decoration: BoxDecoration(
              color: context.shellPanelMutedColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border(
                bottom: BorderSide(color: context.shellBorderColor),
              ),
            ),
            child: Row(
              children: <Widget>[
                _StageTableHeaderCell(flex: 27, label: 'PO Detail'),
                _StageTableHeaderCell(flex: 38, label: 'Item'),
                _StageTableHeaderCell(flex: 11, label: 'Qty'),
                _StageTableHeaderCell(flex: 16, label: 'Due'),
                if (!hideActionColumnForCutting)
                  _StageTableHeaderCell(flex: 14, label: 'Action'),
              ],
            ),
          ),
          if (expandBody)
            Expanded(
              child: entries.isEmpty
                  ? _StageEmptyState(message: emptyMessage)
                  : ListView.separated(
                      itemCount: entries.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: context.shellBorderColor),
                      itemBuilder: (BuildContext context, int index) {
                        final _StageQueueDetailEntry entry = entries[index];
                        final bool isSelected = selectedLineId == entry.line.id;
                        final bool showActionMenu =
                            !requireSelectionForQueueActions || isSelected;
                        final bool hasAssignedWarehouseLine =
                            hasAssignedWarehouseLineForLine(entry.line.id);
                        // final bool showActionMenu =
                        //     stageLabel != 'Embroidery' || isSelected;
                        final List<_StageRowAction> assignedActions =
                            hasAssignedWarehouseLine
                            ? _assignedActionsForStage(
                                stageLabel,
                                stageStatusForActions(entry.line),
                              )
                            : const <_StageRowAction>[];
                        final bool isWorking = assignedActions.isNotEmpty;
                        final bool canPrioritize = canPrioritizeLine(entry);

                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => onSelect(entry),
                            child: Container(
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? context.shellPanelMutedColor
                                    : Colors.transparent,
                                border: Border(
                                  left: BorderSide(
                                    color: isSelected
                                        ? context.shellAccentColor
                                        : Colors.transparent,
                                    width: 3,
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                  vertical: 16,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Expanded(
                                      flex: 27,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            entry.order.poNumber,
                                            style: context
                                                .theme
                                                .textTheme
                                                .titleMedium
                                                ?.copyWith(
                                                  color: context
                                                      .shellPrimaryTextColor,
                                                ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            entry.order.customerName,
                                            style: context
                                                .theme
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  color: context
                                                      .shellMutedTextColor,
                                                ),
                                          ),
                                          if (isWorking) ...<Widget>[
                                            const SizedBox(height: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: context
                                                    .shellPanelMutedColor,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color:
                                                      context.shellBorderColor,
                                                ),
                                              ),
                                              child: Text(
                                                'Working',
                                                style: context
                                                    .theme
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color: context
                                                          .shellPrimaryTextColor,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      flex: 38,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            entry.line.productName,
                                            style: context
                                                .theme
                                                .textTheme
                                                .titleMedium
                                                ?.copyWith(
                                                  color: context
                                                      .shellPrimaryTextColor,
                                                ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            _stageItemSubtitle(entry.line),
                                            style: context
                                                .theme
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  color: context
                                                      .shellMutedTextColor,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      flex: 11,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            '${entry.line.requestedQuantity}',
                                            style: context
                                                .theme
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  color: context
                                                      .shellPrimaryTextColor,
                                                ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${actualItemCountForLine(entry.line)} actual items',
                                            style: context
                                                .theme
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: context
                                                      .shellMutedTextColor,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      flex: 16,
                                      child: Text(
                                        _formatShortDate(entry.order.dueDate),
                                        style: context
                                            .theme
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellPrimaryTextColor,
                                            ),
                                      ),
                                    ),
                                    if (!hideActionColumnForCutting)
                                      Expanded(
                                        flex: 14,
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: showActionMenu
                                              ? PopupMenuButton<
                                                  _StageRowAction
                                                >(
                                                  onOpened: () =>
                                                      onHighlightEntry(entry),
                                                  onSelected:
                                                      (_StageRowAction action) {
                                                        onHighlightEntry(entry);
                                                        onStageActionSelected(
                                                          entry,
                                                          action,
                                                        );
                                                      },
                                                  itemBuilder: (BuildContext context) {
                                                    final ProductionStageQueueItem?
                                                    existingQueueItem =
                                                        stageQueueItemByDetailId[entry
                                                            .line
                                                            .id];
                                                    final ProductionStageQueueItem
                                                    queueItem = ProductionStageQueueItem(
                                                      warehouseId:
                                                          currentWarehouseId,
                                                      stageId: existingQueueItem
                                                          ?.stageId,
                                                      warehouseLineId: entry
                                                          .line
                                                          .warehouseLineId,
                                                      productionOrderDetailId:
                                                          entry.line.id,
                                                      queueType:
                                                          selectedTab ==
                                                              _QueueTableTab
                                                                  .redo
                                                          ? 'redo'
                                                          : 'normal',
                                                      stageCode:
                                                          resolveStageCodeFromRoute(
                                                            _routeLocationForStageLabel(
                                                              stageLabel,
                                                            ),
                                                          ),
                                                    );
                                                    final List<
                                                      WarehouseLineCandidate
                                                    >
                                                    assignableCandidates =
                                                        getWarehouseLineCandidatesForItem(
                                                          queueItem,
                                                          warehouseLineRecords,
                                                        );
                                                    final bool hasQueueActions =
                                                        hasQueueActionsForLine(
                                                          entry.line.id,
                                                        );
                                                    final List<
                                                      PopupMenuEntry<
                                                        _StageRowAction
                                                      >
                                                    >
                                                    items =
                                                        <
                                                          PopupMenuEntry<
                                                            _StageRowAction
                                                          >
                                                        >[
                                                          PopupMenuItem<
                                                            _StageRowAction
                                                          >(
                                                            enabled: false,
                                                            height: 32,
                                                            child: Text(
                                                              hasAssignedWarehouseLine &&
                                                                      assignedActions
                                                                          .isNotEmpty
                                                                  ? 'Stage action'
                                                                  : isWorking
                                                                  ? 'Working line'
                                                                  : canPrioritize
                                                                  ? 'Queue line'
                                                                  : 'No actions',
                                                              style: context
                                                                  .theme
                                                                  .textTheme
                                                                  .labelLarge
                                                                  ?.copyWith(
                                                                    color: context
                                                                        .shellMutedTextColor,
                                                                  ),
                                                            ),
                                                          ),
                                                          const PopupMenuDivider(),
                                                        ];

                                                    if (!hasQueueActions &&
                                                        !hasAssignedWarehouseLine &&
                                                        assignedActions
                                                            .isEmpty) {
                                                      items.add(
                                                        const PopupMenuItem<
                                                          _StageRowAction
                                                        >(
                                                          enabled: false,
                                                          child: Text(
                                                            'No actions available.',
                                                          ),
                                                        ),
                                                      );
                                                    } else if (assignableCandidates
                                                        .isNotEmpty) {
                                                      if (items.length > 1) {
                                                        items.add(
                                                          const PopupMenuDivider(),
                                                        );
                                                      }
                                                      if (isWorking) {
                                                        items.add(
                                                          const PopupMenuItem<
                                                            _StageRowAction
                                                          >(
                                                            enabled: false,
                                                            child: Text(
                                                              'Assign warehouse line disabled while working.',
                                                            ),
                                                          ),
                                                        );
                                                      } else {
                                                        items.addAll(
                                                          assignableCandidates.map((
                                                            WarehouseLineCandidate
                                                            candidate,
                                                          ) {
                                                            final WarehouseLineRecord
                                                            record =
                                                                candidate.line;
                                                            final bool
                                                            lineIsWorking =
                                                                candidate
                                                                    .isUnavailable ||
                                                                isWarehouseLineWorking(
                                                                  record.id,
                                                                );
                                                            final bool
                                                            canAssignCandidate =
                                                                canUpdateProductionOrders &&
                                                                !isWorking &&
                                                                !candidate
                                                                    .isUnavailable &&
                                                                !candidate
                                                                    .isAssigned;
                                                            final String
                                                            lineStageLabel =
                                                                record.stageName
                                                                        ?.trim()
                                                                        .isNotEmpty ==
                                                                    true
                                                                ? record
                                                                      .stageName!
                                                                      .trim()
                                                                : record.stageCode
                                                                          ?.trim()
                                                                          .isNotEmpty ==
                                                                      true
                                                                ? record
                                                                      .stageCode!
                                                                      .trim()
                                                                      .toUpperCase()
                                                                : stageLabel;
                                                            final String
                                                            blockedReason =
                                                                !canUpdateProductionOrders
                                                                ? 'no permission'
                                                                : isWorking
                                                                ? 'detail is working'
                                                                : candidate
                                                                      .isAssigned
                                                                ? 'already assigned'
                                                                : lineIsWorking
                                                                ? 'line is working'
                                                                : '';
                                                            return PopupMenuItem<
                                                              _StageRowAction
                                                            >(
                                                              enabled:
                                                                  canAssignCandidate,
                                                              value:
                                                                  !canAssignCandidate
                                                                  ? null
                                                                  : _StageRowAction.assignWarehouseLine(
                                                                      record.id,
                                                                      record
                                                                          .name,
                                                                    ),
                                                              child: Text(
                                                                candidate
                                                                        .isAssigned
                                                                    ? '${record.name} • $lineStageLabel (assigned)'
                                                                    : lineIsWorking
                                                                    ? '${record.name} • $lineStageLabel (working)'
                                                                    : blockedReason
                                                                          .isNotEmpty
                                                                    ? '${record.name} • $lineStageLabel ($blockedReason)'
                                                                    : '${record.name} • $lineStageLabel',
                                                              ),
                                                            );
                                                          }),
                                                        );
                                                      }
                                                    } else {
                                                      items.add(
                                                        const PopupMenuItem<
                                                          _StageRowAction
                                                        >(
                                                          enabled: false,
                                                          child: Text(
                                                            'No warehouse lines are available for this stage.',
                                                          ),
                                                        ),
                                                      );
                                                    }

                                                    if (hasQueueActions &&
                                                        canUpdateProductionOrders &&
                                                        canPrioritize) {
                                                      items.add(
                                                        const PopupMenuItem<
                                                          _StageRowAction
                                                        >(
                                                          value:
                                                              _StageRowAction.prioritizeLine(),
                                                          child: Text(
                                                            'Prioritize Line',
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                    items.addAll(
                                                      assignedActions.map(
                                                        (
                                                          _StageRowAction
                                                          action,
                                                        ) =>
                                                            PopupMenuItem<
                                                              _StageRowAction
                                                            >(
                                                              value: action,
                                                              child: Text(
                                                                action.label,
                                                              ),
                                                            ),
                                                      ),
                                                    );

                                                    items.addAll(const <
                                                      PopupMenuEntry<
                                                        _StageRowAction
                                                      >
                                                    >[
                                                      PopupMenuDivider(),
                                                      PopupMenuItem<
                                                        _StageRowAction
                                                      >(
                                                        enabled: false,
                                                        height: 32,
                                                        child: Text(
                                                          'Item action',
                                                        ),
                                                      ),
                                                      PopupMenuItem<
                                                        _StageRowAction
                                                      >(
                                                        value:
                                                            _StageRowAction.holdItem(),
                                                        child: Text(
                                                          'Hold item',
                                                        ),
                                                      ),
                                                      PopupMenuItem<
                                                        _StageRowAction
                                                      >(
                                                        value:
                                                            _StageRowAction.rejectItem(),
                                                        child: Text(
                                                          'Reject item',
                                                        ),
                                                      ),
                                                      PopupMenuItem<
                                                        _StageRowAction
                                                      >(
                                                        value:
                                                            _StageRowAction.sendToStain(),
                                                        child: Text(
                                                          'Send to stain',
                                                        ),
                                                      ),
                                                    ]);
                                                    return items;
                                                  },
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 14,
                                                          vertical: 10,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: context
                                                          .shellPanelColor,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                      border: Border.all(
                                                        color: context
                                                            .shellBorderColor,
                                                      ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: <Widget>[
                                                        Icon(
                                                          Icons
                                                              .more_horiz_rounded,
                                                          size: 18,
                                                          color: context
                                                              .shellPrimaryTextColor,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                )
                                              : Text(
                                                  'Tap row',
                                                  style: context
                                                      .theme
                                                      .textTheme
                                                      .labelMedium
                                                      ?.copyWith(
                                                        color: context
                                                            .shellMutedTextColor,
                                                      ),
                                                ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            )
          else
            entries.isEmpty
                ? _StageEmptyState(message: emptyMessage)
                : ListView.separated(
                    itemCount: entries.length,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: context.shellBorderColor),
                    itemBuilder: (BuildContext context, int index) {
                      final _StageQueueDetailEntry entry = entries[index];
                      final bool isSelected = selectedLineId == entry.line.id;
                      final bool hasAssignedWarehouseLine =
                          hasAssignedWarehouseLineForLine(entry.line.id);
                      final bool showActionMenu =
                          !requireSelectionForQueueActions || isSelected;
                      final List<_StageRowAction> assignedActions =
                          hasAssignedWarehouseLine
                          ? _assignedActionsForStage(
                              stageLabel,
                              stageStatusForActions(entry.line),
                            )
                          : const <_StageRowAction>[];
                      final bool isWorking = assignedActions.isNotEmpty;
                      final bool canPrioritize = canPrioritizeLine(entry);

                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => onSelect(entry),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? context.shellPanelMutedColor
                                  : Colors.transparent,
                              border: Border(
                                left: BorderSide(
                                  color: isSelected
                                      ? context.shellAccentColor
                                      : Colors.transparent,
                                  width: 3,
                                ),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 16,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Expanded(
                                    flex: 27,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          entry.order.poNumber,
                                          style: context
                                              .theme
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                color: context
                                                    .shellPrimaryTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          entry.order.customerName,
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                        if (isWorking) ...<Widget>[
                                          const SizedBox(height: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  context.shellPanelMutedColor,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: context.shellBorderColor,
                                              ),
                                            ),
                                            child: Text(
                                              'Working',
                                              style: context
                                                  .theme
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: context
                                                        .shellPrimaryTextColor,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 38,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          entry.line.productName,
                                          style: context
                                              .theme
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                color: context
                                                    .shellPrimaryTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          _stageItemSubtitle(entry.line),
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 11,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          '${entry.line.requestedQuantity}',
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color: context
                                                    .shellPrimaryTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${actualItemCountForLine(entry.line)} actual items',
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 16,
                                    child: Text(
                                      _formatShortDate(entry.order.dueDate),
                                      style: context.theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color:
                                                context.shellPrimaryTextColor,
                                          ),
                                    ),
                                  ),
                                  if (!hideActionColumnForCutting)
                                    Expanded(
                                      flex: 14,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: showActionMenu
                                            ? PopupMenuButton<_StageRowAction>(
                                                onOpened: () =>
                                                    onHighlightEntry(entry),
                                                onSelected:
                                                    (_StageRowAction action) {
                                                      onHighlightEntry(entry);
                                                      onStageActionSelected(
                                                        entry,
                                                        action,
                                                      );
                                                    },
                                                itemBuilder: (BuildContext context) {
                                                  final List<
                                                    PopupMenuEntry<
                                                      _StageRowAction
                                                    >
                                                  >
                                                  items =
                                                      <
                                                        PopupMenuEntry<
                                                          _StageRowAction
                                                        >
                                                      >[
                                                        PopupMenuItem<
                                                          _StageRowAction
                                                        >(
                                                          enabled: false,
                                                          height: 32,
                                                          child: Text(
                                                            hasAssignedWarehouseLine &&
                                                                    assignedActions
                                                                        .isNotEmpty
                                                                ? 'Stage action'
                                                                : isWorking
                                                                ? 'Working'
                                                                : 'Assign warehouse line',
                                                          ),
                                                        ),
                                                      ];
                                                  final ProductionStageQueueItem?
                                                  existingQueueItem =
                                                      stageQueueItemByDetailId[entry
                                                          .line
                                                          .id];
                                                  final ProductionStageQueueItem
                                                  queueItem = ProductionStageQueueItem(
                                                    warehouseId:
                                                        currentWarehouseId,
                                                    stageId: existingQueueItem
                                                        ?.stageId,
                                                    warehouseLineId: entry
                                                        .line
                                                        .warehouseLineId,
                                                    productionOrderDetailId:
                                                        entry.line.id,
                                                    queueType:
                                                        selectedTab ==
                                                            _QueueTableTab.redo
                                                        ? 'redo'
                                                        : 'normal',
                                                    stageCode:
                                                        resolveStageCodeFromRoute(
                                                          _routeLocationForStageLabel(
                                                            stageLabel,
                                                          ),
                                                        ),
                                                  );
                                                  final List<
                                                    WarehouseLineCandidate
                                                  >
                                                  assignableCandidates =
                                                      getWarehouseLineCandidatesForItem(
                                                        queueItem,
                                                        warehouseLineRecords,
                                                      );
                                                  final bool hasQueueActions =
                                                      hasQueueActionsForLine(
                                                        entry.line.id,
                                                      );
                                                  debugPrint(
                                                    '[StageAssignMenu] detailId=${entry.line.id} po=${entry.order.poNumber} stage=$stageLabel canUpdate=$canUpdateProductionOrders candidates=${assignableCandidates.length} hasQueueActions=$hasQueueActions isWorking=$isWorking hasAssigned=$hasAssignedWarehouseLine selectedTab=$selectedTab',
                                                  );

                                                  if (hasAssignedWarehouseLine &&
                                                      assignedActions
                                                          .isNotEmpty) {
                                                    items.addAll(
                                                      assignedActions.map((
                                                        _StageRowAction action,
                                                      ) {
                                                        return PopupMenuItem<
                                                          _StageRowAction
                                                        >(
                                                          value: action,
                                                          child: Row(
                                                            children: <Widget>[
                                                              Icon(
                                                                action.icon,
                                                                size: 18,
                                                              ),
                                                              const SizedBox(
                                                                width: 10,
                                                              ),
                                                              Text(
                                                                action.label,
                                                              ),
                                                            ],
                                                          ),
                                                        );
                                                      }),
                                                    );
                                                  }

                                                  if (!hasQueueActions &&
                                                      !hasAssignedWarehouseLine &&
                                                      assignedActions.isEmpty) {
                                                    items.add(
                                                      const PopupMenuItem<
                                                        _StageRowAction
                                                      >(
                                                        enabled: false,
                                                        child: Text(
                                                          'No actions available.',
                                                        ),
                                                      ),
                                                    );
                                                  } else if (assignableCandidates
                                                      .isNotEmpty) {
                                                    debugPrint(
                                                      '[StageAssignMenu] showing assign section detailId=${entry.line.id} candidates=${assignableCandidates.length}',
                                                    );
                                                    if (items.length > 1) {
                                                      items.add(
                                                        const PopupMenuDivider(),
                                                      );
                                                    }
                                                    if (isWorking) {
                                                      debugPrint(
                                                        '[StageAssignMenu] assign disabled because detail is working detailId=${entry.line.id}',
                                                      );
                                                      items.add(
                                                        const PopupMenuItem<
                                                          _StageRowAction
                                                        >(
                                                          enabled: false,
                                                          child: Text(
                                                            'Assign warehouse line disabled while working.',
                                                          ),
                                                        ),
                                                      );
                                                    } else {
                                                      items.addAll(
                                                        assignableCandidates.map((
                                                          WarehouseLineCandidate
                                                          candidate,
                                                        ) {
                                                          final WarehouseLineRecord
                                                          record =
                                                              candidate.line;
                                                          final bool
                                                          lineIsWorking =
                                                              candidate
                                                                  .isUnavailable ||
                                                              isWarehouseLineWorking(
                                                                record.id,
                                                              );
                                                          final bool
                                                          canAssignCandidate =
                                                              canUpdateProductionOrders &&
                                                              !isWorking &&
                                                              !candidate
                                                                  .isUnavailable &&
                                                              !candidate
                                                                  .isAssigned;
                                                          final String
                                                          lineStageLabel =
                                                              record.stageName
                                                                      ?.trim()
                                                                      .isNotEmpty ==
                                                                  true
                                                              ? record
                                                                    .stageName!
                                                                    .trim()
                                                              : record.stageCode
                                                                        ?.trim()
                                                                        .isNotEmpty ==
                                                                    true
                                                              ? record
                                                                    .stageCode!
                                                                    .trim()
                                                                    .toUpperCase()
                                                              : stageLabel;
                                                          debugPrint(
                                                            '[StageAssignMenu] candidate row line=${record.name} enabled=$canAssignCandidate isUnavailable=${candidate.isUnavailable} isAssigned=${candidate.isAssigned} lineIsWorking=$lineIsWorking canUpdate=$canUpdateProductionOrders detailIsWorking=$isWorking',
                                                          );
                                                          final String
                                                          blockedReason =
                                                              !canUpdateProductionOrders
                                                              ? 'no permission'
                                                              : isWorking
                                                              ? 'detail is working'
                                                              : candidate
                                                                    .isAssigned
                                                              ? 'already assigned'
                                                              : lineIsWorking
                                                              ? 'line is working'
                                                              : '';
                                                          return PopupMenuItem<
                                                            _StageRowAction
                                                          >(
                                                            enabled:
                                                                canAssignCandidate,
                                                            value:
                                                                !canAssignCandidate
                                                                ? null
                                                                : _StageRowAction.assignWarehouseLine(
                                                                    record.id,
                                                                    record.name,
                                                                  ),
                                                            child: Text(
                                                              candidate
                                                                      .isAssigned
                                                                  ? '${record.name} • $lineStageLabel (assigned)'
                                                                  : lineIsWorking
                                                                  ? '${record.name} • $lineStageLabel (working)'
                                                                  : blockedReason
                                                                        .isNotEmpty
                                                                  ? '${record.name} • $lineStageLabel ($blockedReason)'
                                                                  : '${record.name} • $lineStageLabel',
                                                            ),
                                                          );
                                                        }),
                                                      );
                                                    }
                                                  } else {
                                                    debugPrint(
                                                      '[StageAssignMenu] no assignable candidates detailId=${entry.line.id}',
                                                    );
                                                    items.add(
                                                      const PopupMenuItem<
                                                        _StageRowAction
                                                      >(
                                                        enabled: false,
                                                        child: Text(
                                                          'No warehouse lines are available for this stage.',
                                                        ),
                                                      ),
                                                    );
                                                  }

                                                  if (hasQueueActions &&
                                                      canUpdateProductionOrders &&
                                                      canPrioritize) {
                                                    items.addAll(const <
                                                      PopupMenuEntry<
                                                        _StageRowAction
                                                      >
                                                    >[
                                                      PopupMenuDivider(),
                                                      PopupMenuItem<
                                                        _StageRowAction
                                                      >(
                                                        value:
                                                            _StageRowAction.prioritizeLine(),
                                                        child: Text(
                                                          'Prioritize Line',
                                                        ),
                                                      ),
                                                    ]);
                                                  }

                                                  if (hasQueueActions) {
                                                    items.addAll(const <
                                                      PopupMenuEntry<
                                                        _StageRowAction
                                                      >
                                                    >[
                                                      PopupMenuDivider(),
                                                      PopupMenuItem<
                                                        _StageRowAction
                                                      >(
                                                        enabled: false,
                                                        height: 32,
                                                        child: Text(
                                                          'Item action',
                                                        ),
                                                      ),
                                                      PopupMenuItem<
                                                        _StageRowAction
                                                      >(
                                                        value:
                                                            _StageRowAction.holdItem(),
                                                        child: Text(
                                                          'Hold item',
                                                        ),
                                                      ),
                                                      PopupMenuItem<
                                                        _StageRowAction
                                                      >(
                                                        value:
                                                            _StageRowAction.rejectItem(),
                                                        child: Text(
                                                          'Reject item',
                                                        ),
                                                      ),
                                                      PopupMenuItem<
                                                        _StageRowAction
                                                      >(
                                                        value:
                                                            _StageRowAction.sendToStain(),
                                                        child: Text(
                                                          'Send to stain',
                                                        ),
                                                      ),
                                                    ]);
                                                  }
                                                  return items;
                                                },
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 10,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        context.shellPanelColor,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                    border: Border.all(
                                                      color: context
                                                          .shellBorderColor,
                                                    ),
                                                  ),
                                                  // Cutting queue uses Working lines actions for now.
                                                  // Keep this row-action trigger in place for other stages.
                                                  child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: <Widget>[
                                                        Icon(
                                                          hasAssignedWarehouseLine &&
                                                                  assignedActions
                                                                      .isNotEmpty
                                                              ? assignedActions
                                                                    .first
                                                                    .icon
                                                              : Icons
                                                                    .assignment_ind_rounded,
                                                          size: 18,
                                                          color: context
                                                              .shellPrimaryTextColor,
                                                        ),
                                                        const SizedBox(
                                                          width: 4,
                                                        ),
                                                        Icon(
                                                          Icons
                                                              .arrow_drop_down_rounded,
                                                          size: 18,
                                                          color: context
                                                              .shellPrimaryTextColor,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              )
                                            : Text(
                                                'Tap row',
                                                style: context
                                                    .theme
                                                    .textTheme
                                                    .labelMedium
                                                    ?.copyWith(
                                                      color: context
                                                          .shellMutedTextColor,
                                                    ),
                                              ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
        ],
      ),
    );
  }
}

List<_StageRowAction> _assignedActionsForStage(
  String stageLabel,
  String? stageStatus,
) {
  return switch (stageLabel) {
    'Cutting' when stageStatus == 'cutting' => const <_StageRowAction>[
      _StageRowAction.markDone(),
    ],
    'Embroidery' when stageStatus == 'embroidering' => const <_StageRowAction>[
      _StageRowAction.markDone(),
    ],
    'Sewing' when stageStatus == 'sewing' => const <_StageRowAction>[
      _StageRowAction.markDone(),
    ],
    'Printing' when stageStatus == 'printing' => const <_StageRowAction>[
      _StageRowAction.markDone(),
    ],
    'QC' when stageStatus == 'qc' => const <_StageRowAction>[
      _StageRowAction.inspect(),
      _StageRowAction.passRemaining(),
    ],
    'Packing' => const <_StageRowAction>[_StageRowAction.packItem()],
    _ => const <_StageRowAction>[],
  };
}

class _StageTableHeaderCell extends StatelessWidget {
  const _StageTableHeaderCell({required this.flex, required this.label});

  final int flex;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Text(
        label.toUpperCase(),
        style: context.theme.textTheme.labelSmall?.copyWith(
          color: context.shellMutedTextColor,
          letterSpacing: 1.3,
        ),
      ),
    );
  }
}

class _StageStatusPill extends StatelessWidget {
  const _StageStatusPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Text(
        label,
        style: context.theme.textTheme.bodySmall?.copyWith(
          color: context.shellPrimaryTextColor,
        ),
      ),
    );
  }
}

class _PackingTempBinGroupsTable extends StatelessWidget {
  const _PackingTempBinGroupsTable({
    required this.groups,
    required this.isLoading,
    required this.errorMessage,
    required this.emptyMessage,
    required this.onMoveToOpenBin,
    required this.expandBody,
  });

  final List<_PackingTempBinGroup> groups;
  final bool isLoading;
  final String? errorMessage;
  final String emptyMessage;
  final Future<void> Function(_PackingTempBinGroup) onMoveToOpenBin;
  final bool expandBody;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (isLoading) {
      child = const Center(child: BrandedLoadingIndicator());
    } else if (errorMessage != null) {
      child = _StageEmptyState(message: errorMessage!);
    } else if (groups.isEmpty) {
      child = _StageEmptyState(message: emptyMessage);
    } else {
      child = ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: groups.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (BuildContext context, int index) {
          final _PackingTempBinGroup group = groups[index];
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.shellPanelMutedColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.shellBorderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            group.tempBinCode,
                            style: context.theme.textTheme.titleMedium
                                ?.copyWith(
                                  color: context.shellPrimaryTextColor,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${group.poNumber} • Line ${group.lineNumber}',
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellPrimaryTextColor,
                            ),
                          ),
                          if ((group.customerName ?? '').trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                group.customerName!,
                                style: context.theme.textTheme.bodySmall
                                    ?.copyWith(
                                      color: context.shellMutedTextColor,
                                    ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: () => onMoveToOpenBin(group),
                      child: const Text('Move to open bin'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _StageStatusPill(label: '${group.stagedCount} staged'),
                    _StageStatusPill(label: 'Req ${group.requestedQuantity}'),
                    _StageStatusPill(
                      label: _packingTempBinTimeLabel(group.lastScannedAt),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${group.productName} • ${group.sku}',
                  style: context.theme.textTheme.bodyLarge?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  group.variantLabel.isNotEmpty
                      ? group.variantLabel
                      : '${group.productCode} • ${group.sku}',
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

    if (!expandBody) {
      return SizedBox(height: 520, child: child);
    }

    return Expanded(child: child);
  }
}

String _packingTempBinTimeLabel(DateTime? value) {
  if (value == null) {
    return 'No scans yet';
  }
  final DateTime local = value.toLocal();
  final String month = local.month.toString().padLeft(2, '0');
  final String day = local.day.toString().padLeft(2, '0');
  final String hour = local.hour.toString().padLeft(2, '0');
  final String minute = local.minute.toString().padLeft(2, '0');
  return 'Last scan $month/$day $hour:$minute';
}

String _poDetailLabel(_StageQueueDetailEntry entry) {
  return '${entry.order.poNumber} / Line ${entry.line.lineNumber} / '
      '${entry.line.productName} / ${entry.line.color} / '
      '${entry.line.size} / ${entry.line.quantity} ${entry.line.unit}';
}

String _stageItemSubtitle(ProductionOrderLineDetail line) {
  final List<String> parts = <String>[
    line.sku.trim(),
    line.color.trim(),
    line.size.trim(),
  ].where((String value) => value.isNotEmpty).toList(growable: false);

  if (parts.isEmpty) {
    final String fallback = line.productCode.trim();
    return fallback.isEmpty ? 'No variant details' : fallback;
  }

  return parts.join(' • ');
}

String _fabricKeyForLine(ProductionOrderLineDetail line) {
  final String? fabricId = line.fabricId?.trim();
  if (fabricId != null && fabricId.isNotEmpty) {
    return 'fabric-id:$fabricId';
  }

  final String? fabricName = line.fabricName?.trim().toLowerCase();
  if (fabricName != null && fabricName.isNotEmpty) {
    return 'fabric-name:$fabricName';
  }

  return 'product-color:${line.productCode.trim().toLowerCase()}|'
      '${line.color.trim().toLowerCase()}';
}

String _fabricLabelForLine(ProductionOrderLineDetail line) {
  final String? fabricName = line.fabricName?.trim();
  if (fabricName != null && fabricName.isNotEmpty) {
    return fabricName;
  }

  return '${line.productCode} / ${line.color}';
}
