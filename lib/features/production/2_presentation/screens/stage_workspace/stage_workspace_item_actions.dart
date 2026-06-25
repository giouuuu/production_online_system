part of 'package:production_inventory_system/features/production/2_presentation/screens/production_stage_workspace_screen.dart';

extension _StageWorkspaceItemActions on _ProductionStageWorkspaceScreenState {
  Future<String?> _showRejectStageItemSheet({
    required _StageQueueDetailEntry entry,
    required List<ProductionUnitItem> selectableUnits,
    required List<ProductionStageRejectionPanel> panels,
    required ProductionUnitItem? preselectedItem,
    required bool isRedo,
  }) async {
    final TextEditingController scanController = TextEditingController();
    final TextEditingController reasonController = TextEditingController();
    final FocusNode scanFocusNode = FocusNode();
    final Map<String, TextEditingController> panelNoteControllers =
        <String, TextEditingController>{
          for (final ProductionStageRejectionPanel panel in panels)
            panel.id: TextEditingController(),
        };
    final Set<String> selectedPanelIds = <String>{};
    ProductionUnitItem? selectedUnit = preselectedItem;
    bool isSubmitting = false;
    String? inlineError;

    final String? result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            final bool reasonIsValid =
                reasonController.text.trim().isNotEmpty &&
                reasonController.text.trim().length <= 240;
            final bool notesAreValid = selectedPanelIds.every(
              (String id) =>
                  (panelNoteControllers[id]?.text.trim().length ?? 0) <= 240,
            );
            final bool canSubmit =
                !isSubmitting &&
                selectedUnit != null &&
                reasonIsValid &&
                selectedPanelIds.isNotEmpty &&
                notesAreValid &&
                panels.isNotEmpty;

            void refocusScanner() {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (scanFocusNode.canRequestFocus) {
                  scanFocusNode.requestFocus();
                }
              });
            }

            void selectScannedUnit(String rawValue) {
              final String value = rawValue.trim();
              if (value.isEmpty) {
                refocusScanner();
                return;
              }
              final ProductionUnitItem? unit = _findScannedProductionItem(
                selectableUnits,
                value,
              );
              setModalState(() {
                scanController.clear();
                if (unit == null) {
                  inlineError =
                      'No available unit matched QR production item ID "$value".';
                } else {
                  selectedUnit = unit;
                  inlineError = null;
                }
              });
              refocusScanner();
            }

            Future<void> submit() async {
              if (!canSubmit || selectedUnit == null) {
                return;
              }
              final List<RejectedPanelDraft> selectedPanels = panels
                  .where(
                    (ProductionStageRejectionPanel panel) =>
                        selectedPanelIds.contains(panel.id),
                  )
                  .map(
                    (ProductionStageRejectionPanel panel) => RejectedPanelDraft(
                      productCategoryPanelId: panel.id,
                      panelCode: panel.panelCode,
                      panelName: panel.panelName,
                      problemNote: panelNoteControllers[panel.id]?.text,
                    ),
                  )
                  .toList(growable: false);

              setModalState(() {
                isSubmitting = true;
                inlineError = null;
              });
              try {
                final String message = await getIt<ProductionOrderService>()
                    .rejectProductionStageItem(
                      productionOrderDetailId: entry.line.id,
                      itemIdentifier: selectedUnit!.id,
                      reason: reasonController.text.trim(),
                      rejectedPanels: selectedPanels,
                    );
                if (context.mounted) {
                  Navigator.of(context).pop(message);
                }
              } catch (error) {
                if (!context.mounted) {
                  return;
                }
                setModalState(() {
                  isSubmitting = false;
                  inlineError = error is StateError
                      ? error.message
                      : 'Unable to reject this unit right now.';
                });
              }
            }

            return SizedBox(
              height: MediaQuery.of(context).size.height * 0.94,
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: context.shellBorderColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          isRedo ? 'Reject redo item' : 'Reject item',
                          style: context.theme.textTheme.titleLarge?.copyWith(
                            color: context.shellPrimaryTextColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'This removes only the selected unit from active production flow.',
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          entry.order.poNumber,
                          style: context.theme.textTheme.titleMedium?.copyWith(
                            color: context.shellPrimaryTextColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Line ${entry.line.lineNumber} / ${entry.line.productName} / ${widget.stageLabel}',
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: context.shellBorderColor),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                      children: <Widget>[
                        Text(
                          'Select item *',
                          style: context.theme.textTheme.titleSmall?.copyWith(
                            color: context.shellPrimaryTextColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: scanController,
                          focusNode: scanFocusNode,
                          enabled: !isSubmitting,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            hintText: 'Search or scan production item QR...',
                            prefixIcon: Icon(Icons.qr_code_scanner_rounded),
                          ),
                          onSubmitted: selectScannedUnit,
                        ),
                        if (selectableUnits.isEmpty) ...<Widget>[
                          const SizedBox(height: 10),
                          Text(
                            'Start this stage first to generate items before rejecting a unit.',
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.theme.colorScheme.error,
                            ),
                          ),
                        ] else ...<Widget>[
                          const SizedBox(height: 10),
                          if (selectedUnit == null)
                            Text(
                              'Scan the unit QR to load the selected item here.',
                              style: context.theme.textTheme.bodyMedium
                                  ?.copyWith(
                                    color: context.shellMutedTextColor,
                                  ),
                            )
                          else
                            Builder(
                              builder: (BuildContext context) {
                                final ProductionUnitItem unit = selectedUnit!;
                                final WarehouseLine? warehouseLine =
                                    _warehouseLines.cast<WarehouseLine?>()
                                        .firstWhere(
                                          (WarehouseLine? line) =>
                                              line?.id == unit.warehouseLineId,
                                          orElse: () => null,
                                        );
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text('Unit #${unit.unitNumber}'),
                                    subtitle: Text(
                                      '${unit.currentStageName ?? widget.stageLabel}'
                                      '${warehouseLine == null ? '' : ' / ${warehouseLine.name}'}',
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                        const SizedBox(height: 14),
                        TextField(
                          controller: reasonController,
                          enabled: !isSubmitting,
                          minLines: 2,
                          maxLines: 3,
                          maxLength: 240,
                          decoration: const InputDecoration(
                            labelText: 'Reject reason *',
                            hintText: 'Describe why this item is rejected...',
                          ),
                          onChanged: (_) => setModalState(() {
                            inlineError = null;
                          }),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Affected panels *',
                          style: context.theme.textTheme.titleSmall?.copyWith(
                            color: context.shellPrimaryTextColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Select every panel with defects. Notes are optional.',
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                        if (panels.isEmpty) ...<Widget>[
                          const SizedBox(height: 12),
                          Text(
                            'No panel list is configured for this product category yet.\n'
                            'Add panels in Inventory Master Data before rejecting this item.',
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.theme.colorScheme.error,
                            ),
                          ),
                        ] else ...<Widget>[
                          const SizedBox(height: 8),
                          ...panels.map((ProductionStageRejectionPanel panel) {
                            final bool selected = selectedPanelIds.contains(
                              panel.id,
                            );
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: Column(
                                children: <Widget>[
                                  CheckboxListTile(
                                    value: selected,
                                    onChanged: isSubmitting
                                        ? null
                                        : (bool? value) {
                                            setModalState(() {
                                              if (value ?? false) {
                                                selectedPanelIds.add(panel.id);
                                              } else {
                                                selectedPanelIds.remove(
                                                  panel.id,
                                                );
                                              }
                                              inlineError = null;
                                            });
                                          },
                                    title: Text(panel.panelName),
                                    subtitle: Text(panel.panelCode),
                                    secondary: panel.isRequired
                                        ? const Icon(Icons.star_outline_rounded)
                                        : null,
                                  ),
                                  if (selected)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        0,
                                        16,
                                        14,
                                      ),
                                      child: TextField(
                                        controller:
                                            panelNoteControllers[panel.id],
                                        enabled: !isSubmitting,
                                        maxLength: 240,
                                        decoration: const InputDecoration(
                                          hintText:
                                              'Optional note for this panel...',
                                        ),
                                        onChanged: (_) => setModalState(() {
                                          inlineError = null;
                                        }),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }),
                        ],
                        if (inlineError != null) ...<Widget>[
                          const SizedBox(height: 8),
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
                  Divider(height: 1, color: context.shellBorderColor),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        TextButton(
                          onPressed: isSubmitting
                              ? null
                              : () => Navigator.of(context).pop(),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 10),
                        FilledButton.icon(
                          onPressed: canSubmit ? submit : null,
                          icon: isSubmitting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.cancel_outlined),
                          label: Text(
                            isSubmitting ? 'Rejecting...' : 'Reject item',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    return result;
  }

  Future<_ItemActionRequest?> _showItemActionDialog({
    required String title,
    required String actionLabel,
    required String reasonLabel,
    required String reasonHint,
    required List<ProductionUnitItem> items,
  }) async {
    if (items.isEmpty) {
      if (!mounted) {
        return null;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No queued items are available for that action.'),
        ),
      );
      return null;
    }

    final TextEditingController reasonController = TextEditingController();
    final TextEditingController barcodeController = TextEditingController();
    final FocusNode barcodeFocusNode = FocusNode();
    final Set<String> selectedItemIds = <String>{items.first.id};
    bool hasExplicitSelection = false;
    String? dialogMessage;

    final _ItemActionRequest? result = await showDialog<_ItemActionRequest>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            final double dialogHeight =
                (MediaQuery.of(context).size.height * 0.62).clamp(320.0, 520.0);

            void refocusScanField() {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (barcodeFocusNode.canRequestFocus) {
                  barcodeFocusNode.requestFocus();
                }
              });
            }

            void applyBarcodeSelection(String rawValue) {
              if (rawValue.trim().isEmpty) {
                refocusScanField();
                return;
              }

              final ProductionUnitItem? matchedItem =
                  _findScannedProductionItem(items, rawValue);
              if (matchedItem == null) {
                setModalState(() {
                  barcodeController.clear();
                  dialogMessage =
                      'No unit matched QR production item ID "$rawValue".';
                });
                refocusScanField();
                return;
              }

              setModalState(() {
                if (!hasExplicitSelection) {
                  selectedItemIds.clear();
                }
                selectedItemIds.add(matchedItem.id);
                hasExplicitSelection = true;
                barcodeController.clear();
                dialogMessage = null;
              });
              refocusScanField();
            }

            return AlertDialog(
              scrollable: true,
              title: Text(title),
              content: SizedBox(
                width: 520,
                height: dialogHeight,
                // SEARCH: runtime-error dialog content Column overflow source
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TextField(
                      controller: barcodeController,
                      focusNode: barcodeFocusNode,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'Scan production item QR',
                        hintText: 'QR contains production_item.id',
                        prefixIcon: Icon(Icons.qr_code_scanner_rounded),
                      ),
                      onSubmitted: applyBarcodeSelection,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        OutlinedButton.icon(
                          onPressed: () {
                            applyBarcodeSelection(barcodeController.text);
                          },
                          icon: const Icon(Icons.add_task_rounded),
                          label: const Text('Apply scan'),
                        ),
                        TextButton(
                          onPressed: () {
                            setModalState(() {
                              hasExplicitSelection = true;
                              selectedItemIds
                                ..clear()
                                ..addAll(
                                  items.map(
                                    (ProductionUnitItem item) => item.id,
                                  ),
                                );
                            });
                          },
                          child: const Text('Select all'),
                        ),
                        TextButton(
                          onPressed: () {
                            setModalState(() {
                              hasExplicitSelection = true;
                              selectedItemIds.clear();
                            });
                          },
                          child: const Text('Clear'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (BuildContext context, int index) {
                          final ProductionUnitItem item = items[index];
                          final bool isSelected = selectedItemIds.contains(
                            item.id,
                          );
                          final String primaryLabel =
                              item.serialCode?.trim().isNotEmpty ?? false
                              ? item.serialCode!
                              : item.shortId;
                          return CheckboxListTile(
                            dense: true,
                            value: isSelected,
                            controlAffinity: ListTileControlAffinity.leading,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              'Unit ${item.unitNumber} • $primaryLabel',
                            ),
                            subtitle: Text(
                              item.serialCode?.trim().isNotEmpty ?? false
                                  ? 'Internal ID ${item.shortId}'
                                  : 'No serial recorded',
                            ),
                            onChanged: (bool? value) {
                              setModalState(() {
                                hasExplicitSelection = true;
                                if (value ?? false) {
                                  selectedItemIds.add(item.id);
                                } else {
                                  selectedItemIds.remove(item.id);
                                }
                                dialogMessage = null;
                              });
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${selectedItemIds.length} unit${selectedItemIds.length == 1 ? '' : 's'} selected',
                      style: context.theme.textTheme.bodyMedium?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                    if (dialogMessage != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        dialogMessage!,
                        style: context.theme.textTheme.bodySmall?.copyWith(
                          color: context.theme.colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    TextField(
                      controller: reasonController,
                      minLines: 2,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: reasonLabel,
                        hintText: reasonHint,
                      ),
                    ),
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
                    final String reason = reasonController.text.trim();
                    if (reason.isEmpty || selectedItemIds.isEmpty) {
                      setModalState(() {
                        dialogMessage = reason.isEmpty
                            ? 'Add a reason before continuing.'
                            : 'Select at least one unit before continuing.';
                      });
                      return;
                    }

                    final List<ProductionUnitItem> selectedItems = items
                        .where((ProductionUnitItem item) {
                          return selectedItemIds.contains(item.id);
                        })
                        .toList(growable: false);

                    Navigator.of(context).pop(
                      _ItemActionRequest(items: selectedItems, reason: reason),
                    );
                  },
                  child: Text(actionLabel),
                ),
              ],
            );
          },
        );
      },
    );

    // reasonController.dispose();
    // barcodeController.dispose();
    return result;
  }

  Future<bool> _confirmStageAction({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(message),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  bool _canShowStageScanAction() {
    return switch (widget.stageLabel) {
      'Printing' || 'Embroidery' || 'Sewing' || 'QC' || 'Packing' => true,
      _ => false,
    };
  }

  List<_StageIssueItemEntry> _buildScannableStageItemEntries() {
    final List<_StageIssueItemEntry> entries = <_StageIssueItemEntry>[];

    for (final ProductionOrderDetail order in _orders) {
      for (final ProductionOrderLineDetail line in _stageLines(order)) {
        final _StageQueueDetailEntry lineEntry = _StageQueueDetailEntry(
          order: order,
          line: line,
        );

        for (final ProductionUnitItem item in _queueItemsForLine(line.id)) {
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

    return entries;
  }

  String _currentWarehouseLineLabelForItem(
    ProductionUnitItem item,
    ProductionOrderLineDetail line,
  ) {
    final String? warehouseLineId =
        item.warehouseLineId ?? line.warehouseLineId;
    if (warehouseLineId == null || warehouseLineId.trim().isEmpty) {
      return 'Not assigned';
    }

    final WarehouseLineRecord? record = _warehouseLineRecords
        .where((WarehouseLineRecord line) => line.id == warehouseLineId)
        .cast<WarehouseLineRecord?>()
        .firstWhere(
          (WarehouseLineRecord? line) => line != null,
          orElse: () => null,
        );
    return record?.name ?? warehouseLineId;
  }

  List<_StageScannedItemActionKind> _scanActionsForStage() {
    return switch (widget.stageLabel) {
      'Printing' || 'Embroidery' || 'Sewing' => <_StageScannedItemActionKind>[
        _StageScannedItemActionKind.done,
        _StageScannedItemActionKind.rejectItem,
        _StageScannedItemActionKind.sendToStain,
      ],
      'QC' => <_StageScannedItemActionKind>[
        _StageScannedItemActionKind.inspect,
        _StageScannedItemActionKind.passRemaining,
        _StageScannedItemActionKind.rejectItem,
      ],
      'Packing' => <_StageScannedItemActionKind>[
        _StageScannedItemActionKind.packItem,
      ],
      _ => const <_StageScannedItemActionKind>[],
    };
  }

  String _scanActionLabel(_StageScannedItemActionKind action) {
    return switch (action) {
      _StageScannedItemActionKind.done => 'Done',
      _StageScannedItemActionKind.rejectItem => 'Reject item',
      _StageScannedItemActionKind.sendToStain => 'Send to stain',
      _StageScannedItemActionKind.inspect => 'Inspect',
      _StageScannedItemActionKind.passRemaining => 'Pass remaining',
      _StageScannedItemActionKind.packItem => 'Packed item',
    };
  }

  IconData _scanActionIcon(_StageScannedItemActionKind action) {
    return switch (action) {
      _StageScannedItemActionKind.done => Icons.check_circle_rounded,
      _StageScannedItemActionKind.rejectItem => Icons.cancel_outlined,
      _StageScannedItemActionKind.sendToStain => Icons.colorize_rounded,
      _StageScannedItemActionKind.inspect => Icons.fact_check_rounded,
      _StageScannedItemActionKind.passRemaining =>
        Icons.playlist_add_check_circle_rounded,
      _StageScannedItemActionKind.packItem => Icons.inventory_2_rounded,
    };
  }

  Future<void> _showStageScanDialog() async {
    final List<_StageIssueItemEntry> entries =
        _buildScannableStageItemEntries();
    final List<_StageScannedItemActionKind> actions = _scanActionsForStage();
    final TextEditingController scanController = TextEditingController();
    final FocusNode scanFocusNode = FocusNode();
    _StageIssueItemEntry? matchedEntry;
    String? inlineError;

    final _StageScannedItemActionRequest?
    request = await showDialog<_StageScannedItemActionRequest>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            void refocusScanField() {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (scanFocusNode.canRequestFocus) {
                  scanFocusNode.requestFocus();
                }
              });
            }

            void applyScan(String rawValue) {
              if (rawValue.trim().isEmpty) {
                refocusScanField();
                return;
              }

              final ProductionUnitItem? matchedItem =
                  _findScannedProductionItem(
                    entries
                        .map((_StageIssueItemEntry entry) => entry.item)
                        .toList(growable: false),
                    rawValue,
                  );

              setModalState(() {
                scanController.clear();
                if (matchedItem == null) {
                  matchedEntry = null;
                  inlineError =
                      'This item is not currently in ${widget.stageLabel}.';
                  return;
                }

                matchedEntry = entries
                    .where(
                      (_StageIssueItemEntry entry) =>
                          entry.item.id == matchedItem.id,
                    )
                    .cast<_StageIssueItemEntry?>()
                    .firstWhere(
                      (_StageIssueItemEntry? entry) => entry != null,
                      orElse: () => null,
                    );
                inlineError = matchedEntry == null
                    ? 'This item is not currently in ${widget.stageLabel}.'
                    : null;
              });
              refocusScanField();
            }

            return AlertDialog(
              scrollable: true,
              title: Text('Scan ${widget.stageLabel} item'),
              content: SizedBox(
                width: 560,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    TextField(
                      controller: scanController,
                      focusNode: scanFocusNode,
                      autofocus: true,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: 'Scan production item QR',
                        hintText: 'QR contains production_item.id',
                        prefixIcon: const Icon(Icons.qr_code_scanner_rounded),
                        suffixIcon: IconButton(
                          tooltip: 'Apply scan',
                          onPressed: () => applyScan(scanController.text),
                          icon: const Icon(Icons.add_task_rounded),
                        ),
                      ),
                      onSubmitted: applyScan,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Scan an item and the modal will show actions only if that item currently belongs to ${widget.stageLabel}.',
                      style: context.theme.textTheme.bodyMedium?.copyWith(
                        color: context.shellMutedTextColor,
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
                    if (matchedEntry != null) ...<Widget>[
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: context.shellCanvasColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.shellBorderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '${matchedEntry!.order.poNumber} / PO Detail ${matchedEntry!.line.lineNumber}',
                              style: context.theme.textTheme.titleMedium
                                  ?.copyWith(
                                    color: context.shellPrimaryTextColor,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            _PriorityDetailRow(
                              label: 'Product',
                              value: matchedEntry!.line.productName,
                            ),
                            _PriorityDetailRow(
                              label: 'Variant',
                              value:
                                  '${matchedEntry!.line.sku} / ${matchedEntry!.line.color} / ${matchedEntry!.line.size}',
                            ),
                            _PriorityDetailRow(
                              label: 'Line',
                              value: _currentWarehouseLineLabelForItem(
                                matchedEntry!.item,
                                matchedEntry!.line,
                              ),
                            ),
                            _PriorityDetailRow(
                              label: 'Status',
                              value: _formatStageStatus(
                                matchedEntry!.item.status,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: actions
                            .map((_StageScannedItemActionKind action) {
                              final bool emphasize =
                                  action == _StageScannedItemActionKind.done ||
                                  action ==
                                      _StageScannedItemActionKind.inspect ||
                                  action ==
                                      _StageScannedItemActionKind.packItem;
                              final Widget child = Text(
                                _scanActionLabel(action),
                              );
                              return emphasize
                                  ? FilledButton.icon(
                                      onPressed: () =>
                                          Navigator.of(context).pop(
                                            _StageScannedItemActionRequest(
                                              entry: matchedEntry!,
                                              action: action,
                                            ),
                                          ),
                                      icon: Icon(_scanActionIcon(action)),
                                      label: child,
                                    )
                                  : OutlinedButton.icon(
                                      onPressed: () =>
                                          Navigator.of(context).pop(
                                            _StageScannedItemActionRequest(
                                              entry: matchedEntry!,
                                              action: action,
                                            ),
                                          ),
                                      icon: Icon(_scanActionIcon(action)),
                                      label: child,
                                    );
                            })
                            .toList(growable: false),
                      ),
                    ],
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );

    scanController.dispose();
    scanFocusNode.dispose();

    if (!mounted || request == null) {
      return;
    }

    await _handleScannedStageItemAction(request);
  }

  Future<void> _handleScannedStageItemAction(
    _StageScannedItemActionRequest request,
  ) async {
    final _StageIssueItemEntry entry = request.entry;
    _applyStateChange(() {
      _selectedDetailLineId = entry.line.id;
      _selectedIssueItemId = entry.item.id;
    });

    switch (request.action) {
      case _StageScannedItemActionKind.done:
        await _markLineDone(
          orderId: entry.order.id,
          line: entry.line,
          selectedItems: <ProductionUnitItem>[entry.item],
        );
        return;
      case _StageScannedItemActionKind.rejectItem:
        await _rejectLineItem(entry.lineEntry, preselectedItem: entry.item);
        return;
      case _StageScannedItemActionKind.sendToStain:
        await _sendLineItemToStain(
          entry.lineEntry,
          preselectedItem: entry.item,
        );
        return;
      case _StageScannedItemActionKind.inspect:
        await _inspectScannedQcItem(entry);
        return;
      case _StageScannedItemActionKind.passRemaining:
        await _passRemainingQcItems(entry.lineEntry);
        return;
      case _StageScannedItemActionKind.packItem:
        await _packLineItem(entry.lineEntry, preselectedItem: entry.item);
        return;
    }
  }

  Future<void> _inspectScannedQcItem(_StageIssueItemEntry entry) async {
    final List<WarehouseProductionStageOption> returnStages =
        await _loadQcReturnStages();
    if (!mounted) {
      return;
    }

    final _QcInspectRequest? request = await _showQcInspectDialog(
      lineNumber: entry.line.lineNumber,
      items: <ProductionUnitItem>[entry.item],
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

  Future<void> _handleIssueItemAction(
    _StageIssueItemEntry entry,
    _IssueItemAction action,
  ) async {
    _applyStateChange(() {
      _selectedDetailLineId = entry.line.id;
      _selectedIssueItemId = entry.item.id;
    });

    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null) {
      return;
    }

    if (entry.item.isHold) {
      await _handleHeldItemAction(
        warehouseId: warehouseId,
        entry: entry,
        action: action,
      );
      return;
    }

    if (_isRedoItem(entry.item)) {
      await _handleRedoItemAction(
        warehouseId: warehouseId,
        entry: entry,
        action: action,
      );
    }
  }

  Future<void> _handleRedoItemAction({
    required String warehouseId,
    required _StageIssueItemEntry entry,
    required _IssueItemAction action,
  }) async {
    if (action.kind == _IssueItemActionKind.proceedToNextStage) {
      final bool confirmed = await _confirmStageAction(
        title: 'Complete redo item?',
        message:
            'This will complete redo for unit ${entry.item.unitNumber} and return it to the backend-selected stage.',
        confirmLabel: 'Done',
      );
      if (!mounted || !confirmed) {
        return;
      }

      context.read<ProductionStageWorkspaceBloc>().add(
        ProductionStageWorkspaceEvent.completeRedoItem(
          warehouseId: warehouseId,
          stage: widget.stageLabel,
          item: entry.item,
          successMessage: 'Redo completed for unit ${entry.item.unitNumber}.',
        ),
      );
      return;
    }

    await _rejectLineItem(
      entry.lineEntry,
      preselectedItem: entry.item,
      isRedo: true,
    );
  }

  Future<void> _handleHeldItemAction({
    required String warehouseId,
    required _StageIssueItemEntry entry,
    required _IssueItemAction action,
  }) async {
    final bool isProceed =
        action.kind == _IssueItemActionKind.proceedToNextStage;
    final String resolution = isProceed ? 'proceed' : 'reject';
    final bool confirmed = await _confirmStageAction(
      title: isProceed ? 'Release held item?' : 'Reject held item?',
      message: isProceed
          ? 'This will release unit ${entry.item.unitNumber} from hold and let the backend route it forward.'
          : 'This will reject held unit ${entry.item.unitNumber}.',
      confirmLabel: isProceed ? 'Release item' : 'Reject item',
    );
    if (!mounted || !confirmed) {
      return;
    }

    context.read<ProductionStageWorkspaceBloc>().add(
      ProductionStageWorkspaceEvent.resolveHeldItem(
        warehouseId: warehouseId,
        stage: widget.stageLabel,
        productionItemId: entry.item.id,
        resolution: resolution,
        successMessage: isProceed
            ? 'Unit ${entry.item.unitNumber} released from hold.'
            : 'Held unit ${entry.item.unitNumber} was rejected.',
      ),
    );
  }

  void _syncSelection() {
    final List<_StageQueueDetailEntry> queueEntries = _buildQueueEntries();
    final List<_StageIssueItemEntry> issueEntries =
        _queueTableTab == _QueueTableTab.queue ||
            _queueTableTab == _QueueTableTab.cuttingJobs
        ? const <_StageIssueItemEntry>[]
        : _buildIssueItemEntries(_queueTableTab);

    if (_queueTableTab == _QueueTableTab.cuttingJobs) {
      _selectedDetailLineId = null;
      _selectedIssueItemId = null;
      return;
    }

    if (_queueTableTab == _QueueTableTab.queue) {
      if (queueEntries.isEmpty) {
        _selectedDetailLineId = null;
        _selectedIssueItemId = null;
        return;
      }

      if (_usesSummaryFirstWorkspaceFlow() && _selectedDetailLineId == null) {
        _selectedIssueItemId = null;
        return;
      }

      final bool selectedStillExists = queueEntries.any((
        _StageQueueDetailEntry entry,
      ) {
        return entry.line.id == _selectedDetailLineId;
      });

      if (!selectedStillExists) {
        _selectedDetailLineId = queueEntries.first.line.id;
      }
      _selectedIssueItemId = null;
      return;
    }

    if (issueEntries.isEmpty) {
      _selectedIssueItemId = null;
      _selectedDetailLineId = queueEntries.isNotEmpty
          ? queueEntries.first.line.id
          : null;
      return;
    }

    final _StageIssueItemEntry selectedIssue = issueEntries.firstWhere(
      (_StageIssueItemEntry entry) => entry.item.id == _selectedIssueItemId,
      orElse: () => issueEntries.first,
    );
    _selectedIssueItemId = selectedIssue.item.id;
    _selectedDetailLineId = selectedIssue.line.id;
  }
}
