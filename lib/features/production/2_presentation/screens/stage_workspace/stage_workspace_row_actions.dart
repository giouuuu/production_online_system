part of 'package:production_inventory_system/features/production/2_presentation/screens/production_stage_workspace_screen.dart';

extension _StageWorkspaceRowActions on _ProductionStageWorkspaceScreenState {
  Future<void> _handleStageRowAction(
    _StageQueueDetailEntry entry,
    _StageRowAction action,
  ) async {
    if (action.kind == _StageRowActionKind.assignWarehouseLine) {
      if (!_canUpdateProductionOrders) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'You do not have permission to assign warehouse lines.',
            ),
          ),
        );
        return;
      }

      if (_detailIsOnWorkingLine(entry.line)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'This section is already working. Reassignment is disabled.',
            ),
          ),
        );
        return;
      }

      final String? warehouseLineId = action.warehouseLineId;
      if (warehouseLineId == null) {
        return;
      }
      final String? warehouseId = AppSessionScope.of(
        context,
      ).selectedWarehouse?.id;
      if (warehouseId == null) {
        return;
      }

      final bool confirmed = await _confirmStageAction(
        title: 'Assign warehouse line?',
        message:
            'Assign line ${entry.line.lineNumber} from ${entry.order.poNumber} to ${action.label}?',
        confirmLabel: 'Assign',
      );
      if (!mounted || !confirmed) {
        return;
      }

      context.read<ProductionStageWorkspaceBloc>().add(
        ProductionStageWorkspaceEvent.assignWarehouseLine(
          warehouseId: warehouseId,
          stage: widget.stageLabel,
          detailId: entry.line.id,
          warehouseLineId: warehouseLineId,
          stageCode: resolveStageCodeFromRoute(
            _routeLocationForStageLabel(widget.stageLabel),
          ),
          queueType: sanitizeQueueType(
            _stageQueueItemByDetailId[entry.line.id]?.queueType ??
                _queueTypeForTab(_queueTableTab),
          ),
          stageStatus: resolveStageStatus(
            resolveStageCodeFromRoute(
              _routeLocationForStageLabel(widget.stageLabel),
            ),
          ),
          successMessage: 'Assigned to ${action.label}.',
        ),
      );

      return;
    }

    if (action.kind == _StageRowActionKind.releaseWarehouseLine) {
      if (!_canUpdateProductionOrders) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'You do not have permission to release warehouse lines.',
            ),
          ),
        );
        return;
      }

      final String? warehouseLineId = action.warehouseLineId;
      if (warehouseLineId == null || warehouseLineId.trim().isEmpty) {
        return;
      }
      final String? warehouseId = AppSessionScope.of(
        context,
      ).selectedWarehouse?.id;
      if (warehouseId == null) {
        return;
      }

      final bool confirmed = await _confirmStageAction(
        title: 'Release working line?',
        message:
            'Release ${action.label} from line ${entry.line.lineNumber} in '
            '${entry.order.poNumber}? This clears the detail assignment now.',
        confirmLabel: 'Release',
      );
      if (!mounted || !confirmed) {
        return;
      }

      context.read<ProductionStageWorkspaceBloc>().add(
        ProductionStageWorkspaceEvent.releaseWarehouseLine(
          warehouseId: warehouseId,
          stage: widget.stageLabel,
          detailId: entry.line.id,
          warehouseLineId: warehouseLineId,
          successMessage: '${action.label} released.',
        ),
      );
      return;
    }

    if (action.kind == _StageRowActionKind.prioritizeLine) {
      await _openPrioritizeLine(entry);
      return;
    }

    if (action.kind == _StageRowActionKind.startCutting) {
      await _openStartCuttingDialog(
        preselectedWarehouseLineId: entry.line.warehouseLineId,
      );
      return;
    }

    if (action.kind == _StageRowActionKind.markDone) {
      await _markLineDone(orderId: entry.order.id, line: entry.line);
      return;
    }

    if (action.kind == _StageRowActionKind.inspect) {
      await _inspectQcItem(entry);
      return;
    }

    if (action.kind == _StageRowActionKind.passRemaining) {
      await _passRemainingQcItems(entry);
      return;
    }

    if (action.kind == _StageRowActionKind.packItem) {
      await _packLineItem(entry);
      return;
    }

    if (action.kind == _StageRowActionKind.holdItem) {
      await _holdLineItem(entry);
      return;
    }

    if (action.kind == _StageRowActionKind.sendToStain) {
      await _sendLineItemToStain(entry);
      return;
    }

    if (action.kind == _StageRowActionKind.rejectItem) {
      await _rejectLineItem(entry);
      return;
    }

    final String message = switch (action.kind) {
      _StageRowActionKind.assignWarehouseLine =>
        'Assign warehouse line: ${action.label}',
      _StageRowActionKind.releaseWarehouseLine => '',
      _StageRowActionKind.startCutting => '',
      _StageRowActionKind.prioritizeLine => '',
      _StageRowActionKind.markDone =>
        'Line ${entry.line.lineNumber} marked ${_formatStageStatus(_completedStageStatus())}.',
      _StageRowActionKind.inspect =>
        'Inspect item for line ${entry.line.lineNumber}.',
      _StageRowActionKind.passRemaining =>
        'Pass remaining flow for line ${entry.line.lineNumber} is not wired yet.',
      _StageRowActionKind.packItem => '',
      _StageRowActionKind.holdItem => '',
      _StageRowActionKind.sendToStain => '',
      _StageRowActionKind.rejectItem => '',
    };
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _packLineItem(
    _StageQueueDetailEntry entry, {
    ProductionUnitItem? preselectedItem,
  }) async {
    final List<ProductionUnitItem> items = _queueItemsForLine(entry.line.id);
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No packing items are available for this PO detail.'),
        ),
      );
      return;
    }

    final bool? staged = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.shellPanelColor,
      builder: (BuildContext context) {
        return _PackedItemSheet(
          poNumber: entry.order.poNumber,
          line: entry.line,
          initialItemIdentifier: preselectedItem == null
              ? null
              : preselectedItem.unitNumber.toString(),
          onLoadActiveTempBin: () {
            return getIt<ProductionOrderService>().getActivePackingTempBin(
              productionOrderDetailId: entry.line.id,
            );
          },
          onScanItem: (String itemIdentifier) {
            return getIt<ProductionOrderService>().stagePackingItemInTempBin(
              productionOrderDetailId: entry.line.id,
              itemIdentifier: itemIdentifier,
            );
          },
        );
      },
    );
    if (!mounted || staged != true) {
      return;
    }

    _applyStateChange(() {
      _selectedDetailLineId = entry.line.id;
      _selectedIssueItemId = null;
    });
    await _refreshPackingTempBinWorkflow();
  }

  Future<void> _refreshPackingTempBinWorkflow() async {
    _loadStageBoard();
    final AppSessionController session = AppSessionScope.of(context);
    session.notifyProductionDataChanged();
    session.notifyInventoryDataChanged();
  }

  Future<void> _moveTempBinToOpenBin(_PackingTempBinGroup group) async {
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null) {
      return;
    }

    final List<WarehouseStorageZoneGroupRecord> openBinGroups =
        await getIt<WarehouseStorageService>().fetchStorageZoneGroups(
          warehouseId: warehouseId,
          zoneTypes: const <WarehouseZoneType>[WarehouseZoneType.openBin],
        );
    if (!mounted) {
      return;
    }

    final String? openBinId = await _showMoveTempBinToOpenBinDialog(
      group: group,
      openBinGroups: openBinGroups,
    );
    if (!mounted || openBinId == null) {
      return;
    }

    try {
      final String message = await getIt<ProductionOrderService>()
          .transferPackingTempBinToOpenBin(
            tempBinId: group.tempBinId,
            openBinId: openBinId,
          );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      await _refreshPackingTempBinWorkflow();
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error'.replaceFirst('Bad state: ', ''))),
      );
    }
  }

  Future<void> _holdLineItem(_StageQueueDetailEntry entry) async {
    final _ItemActionRequest? request = await _showItemActionDialog(
      title: 'Hold Item',
      actionLabel: 'Hold item',
      reasonLabel: 'Hold reason',
      reasonHint: 'Add the reason this unit should be placed on hold.',
      items: _queueItemsForLine(entry.line.id),
    );
    if (!mounted) {
      return;
    }
    if (request == null) {
      return;
    }

    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null) {
      return;
    }

    _applyStateChange(() {
      _selectedDetailLineId = entry.line.id;
    });

    context.read<ProductionStageWorkspaceBloc>().add(
      ProductionStageWorkspaceEvent.holdItem(
        warehouseId: warehouseId,
        stage: widget.stageLabel,
        items: request.items,
        reason: request.reason,
        successMessage: request.items.length == 1
            ? 'Unit ${request.items.first.unitNumber} is now on hold for line ${entry.line.lineNumber}.'
            : '${request.items.length} units are now on hold for line ${entry.line.lineNumber}.',
      ),
    );
  }

  Future<void> _inspectQcItem(_StageQueueDetailEntry entry) async {
    final List<ProductionUnitItem> items = _stageItemsForLine(
      entry.line.id,
    ).where((ProductionUnitItem item) => !item.isHold).toList(growable: false);
    if (items.isEmpty) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No QC items are available to inspect.')),
      );
      return;
    }

    final List<WarehouseProductionStageOption> returnStages =
        await _loadQcReturnStages();
    if (!mounted) {
      return;
    }

    final _QcInspectRequest? request = await _showQcInspectDialog(
      lineNumber: entry.line.lineNumber,
      items: items,
      returnStages: returnStages,
    );
    if (!mounted || request == null) {
      return;
    }

    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null) {
      return;
    }

    context.read<ProductionStageWorkspaceBloc>().add(
      ProductionStageWorkspaceEvent.inspectQcItem(
        warehouseId: warehouseId,
        stage: widget.stageLabel,
        item: request.item,
        resolution: request.resolution,
        returnStageId: request.returnStageId,
        successMessage: request.resolution == 'pass'
            ? 'Unit ${request.item.unitNumber} passed QC.'
            : 'Unit ${request.item.unitNumber} sent back for redo.',
      ),
    );
  }

  Future<void> _passRemainingQcItems(_StageQueueDetailEntry entry) async {
    final List<ProductionUnitItem> items = _queueItemsForLine(entry.line.id);
    if (items.isEmpty) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No QC queue items are available to pass.'),
        ),
      );
      return;
    }

    final bool confirmed = await _confirmStageAction(
      title: 'Pass remaining QC items?',
      message:
          'This will mark the remaining QC items for line ${entry.line.lineNumber} as passed and move them to the next stage.',
      confirmLabel: 'Pass remaining',
    );
    if (!mounted || !confirmed) {
      return;
    }

    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null) {
      return;
    }

    context.read<ProductionStageWorkspaceBloc>().add(
      ProductionStageWorkspaceEvent.passRemainingQcItems(
        warehouseId: warehouseId,
        stage: widget.stageLabel,
        productionOrderDetailId: entry.line.id,
        itemCount: items.length,
        successMessage: items.length == 1
            ? '1 QC item passed to the next stage.'
            : '${items.length} QC items passed to the next stage.',
      ),
    );
  }

  Future<List<WarehouseProductionStageOption>> _loadQcReturnStages() async {
    final List<WarehouseProductionStageOption> stages =
        await getIt<WarehouseDashboardService>().fetchActiveProductionStages();
    return stages
        .where((WarehouseProductionStageOption stage) {
          return <String>{
            'cutting',
            'embroidery',
            'sewing',
            'printing',
          }.contains(_normalizeStageValue(stage.code));
        })
        .toList(growable: false);
  }

  Future<String?> _showMoveTempBinToOpenBinDialog({
    required _PackingTempBinGroup group,
    required List<WarehouseStorageZoneGroupRecord> openBinGroups,
  }) async {
    String? selectedGroupId;
    String? selectedOpenBinId;
    String? dialogError;

    final List<WarehouseStorageBinRecord> preferredExistingBins =
        openBinGroups
            .expand(
              (WarehouseStorageZoneGroupRecord candidate) => candidate.bins,
            )
            .where((WarehouseStorageBinRecord bin) {
              return bin.isActive &&
                  bin.currentProductVariantId == group.productVariantId &&
                  bin.currentProductionOrderDetailId ==
                      group.productionOrderDetailId &&
                  bin.remainingCapacity >= group.stagedCount;
            })
            .toList(growable: false)
          ..sort((
            WarehouseStorageBinRecord left,
            WarehouseStorageBinRecord right,
          ) {
            final String leftLabel = left.binCode.isNotEmpty
                ? left.binCode
                : left.cellLabel;
            final String rightLabel = right.binCode.isNotEmpty
                ? right.binCode
                : right.cellLabel;
            return leftLabel.compareTo(rightLabel);
          });

    final bool restrictToPreferredExistingBin =
        preferredExistingBins.isNotEmpty;
    final WarehouseStorageBinRecord? preferredBin =
        restrictToPreferredExistingBin ? preferredExistingBins.first : null;

    WarehouseStorageZoneGroupRecord? findGroup(String? groupId) {
      if (groupId == null) {
        return null;
      }
      for (final WarehouseStorageZoneGroupRecord candidate in openBinGroups) {
        if (candidate.id == groupId) {
          return candidate;
        }
      }
      return null;
    }

    bool isCompatibleBin(WarehouseStorageBinRecord bin) {
      if (restrictToPreferredExistingBin) {
        return preferredExistingBins.any(
          (WarehouseStorageBinRecord candidate) => candidate.id == bin.id,
        );
      }
      final bool sameVariant =
          bin.currentProductVariantId == null ||
          bin.currentProductVariantId == group.productVariantId;
      return bin.isActive &&
          sameVariant &&
          bin.remainingCapacity >= group.stagedCount;
    }

    final List<WarehouseStorageZoneGroupRecord> selectableGroups = openBinGroups
        .where((WarehouseStorageZoneGroupRecord candidate) {
          return candidate.bins.any(isCompatibleBin);
        })
        .toList(growable: false);

    List<WarehouseStorageBinRecord> compatibleBinsForGroup(String? groupId) {
      final WarehouseStorageZoneGroupRecord? activeGroup = findGroup(groupId);
      if (activeGroup == null) {
        return const <WarehouseStorageBinRecord>[];
      }
      return activeGroup.bins.where(isCompatibleBin).toList(growable: false);
    }

    if (selectableGroups.isNotEmpty) {
      selectedGroupId = preferredBin?.groupId ?? selectableGroups.first.id;
      final List<WarehouseStorageBinRecord> initialBins =
          compatibleBinsForGroup(selectedGroupId);
      if (initialBins.isNotEmpty) {
        selectedOpenBinId = preferredBin?.id ?? initialBins.first.id;
      }
    }

    return showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            final WarehouseStorageZoneGroupRecord? activeGroup = findGroup(
              selectedGroupId,
            );
            final List<WarehouseStorageBinRecord> availableBins =
                compatibleBinsForGroup(selectedGroupId);

            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 24,
              ),
              child: Container(
                constraints: const BoxConstraints(
                  maxWidth: 1180,
                  maxHeight: 900,
                ),
                decoration: BoxDecoration(
                  color: context.shellPanelColor,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: context.shellBorderColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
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
                                  'Move temp bin to open bin',
                                  style: context.theme.textTheme.headlineSmall
                                      ?.copyWith(
                                        color: context.shellPrimaryTextColor,
                                      ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: <Widget>[
                                    _PackModalBadge(label: group.tempBinCode),
                                    _PackModalBadge(
                                      label: '${group.stagedCount} staged',
                                    ),
                                    _PackModalBadge(
                                      label:
                                          '${group.poNumber} • Line ${group.lineNumber}',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  '${group.productName} • ${group.sku}',
                                  style: context.theme.textTheme.bodyLarge
                                      ?.copyWith(
                                        color: context.shellPrimaryTextColor,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  group.variantLabel,
                                  style: context.theme.textTheme.bodySmall
                                      ?.copyWith(
                                        color: context.shellMutedTextColor,
                                      ),
                                ),
                                if (preferredBin != null) ...<Widget>[
                                  const SizedBox(height: 12),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: context.shellCanvasColor,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: context.shellAccentColor,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          'Recommended existing bin',
                                          style: context
                                              .theme
                                              .textTheme
                                              .labelLarge
                                              ?.copyWith(
                                                color: context
                                                    .shellPrimaryTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          '${preferredBin.binCode.isNotEmpty ? preferredBin.binCode : preferredBin.cellLabel} already stores this variant and can fit all ${group.stagedCount} item(s).',
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Current ${preferredBin.packedItemCount} / ${preferredBin.maxItemCount} • Remaining ${preferredBin.remainingCapacity}',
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
                                ],
                                if (selectableGroups.length > 1) ...<Widget>[
                                  const SizedBox(height: 14),
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: selectableGroups
                                          .map((
                                            WarehouseStorageZoneGroupRecord
                                            candidate,
                                          ) {
                                            final bool isSelected =
                                                selectedGroupId == candidate.id;
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                right: 8,
                                              ),
                                              child: ChoiceChip(
                                                label: Text(candidate.name),
                                                selected: isSelected,
                                                onSelected: (_) {
                                                  setModalState(() {
                                                    selectedGroupId =
                                                        candidate.id;
                                                    final List<
                                                      WarehouseStorageBinRecord
                                                    >
                                                    bins =
                                                        compatibleBinsForGroup(
                                                          candidate.id,
                                                        );
                                                    selectedOpenBinId =
                                                        bins.isNotEmpty
                                                        ? bins.first.id
                                                        : null;
                                                    dialogError = null;
                                                  });
                                                },
                                              ),
                                            );
                                          })
                                          .toList(growable: false),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            tooltip: 'Close',
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: _PackOpenBinGridPanel(
                          group: activeGroup,
                          selectedBinId: selectedOpenBinId,
                          isSelectable: isCompatibleBin,
                          restrictToExistingVariantBin:
                              restrictToPreferredExistingBin,
                          onSelectBin: (WarehouseStorageBinRecord bin) {
                            setModalState(() {
                              selectedOpenBinId = bin.id;
                              dialogError = null;
                            });
                          },
                        ),
                      ),
                      if (selectableGroups.isEmpty) ...<Widget>[
                        const SizedBox(height: 12),
                        Text(
                          'No compatible open-bin slots are available right now.',
                          style: context.theme.textTheme.bodySmall?.copyWith(
                            color: context.theme.colorScheme.error,
                          ),
                        ),
                      ],
                      if (dialogError != null) ...<Widget>[
                        const SizedBox(height: 12),
                        Text(
                          dialogError!,
                          style: context.theme.textTheme.bodySmall?.copyWith(
                            color: context.theme.colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                if (selectedGroupId == null) {
                                  setModalState(() {
                                    dialogError = 'Select an open-bin group.';
                                  });
                                  return;
                                }
                                if (selectedOpenBinId == null) {
                                  setModalState(() {
                                    dialogError = 'Select an open-bin slot.';
                                  });
                                  return;
                                }
                                if (!availableBins.any((
                                  WarehouseStorageBinRecord bin,
                                ) {
                                  return bin.id == selectedOpenBinId;
                                })) {
                                  setModalState(() {
                                    dialogError =
                                        'Selected slot is no longer valid.';
                                  });
                                  return;
                                }
                                Navigator.of(context).pop(selectedOpenBinId);
                              },
                              child: Text('Move ${group.stagedCount} items'),
                            ),
                          ),
                        ],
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
  }

  Future<_PackOpenBinRequest?> _showPackItemDialog({
    required ProductionOrderLineDetail line,
    required List<ProductionUnitItem> items,
    required List<WarehouseStorageZoneGroupRecord> openBinGroups,
    ProductionUnitItem? preselectedItem,
  }) async {
    final TextEditingController itemIdentifierController =
        TextEditingController();
    final TextEditingController scanController = TextEditingController();
    final FocusNode scanFocusNode = FocusNode();
    String? selectedGroupId;
    String? selectedOpenBinId;
    String? dialogError;
    ProductionUnitItem? selectedItem = preselectedItem;

    if (preselectedItem != null) {
      itemIdentifierController.text = preselectedItem.id;
    }

    final List<WarehouseStorageBinRecord> existingVariantBins = openBinGroups
        .expand((WarehouseStorageZoneGroupRecord group) => group.bins)
        .where((WarehouseStorageBinRecord bin) {
          return bin.isActive &&
              bin.currentProductVariantId == line.productVariantId;
        })
        .toList(growable: false);

    final bool restrictToExistingVariantBin = existingVariantBins.isNotEmpty;

    bool isCompatibleBin(WarehouseStorageBinRecord bin) {
      if (!bin.isActive) {
        return false;
      }
      if (restrictToExistingVariantBin) {
        return existingVariantBins.any(
          (WarehouseStorageBinRecord existingBin) => existingBin.id == bin.id,
        );
      }
      if (bin.isFull) {
        return false;
      }
      final String? variantId = bin.currentProductVariantId;
      return variantId == null || variantId == line.productVariantId;
    }

    WarehouseStorageZoneGroupRecord? findGroup(String? groupId) {
      return openBinGroups
          .where((WarehouseStorageZoneGroupRecord group) => group.id == groupId)
          .cast<WarehouseStorageZoneGroupRecord?>()
          .firstWhere(
            (WarehouseStorageZoneGroupRecord? group) => group != null,
            orElse: () => null,
          );
    }

    List<WarehouseStorageBinRecord> compatibleBinsForGroup(String? groupId) {
      final WarehouseStorageZoneGroupRecord? selectedGroup = findGroup(groupId);
      if (selectedGroup == null) {
        return const <WarehouseStorageBinRecord>[];
      }

      return selectedGroup.bins.where(isCompatibleBin).toList(growable: false)
        ..sort((
          WarehouseStorageBinRecord left,
          WarehouseStorageBinRecord right,
        ) {
          final String leftLabel = left.binCode.isNotEmpty
              ? left.binCode
              : left.cellLabel;
          final String rightLabel = right.binCode.isNotEmpty
              ? right.binCode
              : right.cellLabel;
          return leftLabel.compareTo(rightLabel);
        });
    }

    final List<WarehouseStorageZoneGroupRecord> selectableGroups = openBinGroups
        .where((WarehouseStorageZoneGroupRecord group) {
          return compatibleBinsForGroup(group.id).isNotEmpty;
        })
        .toList(growable: false);

    if (selectableGroups.isNotEmpty) {
      selectedGroupId = selectableGroups.first.id;
      final List<WarehouseStorageBinRecord> initialBins =
          compatibleBinsForGroup(selectedGroupId);
      if (initialBins.isNotEmpty) {
        selectedOpenBinId = initialBins.first.id;
      }
    }

    final _PackOpenBinRequest? result = await showDialog<_PackOpenBinRequest>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            final WarehouseStorageZoneGroupRecord? activeGroup = findGroup(
              selectedGroupId,
            );
            final List<WarehouseStorageBinRecord> availableBins =
                compatibleBinsForGroup(selectedGroupId);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (scanFocusNode.canRequestFocus &&
                  !scanFocusNode.hasPrimaryFocus) {
                scanFocusNode.requestFocus();
              }
            });

            void refocusScanner() {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (scanFocusNode.canRequestFocus) {
                  scanFocusNode.requestFocus();
                }
              });
            }

            void selectPackingItem(ProductionUnitItem item) {
              setModalState(() {
                selectedItem = item;
                itemIdentifierController.text = item.id;
                scanController.clear();
                dialogError = null;
              });
            }

            void applyScannedItem(String rawValue) {
              final String value = rawValue.trim();
              if (value.isEmpty) {
                refocusScanner();
                return;
              }

              final ProductionUnitItem? matchedItem =
                  _findScannedProductionItem(items, value);
              if (matchedItem == null) {
                setModalState(() {
                  scanController.clear();
                  dialogError =
                      'No packing unit matched QR production item ID "$value".';
                });
                refocusScanner();
                return;
              }

              selectPackingItem(matchedItem);
              refocusScanner();
            }

            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 24,
              ),
              child: Container(
                constraints: const BoxConstraints(
                  maxWidth: 1180,
                  maxHeight: 900,
                ),
                decoration: BoxDecoration(
                  color: context.shellPanelColor,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: context.shellBorderColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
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
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: <Widget>[
                                    Text(
                                      activeGroup?.name ?? 'Packing',
                                      style: context
                                          .theme
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            color:
                                                context.shellPrimaryTextColor,
                                          ),
                                    ),
                                    _PackModalBadge(
                                      label: WarehouseZoneType.openBin.label,
                                    ),
                                    if (activeGroup != null) ...<Widget>[
                                      _PackModalBadge(
                                        label: activeGroup.labelPrefix,
                                      ),
                                      _PackModalBadge(
                                        label:
                                            '${activeGroup.rowsCount} x ${activeGroup.columnsCount}',
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Full layout view for this open-bin section. Select one compatible slot to pack a single item.',
                                  style: context.theme.textTheme.bodyMedium
                                      ?.copyWith(
                                        color: context.shellMutedTextColor,
                                      ),
                                ),
                                if (selectableGroups.length > 1) ...<Widget>[
                                  const SizedBox(height: 14),
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: selectableGroups
                                          .map((
                                            WarehouseStorageZoneGroupRecord
                                            group,
                                          ) {
                                            final bool isSelected =
                                                selectedGroupId == group.id;
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                right: 8,
                                              ),
                                              child: ChoiceChip(
                                                label: Text(group.name),
                                                selected: isSelected,
                                                onSelected: (_) {
                                                  setModalState(() {
                                                    selectedGroupId = group.id;
                                                    final List<
                                                      WarehouseStorageBinRecord
                                                    >
                                                    bins =
                                                        compatibleBinsForGroup(
                                                          group.id,
                                                        );
                                                    selectedOpenBinId =
                                                        bins.isNotEmpty
                                                        ? bins.first.id
                                                        : null;
                                                    dialogError = null;
                                                  });
                                                },
                                              ),
                                            );
                                          })
                                          .toList(growable: false),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            tooltip: 'Close',
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: scanController,
                              focusNode: scanFocusNode,
                              autofocus: true,
                              textInputAction: TextInputAction.done,
                              decoration: const InputDecoration(
                                labelText: 'Scan production item QR',
                                hintText: 'Search or scan queued packing item',
                                prefixIcon: Icon(Icons.qr_code_scanner_rounded),
                              ),
                              onSubmitted: applyScannedItem,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 3,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: items
                                    .map((ProductionUnitItem item) {
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: ActionChip(
                                          label: Text(
                                            'Unit ${item.unitNumber}',
                                          ),
                                          onPressed: () {
                                            selectPackingItem(item);
                                          },
                                        ),
                                      );
                                    })
                                    .toList(growable: false),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          OutlinedButton.icon(
                            onPressed: () {
                              applyScannedItem(scanController.text);
                            },
                            icon: const Icon(Icons.add_task_rounded),
                            label: const Text('Apply scan'),
                          ),
                          if (selectedItem != null)
                            Chip(
                              avatar: const Icon(
                                Icons.inventory_2_rounded,
                                size: 18,
                              ),
                              label: Text(
                                'Selected: Unit ${selectedItem!.unitNumber}',
                              ),
                              onDeleted: () {
                                setModalState(() {
                                  selectedItem = null;
                                  itemIdentifierController.clear();
                                  dialogError = null;
                                });
                              },
                            ),
                        ],
                      ),
                      if (selectedItem != null) ...<Widget>[
                        const SizedBox(height: 8),
                        Text(
                          selectedItem!.serialCode?.trim().isNotEmpty == true
                              ? 'Serial ${selectedItem!.serialCode} • Internal ID ${selectedItem!.shortId}'
                              : 'Internal ID ${selectedItem!.shortId}',
                          style: context.theme.textTheme.bodySmall?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Expanded(
                        child: _PackOpenBinGridPanel(
                          group: activeGroup,
                          selectedBinId: selectedOpenBinId,
                          isSelectable: isCompatibleBin,
                          restrictToExistingVariantBin:
                              restrictToExistingVariantBin,
                          onSelectBin: (WarehouseStorageBinRecord bin) {
                            setModalState(() {
                              selectedOpenBinId = bin.id;
                              dialogError = null;
                            });
                          },
                        ),
                      ),
                      if (selectableGroups.isEmpty) ...<Widget>[
                        const SizedBox(height: 12),
                        Text(
                          'No compatible open-bin slots are available right now.',
                          style: context.theme.textTheme.bodySmall?.copyWith(
                            color: context.theme.colorScheme.error,
                          ),
                        ),
                      ],
                      if (dialogError != null) ...<Widget>[
                        const SizedBox(height: 12),
                        Text(
                          dialogError!,
                          style: context.theme.textTheme.bodySmall?.copyWith(
                            color: context.theme.colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                final String itemIdentifier =
                                    itemIdentifierController.text.trim();
                                if (selectedItem == null ||
                                    itemIdentifier.isEmpty) {
                                  setModalState(() {
                                    dialogError =
                                        'Scan or select one packing item first.';
                                  });
                                  return;
                                }
                                if (selectedGroupId == null) {
                                  setModalState(() {
                                    dialogError = 'Select an open bin group.';
                                  });
                                  return;
                                }
                                if (selectedOpenBinId == null) {
                                  setModalState(() {
                                    dialogError = 'Select an open bin slot.';
                                  });
                                  return;
                                }

                                final WarehouseStorageBinRecord selectedBin =
                                    availableBins.firstWhere(
                                      (WarehouseStorageBinRecord bin) =>
                                          bin.id == selectedOpenBinId,
                                    );
                                final String openBinLabel =
                                    selectedBin.binCode.isNotEmpty
                                    ? selectedBin.binCode
                                    : selectedBin.cellLabel;

                                Navigator.of(context).pop(
                                  _PackOpenBinRequest(
                                    itemIdentifier: itemIdentifier,
                                    itemLabel:
                                        'unit ${selectedItem!.unitNumber}',
                                    selectedPackingGroupId: selectedGroupId!,
                                    openBinId: selectedOpenBinId!,
                                    openBinLabel: openBinLabel,
                                  ),
                                );
                              },
                              child: const Text('Packed item'),
                            ),
                          ),
                        ],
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

    scanController.dispose();
    scanFocusNode.dispose();
    itemIdentifierController.dispose();
    return result;
  }

  Future<_QcInspectRequest?> _showQcInspectDialog({
    required int lineNumber,
    required List<ProductionUnitItem> items,
    required List<WarehouseProductionStageOption> returnStages,
  }) async {
    final TextEditingController identifierController = TextEditingController();
    String resolution = 'pass';
    String? selectedReturnStageId = returnStages.isNotEmpty
        ? returnStages.first.id
        : null;
    String? dialogError;

    final _QcInspectRequest? result = await showDialog<_QcInspectRequest>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return AlertDialog(
              scrollable: true,
              title: Text('Inspect QC Item For Line $lineNumber'),
              content: SizedBox(
                width: 460,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TextField(
                      controller: identifierController,
                      decoration: const InputDecoration(
                        labelText: 'Item identifier',
                        hintText: 'Enter unit number or item UUID',
                      ),
                    ),
                    const SizedBox(height: 16),
                    SegmentedButton<String>(
                      segments: const <ButtonSegment<String>>[
                        ButtonSegment<String>(
                          value: 'pass',
                          label: Text('Pass'),
                        ),
                        ButtonSegment<String>(
                          value: 'send_back',
                          label: Text('Send back'),
                        ),
                      ],
                      selected: <String>{resolution},
                      onSelectionChanged: (Set<String> selection) {
                        setModalState(() {
                          resolution = selection.first;
                          dialogError = null;
                        });
                      },
                    ),
                    if (resolution == 'send_back') ...<Widget>[
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: selectedReturnStageId,
                        decoration: const InputDecoration(
                          labelText: 'Return stage',
                        ),
                        items: returnStages
                            .map(
                              (WarehouseProductionStageOption stage) =>
                                  DropdownMenuItem<String>(
                                    value: stage.id,
                                    child: Text(stage.name),
                                  ),
                            )
                            .toList(growable: false),
                        onChanged: (String? value) {
                          setModalState(() {
                            selectedReturnStageId = value;
                            dialogError = null;
                          });
                        },
                      ),
                    ],
                    if (dialogError != null) ...<Widget>[
                      const SizedBox(height: 12),
                      Text(
                        dialogError!,
                        style: context.theme.textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.error,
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
                  onPressed: () {
                    final String identifier = identifierController.text.trim();
                    if (identifier.isEmpty) {
                      setModalState(() {
                        dialogError = 'Item identifier is required.';
                      });
                      return;
                    }

                    final ProductionUnitItem? matchedItem = items
                        .where(
                          (ProductionUnitItem item) =>
                              item.id == identifier ||
                              item.unitNumber.toString() == identifier ||
                              item.shortId.toLowerCase() ==
                                  identifier.toLowerCase() ||
                              (item.serialCode?.trim().toLowerCase() ?? '') ==
                                  identifier.toLowerCase(),
                        )
                        .cast<ProductionUnitItem?>()
                        .firstWhere(
                          (ProductionUnitItem? item) => item != null,
                          orElse: () => null,
                        );

                    if (matchedItem == null) {
                      setModalState(() {
                        dialogError = 'No QC item matched that identifier.';
                      });
                      return;
                    }

                    if (resolution == 'send_back' &&
                        (selectedReturnStageId == null ||
                            selectedReturnStageId!.isEmpty)) {
                      setModalState(() {
                        dialogError = 'Choose a return stage.';
                      });
                      return;
                    }

                    Navigator.of(context).pop(
                      _QcInspectRequest(
                        item: matchedItem,
                        resolution: resolution,
                        returnStageId: resolution == 'send_back'
                            ? selectedReturnStageId
                            : null,
                      ),
                    );
                  },
                  child: Text(
                    resolution == 'pass' ? 'Inspect and pass' : 'Send back',
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    // identifierController.dispose();
    return result;
  }

  Future<void> _sendLineItemToStain(
    _StageQueueDetailEntry entry, {
    ProductionUnitItem? preselectedItem,
  }) async {
    final _ItemActionRequest? request = await _showItemActionDialog(
      title: 'Send Item To Stain',
      actionLabel: 'Send to stain',
      reasonLabel: 'Stain reason',
      reasonHint: 'Describe why this unit is being routed to stain.',
      items: preselectedItem == null
          ? _queueItemsForLine(entry.line.id)
          : <ProductionUnitItem>[preselectedItem],
    );
    if (!mounted) {
      return;
    }
    if (request == null) {
      return;
    }

    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null) {
      return;
    }

    _applyStateChange(() {
      _selectedDetailLineId = entry.line.id;
    });

    context.read<ProductionStageWorkspaceBloc>().add(
      ProductionStageWorkspaceEvent.sendItemToStain(
        warehouseId: warehouseId,
        stage: widget.stageLabel,
        items: request.items,
        reason: request.reason,
        successMessage: request.items.length == 1
            ? 'Unit ${request.items.first.unitNumber} was sent to stain from line ${entry.line.lineNumber}.'
            : '${request.items.length} units were sent to stain from line ${entry.line.lineNumber}.',
      ),
    );
  }

  Future<void> _rejectLineItem(
    _StageQueueDetailEntry entry, {
    ProductionUnitItem? preselectedItem,
    bool isRedo = false,
  }) async {
    final List<ProductionUnitItem> selectableUnits =
        (preselectedItem == null
                ? _queueItemsForLine(entry.line.id)
                : <ProductionUnitItem>[preselectedItem])
            .where((ProductionUnitItem item) {
              return item.status != 'completed' &&
                  item.status != 'rejected' &&
                  !item.isStain;
            })
            .toList(growable: false);

    List<ProductionStageRejectionPanel> panels =
        const <ProductionStageRejectionPanel>[];
    try {
      panels = await getIt<ProductionOrderService>().fetchStageRejectionPanels(
        productVariantId: entry.line.productVariantId,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to load affected panel choices right now.'),
        ),
      );
      return;
    }
    if (!mounted) {
      return;
    }

    final String? message = await _showRejectStageItemSheet(
      entry: entry,
      selectableUnits: selectableUnits,
      panels: panels,
      preselectedItem: isRedo && selectableUnits.length == 1
          ? selectableUnits.first
          : null,
      isRedo: isRedo,
    );
    if (!mounted || message == null) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    _loadStageBoard();
  }
}

class _PackedItemSheet extends StatefulWidget {
  const _PackedItemSheet({
    required this.poNumber,
    required this.line,
    required this.onLoadActiveTempBin,
    required this.onScanItem,
    this.initialItemIdentifier,
  });

  final String poNumber;
  final ProductionOrderLineDetail line;
  final String? initialItemIdentifier;
  final Future<ProductionPackingTempBinSummary?> Function() onLoadActiveTempBin;
  final Future<ProductionPackingTempBinSummary> Function(String itemIdentifier)
  onScanItem;

  @override
  State<_PackedItemSheet> createState() => _PackedItemSheetState();
}

class _PackedItemSheetState extends State<_PackedItemSheet> {
  late final TextEditingController _scanController;
  ProductionPackingTempBinSummary? _activeTempBin;
  bool _isLoadingActiveTempBin = true;
  bool _isSubmitting = false;
  bool _hasStagedItem = false;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _scanController = TextEditingController(
      text: widget.initialItemIdentifier ?? '',
    );
    _refreshActiveTempBin();
  }

  @override
  void dispose() {
    _scanController.dispose();
    super.dispose();
  }

  Future<void> _refreshActiveTempBin() async {
    setState(() {
      _isLoadingActiveTempBin = true;
      _inlineError = null;
    });

    try {
      final ProductionPackingTempBinSummary? summary = await widget
          .onLoadActiveTempBin();
      if (!mounted) {
        return;
      }
      setState(() {
        _activeTempBin = summary;
        _isLoadingActiveTempBin = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoadingActiveTempBin = false;
        _inlineError = '$error'.replaceFirst('Bad state: ', '');
      });
    }
  }

  Future<void> _scanItem() async {
    final String itemIdentifier = _scanController.text.trim();
    if (itemIdentifier.isEmpty) {
      setState(() {
        _inlineError = 'Enter an item ID or unit number.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _inlineError = null;
    });

    try {
      final ProductionPackingTempBinSummary summary = await widget.onScanItem(
        itemIdentifier,
      );
      if (!mounted) {
        return;
      }
      _scanController.clear();
      setState(() {
        _activeTempBin = summary;
        _hasStagedItem = true;
        _isSubmitting = false;
      });
      await _refreshActiveTempBin();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            summary.tempBinCode?.isNotEmpty == true
                ? '${summary.tempBinCode} now has ${summary.quantity} staged item(s).'
                : 'Packed item staged in temp bin.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSubmitting = false;
        _inlineError = '$error'.replaceFirst('Bad state: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 8,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Packed item',
              style: context.theme.textTheme.titleLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Scan packed items into the temporary packing bin. Move the temp bin to an open-bin slot from the Temp Bin Items tab.',
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.shellCanvasColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.shellBorderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${widget.poNumber.isNotEmpty ? widget.poNumber : 'PO'} • ${widget.line.productName}',
                    style: context.theme.textTheme.titleSmall?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Packing quantity: ${widget.line.requestedQuantity}',
                    style: context.theme.textTheme.bodySmall?.copyWith(
                      color: context.shellMutedTextColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.line.color} / ${widget.line.size} / ${widget.line.unit}',
                    style: context.theme.textTheme.bodySmall?.copyWith(
                      color: context.shellMutedTextColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _scanController,
              enabled: !_isSubmitting,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Item ID or unit number',
                hintText: 'Example: 8',
              ),
              onSubmitted: (_) => _scanItem(),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _isSubmitting ? null : _scanItem,
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: Text(_isSubmitting ? 'Scanning...' : 'Scan item'),
            ),
            const SizedBox(height: 16),
            if (_isLoadingActiveTempBin)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: BrandedLoadingIndicator()),
              )
            else if (_activeTempBin != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.shellCanvasColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.shellBorderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _activeTempBin!.tempBinCode?.isNotEmpty == true
                          ? _activeTempBin!.tempBinCode!
                          : 'Active temp bin',
                      style: context.theme.textTheme.titleSmall?.copyWith(
                        color: context.shellPrimaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Staged count: ${_activeTempBin!.quantity}',
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            if (_inlineError != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                _inlineError!,
                style: context.theme.textTheme.bodySmall?.copyWith(
                  color: context.theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                onPressed: _isSubmitting
                    ? null
                    : () => Navigator.of(context).pop(_hasStagedItem),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
