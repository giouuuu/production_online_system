part of 'package:production_inventory_system/features/production/2_presentation/screens/production_stage_workspace_screen.dart';

extension _StageWorkspaceStageFlowDialogs
    on _ProductionStageWorkspaceScreenState {
  List<_StageQueueDetailEntry> _cuttingStartEntries() {
    if (widget.stageLabel != 'Cutting') {
      return const <_StageQueueDetailEntry>[];
    }

    final List<_StageQueueDetailEntry> entries = <_StageQueueDetailEntry>[];
    for (final ProductionOrderDetail order in _orders) {
      for (final ProductionOrderLineDetail line in order.lines) {
        if (_isEligibleForStage(line)) {
          entries.add(_StageQueueDetailEntry(order: order, line: line));
        }
      }
    }
    entries.sort(
      (_StageQueueDetailEntry left, _StageQueueDetailEntry right) =>
          left.order.dueDate.compareTo(right.order.dueDate),
    );
    return entries;
  }

  bool _canOpenStartCuttingDialog(List<_StageQueueDetailEntry> queuedEntries) {
    if (widget.stageLabel != 'Cutting' || _isSaving || _isLoading) {
      return false;
    }
    return queuedEntries.any(_isValidQueuedCuttingEntry);
  }

  bool _isValidQueuedCuttingEntry(_StageQueueDetailEntry entry) {
    final ProductionOrderLineDetail line = entry.line;
    if (line.warehouseLineId != null) {
      return false;
    }
    if (_activeCuttingJobDetailIds().contains(line.id)) {
      return false;
    }
    if (_hasGeneratedItemsForLine(line.id)) {
      return false;
    }
    return _isEligibleForStage(line);
  }

  bool _selectedCuttingDetailsShareFabric(
    List<_StageQueueDetailEntry> selectedDetails,
  ) {
    if (selectedDetails.isEmpty) {
      return false;
    }
    final String firstFabricKey = _fabricKeyForLine(selectedDetails.first.line);
    return selectedDetails.every(
      (_StageQueueDetailEntry entry) =>
          _fabricKeyForLine(entry.line) == firstFabricKey,
    );
  }

  String _startCuttingValidationMessage({
    required List<_StageQueueDetailEntry> selectedDetails,
    required WarehouseLine? selectedLine,
    required Set<String> allowedWarehouseLineIds,
    required String cpiNumberText,
    required String? expectedWarehouseId,
  }) {
    if (expectedWarehouseId == null || expectedWarehouseId.isEmpty) {
      return 'Selected cutting detail is missing a warehouse.';
    }
    if (selectedDetails.isEmpty) {
      return 'Select at least one queued cutting detail.';
    }
    if (!_selectedCuttingDetailsShareFabric(selectedDetails)) {
      return 'Selected cutting details must use the same fabric.';
    }
    if (selectedDetails.any(
      (_StageQueueDetailEntry entry) => !_isValidQueuedCuttingEntry(entry),
    )) {
      return 'One or more selected details are no longer queued for cutting.';
    }
    if (selectedLine == null) {
      return 'Select a cutting line.';
    }
    if (!allowedWarehouseLineIds.contains(selectedLine.id)) {
      return 'Selected cutting line does not belong to this PO detail warehouse and stage.';
    }
    if (selectedLine.warehouseId != expectedWarehouseId) {
      return 'Selected cutting line does not belong to this warehouse.';
    }
    final num? cpiNumber = num.tryParse(cpiNumberText.trim());
    if (cpiNumber == null || cpiNumber <= 0) {
      return 'Enter a CPI number greater than zero.';
    }
    return 'Select PO detail(s), a cutting line, and a CPI number greater than zero.';
  }

  String? _cuttingWarehouseIdForEntry(_StageQueueDetailEntry entry) {
    final String? lineWarehouseId = entry.line.warehouseId?.trim();
    if (lineWarehouseId != null && lineWarehouseId.isNotEmpty) {
      return lineWarehouseId;
    }
    return AppSessionScope.of(context).selectedWarehouse?.id;
  }

  String? _cuttingStageIdForEntry(_StageQueueDetailEntry entry) {
    final String? stageId = entry.line.productionStageId?.trim();
    if (stageId != null && stageId.isNotEmpty) {
      return stageId;
    }
    return null;
  }

  bool _sameCuttingStartContext(
    _StageQueueDetailEntry left,
    _StageQueueDetailEntry right,
  ) {
    if (_cuttingWarehouseIdForEntry(left) !=
        _cuttingWarehouseIdForEntry(right)) {
      return false;
    }

    final String? leftStageId = _cuttingStageIdForEntry(left);
    final String? rightStageId = _cuttingStageIdForEntry(right);
    if (leftStageId != null || rightStageId != null) {
      return leftStageId == rightStageId;
    }

    return true;
  }

  List<WarehouseLine> _cuttingLinesForEntry(_StageQueueDetailEntry entry) {
    final String? warehouseId = _cuttingWarehouseIdForEntry(entry);
    if (warehouseId == null || warehouseId.isEmpty) {
      return const <WarehouseLine>[];
    }

    final String? productionStageId = _cuttingStageIdForEntry(entry);
    final List<WarehouseLineRecord> matchingLineRecords =
        _warehouseLineRecords
            .where((WarehouseLineRecord record) {
              if (record.warehouseId != warehouseId) {
                return false;
              }
              if (productionStageId != null && productionStageId.isNotEmpty) {
                return record.productionStageId == productionStageId;
              }
              return _normalizeStageValue(
                    record.stageCode ?? record.stageName,
                  ) ==
                  'cutting';
            })
            .toList(growable: false)
          ..sort(
            (WarehouseLineRecord left, WarehouseLineRecord right) =>
                left.name.toLowerCase().compareTo(right.name.toLowerCase()),
          );

    return matchingLineRecords
        .map((WarehouseLineRecord record) {
          return WarehouseLine(
            isDeleted: false,
            isSynced: true,
            syncAction: null,
            localUpdatedAt: record.updatedAt,
            lastSyncedAt: null,
            id: record.id,
            warehouseId: record.warehouseId,
            name: record.name,
            productionStageId: record.productionStageId,
            createdAt: record.createdAt,
            updatedAt: record.updatedAt,
            createdBy: record.createdBy,
          );
        })
        .toList(growable: false);
  }

  String _cuttingLineDropdownLabel(WarehouseLine line) {
    return _isWarehouseLineWorking(line.id)
        ? '${line.name} (currently working)'
        : line.name;
  }

  Future<bool> _confirmWorkingCuttingLineStart() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Cutting line is currently working'),
          content: const Text(
            'This cutting line already has active cutting work. Do you want to add the selected detail(s) to this same line?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Add to Line'),
            ),
          ],
        );
      },
    );
    return confirmed ?? false;
  }

  Future<void> _openStartCuttingDialog({
    _StageQueueDetailEntry? preselectedEntry,
    String? preselectedWarehouseLineId,
    Set<String>? preselectedDetailIds,
  }) async {
    final List<_StageQueueDetailEntry> queuedEntries = _cuttingStartEntries();
    final List<_StageQueueDetailEntry> validQueuedEntries = queuedEntries
        .where(_isValidQueuedCuttingEntry)
        .toList(growable: false);
    if (validQueuedEntries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No queued cutting details are available.'),
        ),
      );
      return;
    }

    final String? message = await _showStartCuttingDialog(
      queuedEntries: validQueuedEntries,
      preselectedEntry: preselectedEntry,
      preselectedWarehouseLineId: preselectedWarehouseLineId,
      preselectedDetailIds: preselectedDetailIds,
    );
    if (!mounted || message == null) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    AppSessionScope.of(context).notifyProductionDataChanged();
    _applyStateChange(() {
      _queueTableTab = _QueueTableTab.cuttingJobs;
      _selectedDetailLineId = null;
      _selectedIssueItemId = null;
    });
    _loadStageBoard();
  }

  Future<String?> _showStartCuttingDialog({
    required List<_StageQueueDetailEntry> queuedEntries,
    _StageQueueDetailEntry? preselectedEntry,
    String? preselectedWarehouseLineId,
    Set<String>? preselectedDetailIds,
  }) async {
    final List<_StageQueueDetailEntry> validQueuedEntries = queuedEntries
        .where(_isValidQueuedCuttingEntry)
        .toList(growable: false);
    final TextEditingController cpiController = TextEditingController();
    final TextEditingController poDetailController = TextEditingController();
    final FocusNode poDetailFocusNode = FocusNode();

    try {
      return await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext dialogContext) {
          _StageQueueDetailEntry selectedEntry =
              preselectedEntry != null &&
                      validQueuedEntries.any(
                        (_StageQueueDetailEntry entry) =>
                            entry.line.id == preselectedEntry.line.id,
                      )
                  ? validQueuedEntries.firstWhere(
                      (_StageQueueDetailEntry entry) =>
                          entry.line.id == preselectedEntry.line.id,
                    )
                  : validQueuedEntries.isNotEmpty
                  ? validQueuedEntries.first
                  : queuedEntries.first;

          poDetailController.text = _poDetailLabel(selectedEntry);
          poDetailController.selection = TextSelection.collapsed(
            offset: poDetailController.text.length,
          );

          String? selectedWarehouseLineId = preselectedWarehouseLineId;
          final Set<String> selectedDetailIds =
              preselectedDetailIds != null && preselectedDetailIds.isNotEmpty
              ? <String>{...preselectedDetailIds}
              : <String>{selectedEntry.line.id};
          bool filterToSamePo = false;
          bool isSubmitting = false;
          String? inlineError;

          List<_StageQueueDetailEntry> matchingEntries() {
            final String fabricKey = _fabricKeyForLine(selectedEntry.line);
            return validQueuedEntries
                .where(
                  (_StageQueueDetailEntry candidate) =>
                      _fabricKeyForLine(candidate.line) == fabricKey &&
                      _sameCuttingStartContext(selectedEntry, candidate),
                )
                .toList(growable: false);
          }

          return StatefulBuilder(
            builder: (BuildContext context, StateSetter setModalState) {
              final List<_StageQueueDetailEntry> sameFabricEntries =
                  matchingEntries();
              final List<_StageQueueDetailEntry> visibleSameFabricEntries =
                  filterToSamePo
                  ? sameFabricEntries.where((
                      _StageQueueDetailEntry entry,
                    ) {
                      return entry.order.id == selectedEntry.order.id;
                    }).toList(growable: false)
                  : sameFabricEntries;
              final Set<String> validSameFabricIds = visibleSameFabricEntries
                  .map((_StageQueueDetailEntry entry) => entry.line.id)
                  .toSet();
              selectedDetailIds.removeWhere(
                (String detailId) => !validSameFabricIds.contains(detailId),
              );

              final List<_StageQueueDetailEntry> selectedDetails =
                  visibleSameFabricEntries
                      .where(
                        (_StageQueueDetailEntry entry) =>
                            selectedDetailIds.contains(entry.line.id),
                      )
                      .toList(growable: false);
              final List<WarehouseLine> availableWarehouseLines =
                  _cuttingLinesForEntry(selectedEntry);
              final Set<String> allowedWarehouseLineIds =
                  availableWarehouseLines
                      .map((WarehouseLine line) => line.id)
                      .toSet();

              if (selectedWarehouseLineId != null &&
                  !allowedWarehouseLineIds.contains(selectedWarehouseLineId)) {
                selectedWarehouseLineId = null;
              }

              final String? expectedWarehouseId = _cuttingWarehouseIdForEntry(
                selectedEntry,
              );
              final WarehouseLine? selectedLine = availableWarehouseLines
                  .where(
                    (WarehouseLine line) => line.id == selectedWarehouseLineId,
                  )
                  .cast<WarehouseLine?>()
                  .firstWhere(
                    (WarehouseLine? line) => line != null,
                    orElse: () => null,
                  );
              final num? cpiNumber = num.tryParse(cpiController.text.trim());
              final bool canSubmit =
                  !isSubmitting &&
                  expectedWarehouseId != null &&
                  selectedDetails.isNotEmpty &&
                  selectedLine != null &&
                  selectedLine.warehouseId == expectedWarehouseId &&
                  allowedWarehouseLineIds.contains(selectedLine.id) &&
                  cpiNumber != null &&
                  cpiNumber > 0 &&
                  _selectedCuttingDetailsShareFabric(selectedDetails);

              Future<void> submit() async {
                if (!canSubmit) {
                  setModalState(() {
                    inlineError = _startCuttingValidationMessage(
                      selectedDetails: selectedDetails,
                      selectedLine: selectedLine,
                      allowedWarehouseLineIds: allowedWarehouseLineIds,
                      cpiNumberText: cpiController.text,
                      expectedWarehouseId: expectedWarehouseId,
                    );
                  });
                  return;
                }

                if (_isWarehouseLineWorking(selectedLine!.id)) {
                  final bool confirmed = await _confirmWorkingCuttingLineStart();
                  if (!confirmed) {
                    return;
                  }
                }

                setModalState(() {
                  isSubmitting = true;
                  inlineError = null;
                });

                try {
                  final String message = await getIt<StartCuttingDetails>()(
                    productionOrderDetailIds: selectedDetails
                        .map((_StageQueueDetailEntry entry) => entry.line.id)
                        .toList(growable: false),
                    warehouseLineId: selectedLine!.id,
                    stageCode: 'cutting',
                    cpiNumber: cpiNumber!,
                  );
                  if (!context.mounted) {
                    return;
                  }
                  Navigator.of(context).pop(message);
                } catch (error) {
                  final String message = error is StateError
                      ? error.message
                      : 'Unable to start cutting right now.';
                  if (!context.mounted) {
                    return;
                  }
                  setModalState(() {
                    inlineError = message;
                    isSubmitting = false;
                  });
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(message)));
                }
              }

              return AlertDialog(
                scrollable: true,
                title: const Text('Start cutting?'),
                content: SizedBox(
                  width: 560,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const Text(
                          'This will assign the selected PO detail(s) to the chosen cutting line and mark them as cutting. Production items are not generated yet. They are generated later when cutting is completed or partially completed.',
                        ),
                        const SizedBox(height: 18),
                        Autocomplete<_StageQueueDetailEntry>(
                          displayStringForOption:
                              (_StageQueueDetailEntry entry) =>
                                  _poDetailLabel(entry),
                          textEditingController: poDetailController,
                          focusNode: poDetailFocusNode,
                          optionsBuilder: (TextEditingValue textEditingValue) {
                            final String query = textEditingValue.text
                                .trim()
                                .toLowerCase();
                            if (query.isEmpty) {
                              return validQueuedEntries.take(8);
                            }
                            return validQueuedEntries.where((
                              _StageQueueDetailEntry entry,
                            ) {
                              return _poDetailLabel(
                                entry,
                              ).toLowerCase().contains(query);
                            }).take(8);
                          },
                          onSelected: (_StageQueueDetailEntry nextEntry) {
                            setModalState(() {
                              selectedEntry = nextEntry;
                              poDetailController.text =
                                  _poDetailLabel(nextEntry);
                              poDetailController.selection =
                                  TextSelection.collapsed(
                                    offset: poDetailController.text.length,
                                  );
                              final Set<String> nextLineIds =
                                  _cuttingLinesForEntry(nextEntry)
                                      .map((WarehouseLine line) => line.id)
                                      .toSet();
                              if (selectedWarehouseLineId != null &&
                                  !nextLineIds.contains(
                                    selectedWarehouseLineId,
                                  )) {
                                selectedWarehouseLineId = null;
                              }
                              selectedDetailIds
                                ..clear()
                                ..add(nextEntry.line.id);
                              inlineError = null;
                            });
                          },
                          fieldViewBuilder:
                              (
                                BuildContext context,
                                TextEditingController textEditingController,
                                FocusNode focusNode,
                                VoidCallback onFieldSubmitted,
                              ) {
                                return TextFormField(
                                  controller: textEditingController,
                                  focusNode: focusNode,
                                  enabled: !isSubmitting,
                                  onTapOutside: (_) => focusNode.unfocus(),
                                  decoration: InputDecoration(
                                    labelText: 'PO detail',
                                    hintText: 'Search PO detail',
                                    prefixIcon: const Icon(
                                      Icons.search_rounded,
                                    ),
                                    suffixIcon:
                                        textEditingController.text.trim().isEmpty
                                        ? const Icon(
                                            Icons.arrow_drop_down_rounded,
                                          )
                                        : IconButton(
                                            onPressed: () {
                                              textEditingController.clear();
                                              setModalState(() {
                                                inlineError = null;
                                              });
                                            },
                                            icon: const Icon(
                                              Icons.close_rounded,
                                            ),
                                            tooltip: 'Clear PO detail search',
                                          ),
                                  ),
                                  onChanged: (_) {
                                    setModalState(() {
                                      inlineError = null;
                                    });
                                  },
                                  onFieldSubmitted: (_) => onFieldSubmitted(),
                                );
                              },
                          optionsViewBuilder:
                              (
                                BuildContext context,
                                AutocompleteOnSelected<_StageQueueDetailEntry>
                                onSelected,
                                Iterable<_StageQueueDetailEntry> options,
                              ) {
                                final List<_StageQueueDetailEntry> matches =
                                    options.toList(growable: false);
                                return Align(
                                  alignment: Alignment.topLeft,
                                  child: Material(
                                    elevation: 8,
                                    borderRadius: BorderRadius.circular(18),
                                    color: context.shellPanelColor,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 560,
                                        maxHeight: 280,
                                      ),
                                      child: ListView.builder(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        itemCount: matches.length,
                                        itemBuilder: (
                                          BuildContext context,
                                          int index,
                                        ) {
                                          final _StageQueueDetailEntry entry =
                                              matches[index];
                                          return InkWell(
                                            onTap: () => onSelected(entry),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 16,
                                                    vertical: 12,
                                                  ),
                                              child: Text(
                                                _poDetailLabel(entry),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                );
                              },
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          initialValue: selectedWarehouseLineId,
                          decoration: const InputDecoration(
                            labelText: 'Cutting line',
                          ),
                          items: availableWarehouseLines.map((
                            WarehouseLine line,
                          ) {
                            return DropdownMenuItem<String>(
                              value: line.id,
                              child: Text(_cuttingLineDropdownLabel(line)),
                            );
                          }).toList(),
                          onChanged: isSubmitting
                              ? null
                              : (String? value) {
                                  setModalState(() {
                                    selectedWarehouseLineId = value;
                                    inlineError = null;
                                  });
                                },
                        ),
                        if (availableWarehouseLines.isEmpty) ...<Widget>[
                          const SizedBox(height: 8),
                          Text(
                            'No cutting lines are configured for this PO detail warehouse and stage.',
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.theme.colorScheme.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        TextField(
                          controller: cpiController,
                          enabled: !isSubmitting,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'CPI number',
                          ),
                          onChanged: (_) {
                            setModalState(() {
                              inlineError = null;
                            });
                          },
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                'Same-fabric PO details',
                                style: context.theme.textTheme.titleSmall
                                    ?.copyWith(
                                      color: context.shellPrimaryTextColor,
                                    ),
                              ),
                            ),
                            Checkbox(
                              value: filterToSamePo,
                              onChanged: isSubmitting
                                  ? null
                                  : (bool? value) {
                                      setModalState(() {
                                        filterToSamePo = value ?? false;
                                        inlineError = null;
                                      });
                                    },
                            ),
                            const Text('Same PO'),
                          ],
                        ),
                        Text(
                          'Only show details from ${selectedEntry.order.poNumber}.',
                          style: context.theme.textTheme.bodySmall?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...visibleSameFabricEntries.map((
                          _StageQueueDetailEntry entry,
                        ) {
                          return CheckboxListTile(
                            value: selectedDetailIds.contains(entry.line.id),
                            onChanged: isSubmitting
                                ? null
                                : (bool? selected) {
                                    setModalState(() {
                                      if (selected ?? false) {
                                        selectedDetailIds.add(entry.line.id);
                                      } else {
                                        selectedDetailIds.remove(entry.line.id);
                                      }
                                      inlineError = null;
                                    });
                                  },
                            title: Text(_poDetailLabel(entry)),
                            subtitle: Text(_fabricLabelForLine(entry.line)),
                            controlAffinity: ListTileControlAffinity.leading,
                            contentPadding: EdgeInsets.zero,
                          );
                        }),
                        if (visibleSameFabricEntries.isEmpty)
                          Text(
                            'No same-fabric details match the current PO filter.',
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
                      ],
                    ),
                  ),
                ),
                actions: <Widget>[
                  TextButton(
                    onPressed: isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: canSubmit ? submit : null,
                    child: Text(
                      isSubmitting
                          ? 'Starting...'
                          : selectedDetails.length == 1
                          ? 'Start 1 detail'
                          : 'Start ${selectedDetails.length} details',
                    ),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      cpiController.dispose();
      poDetailController.dispose();
      poDetailFocusNode.dispose();
    }
  }

  Future<_StageAssignmentAction?> _showAssignmentPickerDialog() {
    return showDialog<_StageAssignmentAction>(
      context: context,
      builder: (BuildContext context) {
        final TextEditingController searchController = TextEditingController();
        String query = '';

        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            final List<ProductionOrderDetail> availableOrders = _orders.where((
              ProductionOrderDetail order,
            ) {
              return _hasAssignableLinesForStage(order);
            }).toList();

            final List<ProductionOrderDetail> filteredOrders = availableOrders
                .where((ProductionOrderDetail order) {
                  final String normalizedQuery = query.trim().toLowerCase();
                  if (normalizedQuery.isEmpty) {
                    return true;
                  }

                  final bool matchesHeader =
                      order.poNumber.toLowerCase().contains(normalizedQuery) ||
                      order.customerName.toLowerCase().contains(
                        normalizedQuery,
                      ) ||
                      (order.customerReference?.toLowerCase().contains(
                            normalizedQuery,
                          ) ??
                          false);
                  final bool matchesLines = order.lines.any((
                    ProductionOrderLineDetail line,
                  ) {
                    return line.productName.toLowerCase().contains(
                          normalizedQuery,
                        ) ||
                        line.sku.toLowerCase().contains(normalizedQuery) ||
                        line.color.toLowerCase().contains(normalizedQuery) ||
                        line.size.toLowerCase().contains(normalizedQuery);
                  });

                  return matchesHeader || matchesLines;
                })
                .toList();

            return AlertDialog(
              scrollable: true,
              title: Text('Start Work In ${widget.stageLabel}'),
              content: SizedBox(
                width: 720,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      controller: searchController,
                      decoration: InputDecoration(
                        labelText: 'Search production order',
                        hintText: 'Search by PO, customer, product, SKU, color',
                        suffixIcon: searchController.text.isEmpty
                            ? const Icon(Icons.search_rounded)
                            : IconButton(
                                onPressed: () {
                                  searchController.clear();
                                  setModalState(() {
                                    query = '';
                                  });
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                      ),
                      onChanged: (String value) {
                        setModalState(() {
                          query = value;
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 420),
                      child: filteredOrders.isEmpty
                          ? Center(
                              child: Text(
                                'No production orders match this search.',
                                style: context.theme.textTheme.bodyMedium
                                    ?.copyWith(
                                      color: context.shellMutedTextColor,
                                    ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: filteredOrders.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (BuildContext context, int index) {
                                final ProductionOrderDetail order =
                                    filteredOrders[index];
                                return _AssignmentOrderCard(
                                  order: order,
                                  stageLabel: widget.stageLabel,
                                  canAssignWhole: _canAssignWholeOrder(order),
                                  onAssignWhole: () {
                                    Navigator.of(context).pop(
                                      _StageAssignmentAction.wholeOrder(
                                        orderId: order.id,
                                      ),
                                    );
                                  },
                                  onAssignLines: () async {
                                    final NavigatorState navigator =
                                        Navigator.of(context);
                                    final _StageAssignmentAction? action =
                                        await _showLinePickerDialog(order);
                                    if (!mounted || action == null) {
                                      return;
                                    }
                                    navigator.pop(action);
                                  },
                                );
                              },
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
              ],
            );
          },
        );
      },
    );
  }

  Future<_StageAssignmentAction?> _showLinePickerDialog(
    ProductionOrderDetail order,
  ) {
    return showDialog<_StageAssignmentAction>(
      context: context,
      builder: (BuildContext context) {
        final List<ProductionOrderLineDetail> availableLines =
            _eligibleStageLines(order);
        final Set<String> selectedLineIds = <String>{};

        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return AlertDialog(
              scrollable: true,
              title: Text('Select Lines For ${order.poNumber}'),
              content: SizedBox(
                width: 640,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 420),
                  child: availableLines.isEmpty
                      ? Center(
                          child: Text(
                            'This PO has no eligible lines available for ${widget.stageLabel}.',
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellMutedTextColor,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: availableLines.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext context, int index) {
                            final ProductionOrderLineDetail line =
                                availableLines[index];
                            final bool isSelected = selectedLineIds.contains(
                              line.id,
                            );
                            return CheckboxListTile(
                              value: isSelected,
                              onChanged: (bool? value) {
                                setModalState(() {
                                  if (value ?? false) {
                                    selectedLineIds.add(line.id);
                                  } else {
                                    selectedLineIds.remove(line.id);
                                  }
                                });
                              },
                              title: Text(
                                'Line ${line.lineNumber} • ${line.productName}',
                              ),
                              subtitle: Text(
                                '${line.color} / ${line.size} • ${line.sku} • ${line.quantity} ${line.unit}',
                              ),
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                            );
                          },
                        ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: selectedLineIds.isEmpty
                      ? null
                      : () {
                          final bool completesWholeOrder =
                              selectedLineIds.length == availableLines.length &&
                              availableLines.isNotEmpty &&
                              _canAssignWholeOrder(order);

                          if (completesWholeOrder) {
                            Navigator.of(context).pop(
                              _StageAssignmentAction.wholeOrder(
                                orderId: order.id,
                              ),
                            );
                            return;
                          }

                          Navigator.of(context).pop(
                            _StageAssignmentAction.orderLines(
                              orderId: order.id,
                              lineIds: selectedLineIds.toList(),
                            ),
                          );
                        },
                  child: Text(
                    selectedLineIds.length == availableLines.length &&
                            availableLines.isNotEmpty &&
                            _canAssignWholeOrder(order)
                        ? 'Assign Whole PO'
                        : 'Assign Lines',
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
