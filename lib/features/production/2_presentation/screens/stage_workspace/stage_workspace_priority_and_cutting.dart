part of 'package:production_inventory_system/features/production/2_presentation/screens/production_stage_workspace_screen.dart';

class _WorkingStageLineActionRequest {
  const _WorkingStageLineActionRequest({
    required this.entry,
    required this.action,
  });

  final _WorkingStageLineEntry entry;
  final _StageRowAction action;
}

extension _StageWorkspacePriorityAndCutting
    on _ProductionStageWorkspaceScreenState {
  bool _canPrioritizeEntry(_StageQueueDetailEntry entry) {
    if (!_canUpdateProductionOrders ||
        _queueTableTab != _QueueTableTab.queue ||
        _detailIsOnWorkingLine(entry.line) ||
        _warehouseLines.isEmpty) {
      return false;
    }

    if (widget.stageLabel == 'Cutting') {
      return false;
    }

    return _priorityCandidatesForEntry(entry).isNotEmpty;
  }

  List<_WorkingStageLineEntry> _workingStageLineEntries() {
    final List<_WorkingStageLineEntry> entries = <_WorkingStageLineEntry>[];

    for (final WarehouseLine warehouseLine in _warehouseLines) {
      if (!_isWarehouseLineWorking(warehouseLine.id)) {
        continue;
      }

      for (final ProductionOrderDetail order in _orders) {
        for (final ProductionOrderLineDetail line in order.lines) {
          final List<ProductionUnitItem> activeItems =
              _activeStageQueueItemsForLine(line.id)
                  .where((ProductionUnitItem item) {
                    return item.warehouseLineId == warehouseLine.id;
                  })
                  .toList(growable: false);
          final ProductionCuttingJob? activeCuttingJob =
              widget.stageLabel == 'Cutting'
              ? _cuttingJobs
                    .where((ProductionCuttingJob job) {
                      return job.isActive &&
                          job.remainingCount > 0 &&
                          job.warehouseLineId == warehouseLine.id &&
                          job.productionOrderDetailId == line.id;
                    })
                    .cast<ProductionCuttingJob?>()
                    .firstWhere(
                      (ProductionCuttingJob? job) => job != null,
                      orElse: () => null,
                    )
              : null;
          final bool usesSummaryAssignment =
              activeItems.isEmpty &&
              !_hasGeneratedItemsForLine(line.id) &&
              line.warehouseLineId == warehouseLine.id &&
              _detailIsOnWorkingLine(line);
          final bool usesActiveCuttingJob = activeCuttingJob != null;
          if (activeItems.isEmpty &&
              !usesSummaryAssignment &&
              !usesActiveCuttingJob) {
            continue;
          }

          entries.add(
            _WorkingStageLineEntry(
              warehouseLine: warehouseLine,
              detailEntry: _StageQueueDetailEntry(order: order, line: line),
              queueItems: activeItems
                  .where((ProductionUnitItem item) => !_isRedoItem(item))
                  .toList(growable: false),
              redoItems: activeItems.where(_isRedoItem).toList(growable: false),
            ),
          );
        }
      }
    }

    return entries;
  }

  Future<void> _showWorkingLinesSheet() async {
    final List<_WorkingStageLineEntry> entries = _workingStageLineEntries();
    final _WorkingStageLineActionRequest?
    selected = await showModalBottomSheet<_WorkingStageLineActionRequest>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        String? selectedCuttingLineId =
            widget.stageLabel == 'Cutting' && entries.isNotEmpty
            ? entries.first.warehouseLine.id
            : null;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            final _WorkingStageLineEntry? selectedCuttingEntry =
                widget.stageLabel == 'Cutting' && selectedCuttingLineId != null
                ? entries
                      .where(
                        (_WorkingStageLineEntry entry) =>
                            entry.warehouseLine.id == selectedCuttingLineId,
                      )
                      .cast<_WorkingStageLineEntry?>()
                      .firstWhere(
                        (_WorkingStageLineEntry? entry) => entry != null,
                        orElse: () => null,
                      )
                : null;

            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.78,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'Working lines',
                        style: context.theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${widget.stageLabel} lines currently working in this warehouse.',
                        style: context.theme.textTheme.bodyMedium?.copyWith(
                          color: context.shellMutedTextColor,
                        ),
                      ),
                      if (widget.stageLabel == 'Cutting' &&
                          selectedCuttingEntry != null) ...<Widget>[
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: _isSaving
                                ? null
                                : () => Navigator.of(context).pop(
                                    _WorkingStageLineActionRequest(
                                      entry: selectedCuttingEntry,
                                      action:
                                          const _StageRowAction.startCutting(),
                                    ),
                                  ),
                            icon: const Icon(Icons.content_cut_rounded),
                            label: const Text('Start Cutting'),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      if (entries.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Text(
                            'No line is currently working this stage.',
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellMutedTextColor,
                            ),
                          ),
                        )
                      else
                        Flexible(
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: entries.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (BuildContext context, int index) {
                              final _WorkingStageLineEntry entry =
                                  entries[index];
                              final bool isSelectedForCutting =
                                  widget.stageLabel == 'Cutting' &&
                                  selectedCuttingLineId ==
                                      entry.warehouseLine.id;
                              final int activeCount =
                                  entry.queueItems.length +
                                  entry.redoItems.length;
                              final String quantityLabel = activeCount > 0
                                  ? '$activeCount active item(s)'
                                  : '${entry.detailEntry.line.quantity} assigned item(s)';

                              return Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: widget.stageLabel == 'Cutting'
                                      ? () {
                                          setModalState(() {
                                            selectedCuttingLineId =
                                                entry.warehouseLine.id;
                                          });
                                        }
                                      : null,
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: context.shellPanelMutedColor,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isSelectedForCutting
                                            ? context.shellAccentColor
                                            : context.shellBorderColor,
                                        width: isSelectedForCutting ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          entry.warehouseLine.name,
                                          style: context
                                              .theme
                                              .textTheme
                                              .titleMedium,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          '${entry.detailEntry.order.poNumber} / '
                                          'Line ${entry.detailEntry.line.lineNumber} / '
                                          '${entry.detailEntry.line.productName}',
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${entry.detailEntry.line.sku} / $quantityLabel',
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 12),
                                        Wrap(
                                          alignment: WrapAlignment.end,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: <Widget>[
                                            OutlinedButton.icon(
                                              onPressed: _isSaving
                                                  ? null
                                                  : () => Navigator.of(context).pop(
                                                      _WorkingStageLineActionRequest(
                                                        entry: entry,
                                                        action:
                                                            _StageRowAction.releaseWarehouseLine(
                                                              entry
                                                                  .warehouseLine
                                                                  .id,
                                                              entry
                                                                  .warehouseLine
                                                                  .name,
                                                            ),
                                                      ),
                                                    ),
                                              icon: const Icon(
                                                Icons.link_off_rounded,
                                              ),
                                              label: const Text('Release line'),
                                            ),
                                            if (_usesPackingWorkingLineMenu())
                                              PopupMenuButton<_StageRowAction>(
                                                enabled: !_isSaving,
                                                onSelected:
                                                    (_StageRowAction action) {
                                                      Navigator.of(context).pop(
                                                        _WorkingStageLineActionRequest(
                                                          entry: entry,
                                                          action: action,
                                                        ),
                                                      );
                                                    },
                                                itemBuilder:
                                                    (BuildContext context) =>
                                                        _packingWorkingLineMenuItems(),
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 16,
                                                        vertical: 10,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: _isSaving
                                                        ? context
                                                              .shellPanelMutedColor
                                                        : context
                                                              .theme
                                                              .colorScheme
                                                              .primary,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          999,
                                                        ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: <Widget>[
                                                      Icon(
                                                        Icons
                                                            .inventory_2_rounded,
                                                        size: 18,
                                                        color: _isSaving
                                                            ? context
                                                                  .shellMutedTextColor
                                                            : context
                                                                  .theme
                                                                  .colorScheme
                                                                  .onPrimary,
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Text(
                                                        'Packed item',
                                                        style: context
                                                            .theme
                                                            .textTheme
                                                            .labelLarge
                                                            ?.copyWith(
                                                              color: _isSaving
                                                                  ? context
                                                                        .shellMutedTextColor
                                                                  : context
                                                                        .theme
                                                                        .colorScheme
                                                                        .onPrimary,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Icon(
                                                        Icons
                                                            .arrow_drop_down_rounded,
                                                        color: _isSaving
                                                            ? context
                                                                  .shellMutedTextColor
                                                            : context
                                                                  .theme
                                                                  .colorScheme
                                                                  .onPrimary,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              )
                                            else
                                              FilledButton(
                                                onPressed: _isSaving
                                                    ? null
                                                    : () => Navigator.of(context).pop(
                                                        _WorkingStageLineActionRequest(
                                                          entry: entry,
                                                          action:
                                                              const _StageRowAction.markDone(),
                                                        ),
                                                      ),
                                                child: const Text('Done'),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    if (!mounted || selected == null) {
      return;
    }

    if (_usesPackingWorkingLineMenu()) {
      await _handleStageRowAction(selected.entry.detailEntry, selected.action);
      return;
    }

    if (selected.action.kind == _StageRowActionKind.releaseWarehouseLine) {
      await _handleStageRowAction(selected.entry.detailEntry, selected.action);
      return;
    }

    if (selected.action.kind == _StageRowActionKind.startCutting) {
      await _openStartCuttingDialog(
        preselectedWarehouseLineId: selected.entry.warehouseLine.id,
      );
      return;
    }

    final bool completeRedo =
        selected.entry.queueItems.isEmpty &&
        selected.entry.redoItems.isNotEmpty;
    await _markLineDone(
      orderId: selected.entry.detailEntry.order.id,
      line: selected.entry.detailEntry.line,
      availableItemsOverride: completeRedo
          ? selected.entry.redoItems
          : selected.entry.queueItems,
      queueTypeOverride: completeRedo ? 'redo' : 'normal',
    );
  }

  String _emptyQueueMessageForTab(_QueueTableTab tab) {
    return switch (tab) {
      _QueueTableTab.queue =>
        'No queued items are active in this stage right now.',
      _QueueTableTab.redo =>
        'No redo items are active in this stage right now.',
      _QueueTableTab.tempBinItems =>
        'No staged temp-bin groups are active in this warehouse right now.',
      _QueueTableTab.cuttingJobs => 'Cutting job history is not available.',
    };
  }

  List<ProductionUnitItem> _stageItemsForLine(String? lineId) {
    if (lineId == null) {
      return const <ProductionUnitItem>[];
    }

    final List<ProductionUnitItem> items =
        _itemsByDetailId[lineId] ?? const <ProductionUnitItem>[];
    return items.where(_itemBelongsToCurrentStage).toList(growable: false);
  }

  List<ProductionUnitItem> _queueItemsFromLoadedItems(
    List<ProductionUnitItem> items,
  ) {
    return items
        .where((ProductionUnitItem item) {
          final String status = item.status.trim().toLowerCase();
          return _itemBelongsToCurrentStage(item) &&
              !_isPackingItemAlreadyStaged(item) &&
              !item.isHold &&
              !item.isStain &&
              !_isRedoItem(item) &&
              status != 'completed' &&
              status != 'rejected';
        })
        .toList(growable: false);
  }

  List<ProductionUnitItem> _redoItemsFromLoadedItems(
    List<ProductionUnitItem> items,
  ) {
    return items
        .where((ProductionUnitItem item) {
          return _itemBelongsToCurrentStage(item) && _isRedoItem(item);
        })
        .toList(growable: false);
  }

  bool _hasGeneratedItemsForLine(String? lineId) {
    if (lineId == null) {
      return false;
    }
    final List<ProductionUnitItem> items =
        _itemsByDetailId[lineId] ?? const <ProductionUnitItem>[];
    return items.isNotEmpty;
  }

  List<ProductionUnitItem> _activeStageQueueItemsForLine(String? lineId) {
    return _stageItemsForLine(lineId)
        .where((ProductionUnitItem item) {
          final String status = item.status.trim().toLowerCase();
          return !_isPackingItemAlreadyStaged(item) &&
              !item.isHold &&
              !item.isStain &&
              status != 'completed' &&
              status != 'rejected';
        })
        .toList(growable: false);
  }

  List<ProductionUnitItem> _queueItemsForLine(String? lineId) {
    return _activeStageQueueItemsForLine(lineId)
        .where((ProductionUnitItem item) => !item.isHold && !_isRedoItem(item))
        .toList(growable: false);
  }

  List<ProductionUnitItem> _redoItemsForLine(String? lineId) {
    return _stageItemsForLine(
      lineId,
    ).where(_isRedoItem).toList(growable: false);
  }

  List<_PriorityLineCandidate> _priorityCandidatesForEntry(
    _StageQueueDetailEntry requesterEntry,
  ) {
    if (_queueTableTab != _QueueTableTab.queue ||
        _detailIsOnWorkingLine(requesterEntry.line)) {
      return const <_PriorityLineCandidate>[];
    }

    final List<_StageQueueDetailEntry> queueEntries = _buildQueueEntries();
    final List<_PriorityLineCandidate> candidates = <_PriorityLineCandidate>[];
    for (final WarehouseLine warehouseLine in _warehouseLines) {
      if (!_isWarehouseLineWorking(warehouseLine.id)) {
        continue;
      }

      for (final _StageQueueDetailEntry workingEntry in queueEntries) {
        if (workingEntry.line.id == requesterEntry.line.id) {
          continue;
        }
        final List<ProductionUnitItem> goodItems =
            _queueItemsForLine(workingEntry.line.id)
                .where((ProductionUnitItem item) {
                  return item.warehouseLineId == warehouseLine.id;
                })
                .toList(growable: false);
        if (goodItems.isEmpty) {
          continue;
        }

        candidates.add(
          _PriorityLineCandidate(
            warehouseLine: warehouseLine,
            workingEntry: workingEntry,
            goodItems: goodItems,
          ),
        );
        break;
      }
    }
    return candidates;
  }

  Future<void> _openPrioritizeLine(_StageQueueDetailEntry waitingEntry) async {
    if (_isSaving) {
      return;
    }

    final List<_PriorityLineCandidate> candidates = _priorityCandidatesForEntry(
      waitingEntry,
    );
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No working line is available to prioritize now.'),
        ),
      );
      _loadStageBoard();
      return;
    }

    final _PriorityLineCandidate? candidate = candidates.length == 1
        ? candidates.first
        : await _showPriorityCandidateSheet(candidates);
    if (!mounted || candidate == null) {
      return;
    }

    final bool shouldContinue = await _showPriorityConfirmationSheet(
      waitingEntry: waitingEntry,
      candidate: candidate,
    );
    if (!mounted || !shouldContinue) {
      return;
    }

    final bool isPackingStage = widget.stageLabel == 'Packing';
    List<String> selectedItemIds = <String>[];
    if (!isPackingStage) {
      final List<String>? result = await _showPriorityGoodItemsSheet(candidate);
      if (!mounted || result == null) {
        return;
      }
      if (result.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Select at least one good item.')),
        );
        return;
      }
      selectedItemIds = result;
    }

    String? nextWarehouseLineId;
    if (!isPackingStage) {
      final ProductionOrderLineDetail workingLine = candidate.workingEntry.line;
      if (workingLine.nextStageAssignedLineId != null &&
          workingLine.nextStageAssignedQuantity > 0) {
        final bool? assignToNextLine = await _showPriorityNextStageSheet(
          workingLine,
        );
        if (!mounted || assignToNextLine == null) {
          return;
        }
        if (assignToNextLine) {
          nextWarehouseLineId = workingLine.nextStageAssignedLineId;
        }
      }
    }

    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null) {
      return;
    }

    context.read<ProductionStageWorkspaceBloc>().add(
      ProductionStageWorkspaceEvent.prioritizeLine(
        warehouseId: warehouseId,
        stage: widget.stageLabel,
        waitingPoNumber: waitingEntry.order.poNumber,
        waitingDetailId: waitingEntry.line.id,
        workingOrderId: candidate.workingEntry.order.id,
        workingDetailId: candidate.workingEntry.line.id,
        releasedWarehouseLineId: candidate.warehouseLine.id,
        releasedWarehouseLineName: candidate.warehouseLine.name,
        stageCode: _stageCodeForLabel(widget.stageLabel),
        stageStatus: _activeStageStatusForStageLabel(widget.stageLabel),
        selectedProductionItemIds: selectedItemIds,
        nextWarehouseLineId: nextWarehouseLineId,
      ),
    );
  }

  Future<_PriorityLineCandidate?> _showPriorityCandidateSheet(
    List<_PriorityLineCandidate> candidates,
  ) {
    return showModalBottomSheet<_PriorityLineCandidate>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.78,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'Choose working line',
                    style: context.theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Choose the line that should finish good items and start the waiting detail.',
                    style: context.theme.textTheme.bodyMedium?.copyWith(
                      color: context.shellMutedTextColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: candidates.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (BuildContext context, int index) {
                        final _PriorityLineCandidate candidate =
                            candidates[index];
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            side: BorderSide(color: context.shellBorderColor),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          title: Text(candidate.warehouseLine.name),
                          subtitle: Text(
                            '${candidate.workingEntry.order.poNumber} / '
                            'Line ${candidate.workingEntry.line.lineNumber} / '
                            '${candidate.workingEntry.line.productName}\n'
                            '${candidate.goodItems.length} unit(s) available',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context).pop(candidate),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<bool> _showPriorityConfirmationSheet({
    required _StageQueueDetailEntry waitingEntry,
    required _PriorityLineCandidate candidate,
  }) async {
    final bool? result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Prioritize this line?',
                  style: context.theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(
                  'Line ${candidate.warehouseLine.name} is currently working '
                  '${candidate.workingEntry.order.poNumber}. To start '
                  '${waitingEntry.order.poNumber} on this line, choose the '
                  'good units to move forward first.',
                ),
                const SizedBox(height: 18),
                _PriorityDetailRow(
                  label: 'Current',
                  value:
                      '${candidate.workingEntry.order.poNumber} / line '
                      '${candidate.workingEntry.line.lineNumber} / '
                      '${candidate.workingEntry.line.productName}',
                ),
                _PriorityDetailRow(
                  label: 'Waiting',
                  value:
                      '${waitingEntry.order.poNumber} / line '
                      '${waitingEntry.line.lineNumber} / '
                      '${waitingEntry.line.productName}',
                ),
                _PriorityDetailRow(label: 'Stage', value: widget.stageLabel),
                _PriorityDetailRow(
                  label: 'Good units',
                  value: '${candidate.goodItems.length} available',
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Continue'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    return result ?? false;
  }

  Future<List<String>?> _showPriorityGoodItemsSheet(
    _PriorityLineCandidate candidate,
  ) {
    final Set<String> selectedItemIds = candidate.goodItems
        .map((ProductionUnitItem item) => item.id)
        .toSet();
    return showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.82,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Choose good items',
                            style: context.theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${candidate.warehouseLine.name} / '
                            '${candidate.workingEntry.order.poNumber} / '
                            '${widget.stageLabel}',
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellMutedTextColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            children: <Widget>[
                              OutlinedButton(
                                onPressed: () => setModalState(() {
                                  selectedItemIds
                                    ..clear()
                                    ..addAll(
                                      candidate.goodItems.map(
                                        (ProductionUnitItem item) => item.id,
                                      ),
                                    );
                                }),
                                child: const Text('Select all'),
                              ),
                              TextButton(
                                onPressed: () =>
                                    setModalState(selectedItemIds.clear),
                                child: const Text('Clear'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: context.shellBorderColor),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: candidate.goodItems.length,
                        itemBuilder: (BuildContext context, int index) {
                          final ProductionUnitItem item =
                              candidate.goodItems[index];
                          return CheckboxListTile(
                            value: selectedItemIds.contains(item.id),
                            title: Text('Unit #${item.unitNumber}'),
                            subtitle: Text(
                              '${_formatStageStatus(item.status)} / '
                              '${candidate.warehouseLine.name} / '
                              '${widget.stageLabel}',
                            ),
                            onChanged: (bool? selected) {
                              setModalState(() {
                                if (selected ?? false) {
                                  selectedItemIds.add(item.id);
                                } else {
                                  selectedItemIds.remove(item.id);
                                }
                              });
                            },
                          );
                        },
                      ),
                    ),
                    Divider(height: 1, color: context.shellBorderColor),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${selectedItemIds.length} of '
                              '${candidate.goodItems.length} selected',
                              style: context.theme.textTheme.bodyMedium,
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: selectedItemIds.isEmpty
                                ? null
                                : () => Navigator.of(context).pop(
                                    selectedItemIds.toList(growable: false),
                                  ),
                            child: const Text('Confirm Done'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<bool?> _showPriorityNextStageSheet(ProductionOrderLineDetail line) {
    final String nextStageName = line.nextStageName?.trim().isNotEmpty ?? false
        ? line.nextStageName!
        : 'the next stage';
    final String nextLineName =
        line.nextStageAssignedLineName?.trim().isNotEmpty ?? false
        ? line.nextStageAssignedLineName!
        : 'its active line';
    return showModalBottomSheet<bool>(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Assign moved items to the next line?',
                  style: context.theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(
                  'This PO detail already has items ahead in $nextStageName '
                  'on $nextLineName. Choose whether the selected items should '
                  'join that line immediately after moving forward.',
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Move only'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Move and assign'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _itemBelongsToCurrentStage(ProductionUnitItem item) {
    final String stageCode = item.currentStageCode?.trim() ?? '';
    if (stageCode.isNotEmpty) {
      return _normalizeStageValue(stageCode) ==
          _normalizeStageValue(widget.stageLabel);
    }

    final String stageName = item.currentStageName?.trim() ?? '';
    return _normalizeStageValue(stageName) ==
        _normalizeStageValue(widget.stageLabel);
  }

  bool _isPackingItemAlreadyStaged(ProductionUnitItem item) {
    return false;
  }

  Future<void> _handleCuttingJobAction(
    ProductionCuttingJob job,
    _CuttingJobAction action,
  ) async {
    if (!job.isActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This cutting job is not active.')),
      );
      return;
    }

    final ProductionOrderService service = getIt<ProductionOrderService>();
    String? message;

    if (action == _CuttingJobAction.closeShort) {
      await _confirmAndCloseCuttingJobShort(job);
      return;
    }

    if (action == _CuttingJobAction.done) {
      final int quantity = job.remainingCount;
      if (quantity <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No remaining quantity to complete.')),
        );
        return;
      }

      final bool confirmed = await _confirmStageAction(
        title: 'Mark cutting job done?',
        message:
            'This will complete the remaining $quantity ${job.unit} for ${job.poNumber} line ${job.lineNumber ?? '-'} using the current fabric roll.',
        confirmLabel: 'Done',
      );
      if (!mounted || !confirmed) {
        return;
      }

      message = await service.completeCuttingItem(
        productionOrderDetailId: job.productionOrderDetailId,
        completedQuantity: quantity,
      );
    } else {
      final _CuttingPartialDialogResult? result =
          await _showCuttingPartialDialog(job);
      if (!mounted || result == null) {
        return;
      }
      final _CuttingPartialRequest request = result.request;

      message = await service.completeCuttingItem(
        productionOrderDetailId: job.productionOrderDetailId,
        completedQuantity: request.completedQuantity,
      );

      if (request.closeShort) {
        final String closeShortMessage = await service.closeCuttingJobShort(
          productionOrderDetailId: job.productionOrderDetailId,
        );
        message = '$message $closeShortMessage';
      }
    }

    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    _loadStageBoard();
  }

  Future<void> _confirmAndCloseCuttingJobShort(ProductionCuttingJob job) async {
    if (!job.canCloseShort) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This cutting job cannot be closed short.'),
        ),
      );
      return;
    }

    final bool confirmed = await _confirmStageAction(
      title: 'Close cutting job short?',
      message:
          'This will close the cutting job at ${job.generatedItemCount} of ${job.requestedQuantity} requested items. Use this only when the fabric is finished and cannot produce more output.',
      confirmLabel: 'Close Short',
    );
    if (!mounted || !confirmed) {
      return;
    }

    _applyStateChange(() {
      _isSaving = true;
    });

    try {
      final String message = await getIt<ProductionOrderService>()
          .closeCuttingJobShort(
            productionOrderDetailId: job.productionOrderDetailId,
          );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      _loadStageBoard();
    } catch (error) {
      if (!mounted) {
        return;
      }
      final String message = error is StateError
          ? error.message
          : 'Unable to close cutting job short.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        _applyStateChange(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _handleMultipleCuttingPartialDone(
    List<ProductionCuttingJob> jobs,
  ) async {
    final List<ProductionCuttingJob> activeJobs = jobs
        .where(
          (ProductionCuttingJob job) => job.isActive && job.remainingCount > 0,
        )
        .toList(growable: false);
    if (activeJobs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select active cutting jobs first.')),
      );
      return;
    }

    final Map<String, int>? quantities =
        await _showMultipleCuttingPartialDialog(activeJobs);
    if (!mounted || quantities == null || quantities.isEmpty) {
      return;
    }

    final ProductionOrderService service = getIt<ProductionOrderService>();
    _applyStateChange(() {
      _isSaving = true;
    });

    try {
      for (final ProductionCuttingJob job in activeJobs) {
        final int quantity = quantities[job.id] ?? 0;
        if (quantity <= 0) {
          continue;
        }
        await service.completeCuttingItem(
          productionOrderDetailId: job.productionOrderDetailId,
          completedQuantity: quantity,
        );
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Updated ${quantities.length} cutting jobs.')),
      );
      _loadStageBoard();
    } catch (error) {
      if (!mounted) {
        return;
      }
      final String message = error is StateError
          ? error.message
          : 'Unable to update selected cutting jobs.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        _applyStateChange(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<Map<String, int>?> _showMultipleCuttingPartialDialog(
    List<ProductionCuttingJob> jobs,
  ) {
    final Map<String, TextEditingController> controllers =
        <String, TextEditingController>{
          for (final ProductionCuttingJob job in jobs)
            job.id: TextEditingController(),
        };
    final Set<String> confirmedOverRequestedJobIds = <String>{};
    String? inlineError;

    return showDialog<Map<String, int>>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            Map<String, int> enteredQuantities() {
              final Map<String, int> values = <String, int>{};
              for (final ProductionCuttingJob job in jobs) {
                final int quantity =
                    int.tryParse(controllers[job.id]?.text.trim() ?? '') ?? 0;
                if (quantity > 0) {
                  values[job.id] = quantity;
                }
              }
              return values;
            }

            final Map<String, int> quantities = enteredQuantities();
            final bool hasInvalidQuantity = jobs.any((
              ProductionCuttingJob job,
            ) {
              final String value = controllers[job.id]?.text.trim() ?? '';
              if (value.isEmpty) {
                return false;
              }
              final int? quantity = int.tryParse(value);
              return quantity == null || quantity <= 0;
            });
            final bool hasUnconfirmedOverRequestedQuantity = jobs.any((
              ProductionCuttingJob job,
            ) {
              final int? quantity = int.tryParse(
                controllers[job.id]?.text.trim() ?? '',
              );
              return quantity != null &&
                  quantity > job.remainingCount &&
                  !confirmedOverRequestedJobIds.contains(job.id);
            });
            final bool canSubmit =
                quantities.isNotEmpty &&
                !hasInvalidQuantity &&
                !hasUnconfirmedOverRequestedQuantity;
            final double screenHeight = MediaQuery.sizeOf(context).height;
            final double listHeight = screenHeight < 760 ? 250 : 360;

            return AlertDialog(
              scrollable: true,
              title: const Text('Partial done for selected jobs'),
              content: SizedBox(
                width: 620,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Enter a completed quantity for each cutting job you want to update.',
                      style: context.theme.textTheme.bodyMedium?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: listHeight,
                      child: ListView.separated(
                        itemCount: jobs.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 18,
                          color: context.shellBorderColor,
                        ),
                        itemBuilder: (BuildContext context, int index) {
                          final ProductionCuttingJob job = jobs[index];
                          final int? quantity = int.tryParse(
                            controllers[job.id]?.text.trim() ?? '',
                          );
                          final bool exceedsRemaining =
                              quantity != null && quantity > job.remainingCount;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          '${job.poNumber} / ${job.productName}',
                                          style: context
                                              .theme
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                color: context
                                                    .shellPrimaryTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          job.variantLabel.trim().isEmpty
                                              ? '- / -'
                                              : job.variantLabel,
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
                                  const SizedBox(width: 14),
                                  SizedBox(
                                    width: 150,
                                    child: TextField(
                                      controller: controllers[job.id],
                                      keyboardType: TextInputType.number,
                                      decoration: InputDecoration(
                                        labelText: 'Done qty',
                                        suffixIcon: IconButton(
                                          onPressed: () {
                                            setModalState(() {
                                              controllers[job.id]?.text = job
                                                  .remainingCount
                                                  .toString();
                                              confirmedOverRequestedJobIds
                                                  .remove(job.id);
                                              inlineError = null;
                                            });
                                          },
                                          icon: const Icon(
                                            Icons.format_color_fill_rounded,
                                          ),
                                          tooltip: 'Fill remaining',
                                        ),
                                      ),
                                      onChanged: (String value) =>
                                          setModalState(() {
                                            final int? updatedQuantity =
                                                int.tryParse(value.trim());
                                            if (updatedQuantity == null ||
                                                updatedQuantity <=
                                                    job.remainingCount) {
                                              confirmedOverRequestedJobIds
                                                  .remove(job.id);
                                            }
                                            inlineError = null;
                                          }),
                                    ),
                                  ),
                                ],
                              ),
                              if (exceedsRemaining) ...<Widget>[
                                const SizedBox(height: 10),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: context
                                        .theme
                                        .colorScheme
                                        .errorContainer,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: context.theme.colorScheme.error
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: CheckboxListTile(
                                    value: confirmedOverRequestedJobIds
                                        .contains(job.id),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    checkboxShape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    side: BorderSide(
                                      color: context
                                          .theme
                                          .colorScheme
                                          .onErrorContainer
                                          .withValues(alpha: 0.72),
                                    ),
                                    fillColor: WidgetStateProperty.resolveWith((
                                      Set<WidgetState> states,
                                    ) {
                                      if (states.contains(
                                        WidgetState.selected,
                                      )) {
                                        return context
                                            .theme
                                            .colorScheme
                                            .onErrorContainer;
                                      }
                                      return Colors.transparent;
                                    }),
                                    checkColor: context
                                        .theme
                                        .colorScheme
                                        .errorContainer,
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    title: Text(
                                      'Confirm above-requested output for this detail',
                                      style: context.theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: context
                                                .theme
                                                .colorScheme
                                                .onErrorContainer,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    subtitle: Text(
                                      '$quantity is greater than ${job.remainingCount} remaining.',
                                      style: context.theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: context
                                                .theme
                                                .colorScheme
                                                .onErrorContainer,
                                          ),
                                    ),
                                    onChanged: (bool? value) {
                                      setModalState(() {
                                        if (value ?? false) {
                                          confirmedOverRequestedJobIds.add(
                                            job.id,
                                          );
                                        } else {
                                          confirmedOverRequestedJobIds.remove(
                                            job.id,
                                          );
                                        }
                                        inlineError = null;
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                    if (inlineError != null) ...<Widget>[
                      const SizedBox(height: 12),
                      Text(
                        inlineError!,
                        style: context.theme.textTheme.bodyMedium?.copyWith(
                          color: context.theme.colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: canSubmit
                      ? () => Navigator.of(context).pop(quantities)
                      : () {
                          setModalState(() {
                            inlineError = hasInvalidQuantity
                                ? 'Each entered quantity must be greater than zero.'
                                : hasUnconfirmedOverRequestedQuantity
                                ? 'Confirm each above-requested quantity before applying.'
                                : 'Enter at least one completed quantity.';
                          });
                        },
                  child: const Text('Apply partials'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      // for (final TextEditingController controller in controllers.values) {
      //   controller.dispose();
      // }
    });
  }

  Future<_CuttingPartialDialogResult?> _showCuttingPartialDialog(
    ProductionCuttingJob job, {
    bool forceCloseShortAfterSubmit = false,
    String title = 'Partial cutting done',
    String submitLabel = 'Partial Done',
  }) {
    final TextEditingController quantityController = TextEditingController();
    bool confirmedOverRequested = false;
    bool closeShort = false;
    String? inlineError;

    return showDialog<_CuttingPartialDialogResult>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            final int? quantity = int.tryParse(quantityController.text.trim());
            final bool exceedsRemaining =
                quantity != null && quantity > job.remainingCount;
            final bool isPartialRemaining =
                quantity != null &&
                quantity > 0 &&
                quantity < job.remainingCount;
            final bool canSubmit =
                quantity != null &&
                quantity > 0 &&
                (!exceedsRemaining || confirmedOverRequested);
            final bool canShowCloseShort =
                !forceCloseShortAfterSubmit &&
                job.canCloseShort &&
                isPartialRemaining;

            return AlertDialog(
              scrollable: true,
              title: Text(title),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        '${job.poNumber} line ${job.lineNumber ?? '-'} has ${job.remainingCount} ${job.unit} remaining.',
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: quantityController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Completed quantity',
                          suffixIcon: IconButton(
                            onPressed: () {
                              setModalState(() {
                                quantityController.text = job.remainingCount
                                    .toString();
                                confirmedOverRequested = false;
                                closeShort = false;
                                inlineError = null;
                              });
                            },
                            icon: const Icon(Icons.format_color_fill_rounded),
                            tooltip: 'Fill remaining',
                          ),
                        ),
                        onChanged: (_) => setModalState(() {
                          final int? updatedQuantity = int.tryParse(
                            quantityController.text.trim(),
                          );
                          if (updatedQuantity == null ||
                              updatedQuantity <= job.remainingCount) {
                            confirmedOverRequested = false;
                          }
                          if (updatedQuantity == null ||
                              updatedQuantity <= 0 ||
                              updatedQuantity >= job.remainingCount) {
                            closeShort = false;
                          }
                          inlineError = null;
                        }),
                      ),
                      if (exceedsRemaining) ...<Widget>[
                        const SizedBox(height: 12),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: context.theme.colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: context.theme.colorScheme.error.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Text(
                                  'This extra output will be above requested quantity and should only be used when finishing remaining fabric.',
                                  style: context.theme.textTheme.bodyMedium
                                      ?.copyWith(
                                        color: context
                                            .theme
                                            .colorScheme
                                            .onErrorContainer,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                CheckboxListTile(
                                  value: confirmedOverRequested,
                                  contentPadding: EdgeInsets.zero,
                                  checkboxShape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  side: BorderSide(
                                    color: context
                                        .theme
                                        .colorScheme
                                        .onErrorContainer
                                        .withValues(alpha: 0.72),
                                  ),
                                  fillColor: WidgetStateProperty.resolveWith((
                                    Set<WidgetState> states,
                                  ) {
                                    if (states.contains(WidgetState.selected)) {
                                      return context
                                          .theme
                                          .colorScheme
                                          .onErrorContainer;
                                    }
                                    return Colors.transparent;
                                  }),
                                  checkColor:
                                      context.theme.colorScheme.errorContainer,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  title: Text(
                                    'Confirm above-requested output',
                                    style: context.theme.textTheme.bodyMedium
                                        ?.copyWith(
                                          color: context
                                              .theme
                                              .colorScheme
                                              .onErrorContainer,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                  onChanged: (bool? value) {
                                    setModalState(() {
                                      confirmedOverRequested = value ?? false;
                                      inlineError = null;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (canShowCloseShort) ...<Widget>[
                        const SizedBox(height: 14),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: context.shellPanelMutedColor,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: context.shellBorderColor),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Text(
                                  'If the fabric is fully consumed and cannot produce the remaining requested quantity, close this cutting job short.',
                                  style: context.theme.textTheme.bodyMedium
                                      ?.copyWith(
                                        color: context.shellPrimaryTextColor,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                CheckboxListTile(
                                  value: closeShort,
                                  contentPadding: EdgeInsets.zero,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  title: Text('Close this detail short'),
                                  onChanged: (bool? value) {
                                    setModalState(() {
                                      closeShort = value ?? false;
                                      inlineError = null;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (inlineError != null) ...<Widget>[
                        const SizedBox(height: 12),
                        Text(
                          inlineError!,
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            color: context.theme.colorScheme.error,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: canSubmit
                      ? () {
                          Navigator.of(context).pop(
                            _CuttingPartialDialogResult(
                              _CuttingPartialRequest(
                                completedQuantity: quantity,
                                closeShort: forceCloseShortAfterSubmit
                                    ? true
                                    : closeShort,
                              ),
                            ),
                          );
                        }
                      : () {
                          setModalState(() {
                            if (quantity == null || quantity <= 0) {
                              inlineError =
                                  'Enter a positive completed quantity.';
                            } else {
                              inlineError =
                                  'Confirm the above-requested output before submitting.';
                            }
                          });
                        },
                  child: Text(submitLabel),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
