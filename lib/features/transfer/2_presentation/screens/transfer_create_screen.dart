import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:production_inventory_system/app/config/app_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant_lookup.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_sku_location_snapshot.dart';
import 'package:production_inventory_system/features/inventory/1_domain/services/inventory_enrollment_service.dart';
import 'package:production_inventory_system/features/transfer/0_data/models/transfer_models.dart';
import 'package:production_inventory_system/features/transfer/1_domain/services/transfer_service.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

class TransferCreateScreenProvider extends StatelessWidget {
  const TransferCreateScreenProvider({super.key});

  @override
  Widget build(BuildContext context) => const TransferCreateScreen();
}

class TransferCreateScreen extends StatefulWidget {
  const TransferCreateScreen({super.key});

  @override
  State<TransferCreateScreen> createState() => _TransferCreateScreenState();
}

class _TransferCreateScreenState extends State<TransferCreateScreen> {
  final TextEditingController _notesController = TextEditingController();
  final AppSessionController _sessionController = getIt<AppSessionController>();
  final Map<String, _DraftTransferLine> _draftLinesByVariantId =
      <String, _DraftTransferLine>{};

  List<WarehouseSummary> _warehouses = <WarehouseSummary>[];
  List<InventoryProductVariantLookup> _variantOptions =
      <InventoryProductVariantLookup>[];
  List<TransferSourceItem> _sourceItems = <TransferSourceItem>[];
  InventorySkuLocationSnapshot _locationSnapshot =
      const InventorySkuLocationSnapshot(
        variants: <InventorySkuLocationVariantSummary>[],
        totalFinishedUnits: 0,
        openUnits: 0,
        bulkUnits: 0,
        pickUnits: 0,
      );
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;
  String? _sourceWarehouseId;
  String? _destinationWarehouseId;
  String? _selectedVariantId;

  @override
  void initState() {
    super.initState();
    _loadReferenceData();
  }

  @override
  void dispose() {
    _notesController.dispose();
    for (final _DraftTransferLine line in _draftLinesByVariantId.values) {
      line.dispose();
    }
    super.dispose();
  }

  Future<void> _loadReferenceData() async {
    final String? selectedWarehouseId = _sessionController.selectedWarehouse?.id;
    if (selectedWarehouseId == null) {
      setState(() {
        _error = 'Select a warehouse first before creating a transfer.';
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final TransferService service = getIt<TransferService>();
      final InventoryEnrollmentService inventoryService =
          getIt<InventoryEnrollmentService>();
      final List<WarehouseSummary> warehouses = await service.fetchWarehouses();
      final String resolvedSourceWarehouseId = _sourceWarehouseId ??
          (warehouses.any((WarehouseSummary warehouse) {
                return warehouse.id == selectedWarehouseId;
              })
              ? selectedWarehouseId
              : warehouses.first.id);
      final List<TransferSourceItem> sourceItems = await service
          .fetchTransferSourceItems(warehouseId: resolvedSourceWarehouseId);
      final List<InventoryProductVariantLookup> variantOptions =
          await inventoryService.fetchGlobalProductVariants();
      final InventorySkuLocationSnapshot locationSnapshot =
          await inventoryService.fetchSkuLocationSnapshot(
            warehouseId: resolvedSourceWarehouseId,
          );
      final List<WarehouseSummary> destinationCandidates = warehouses
          .where((WarehouseSummary warehouse) {
            return warehouse.id != resolvedSourceWarehouseId;
          })
          .toList(growable: false);
      final String? resolvedDestinationWarehouseId =
          destinationCandidates.any((WarehouseSummary warehouse) {
                return warehouse.id == _destinationWarehouseId;
              })
          ? _destinationWarehouseId
          : destinationCandidates.isEmpty
          ? null
          : destinationCandidates.first.id;

      if (!mounted) {
        return;
      }
      setState(() {
        _warehouses = warehouses;
        _sourceWarehouseId = resolvedSourceWarehouseId;
        _destinationWarehouseId = resolvedDestinationWarehouseId;
        _variantOptions = variantOptions;
        _sourceItems = sourceItems;
        _locationSnapshot = locationSnapshot;
        if (_selectedVariantId != null &&
            !_variantOptions.any(
              (InventoryProductVariantLookup variant) =>
                  variant.id == _selectedVariantId,
            )) {
          _selectedVariantId = null;
        }
        _isLoading = false;
      });
      _syncDraftAvailability(sourceItems);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = '$error'.replaceFirst('Bad state: ', '');
        _isLoading = false;
      });
    }
  }

  void _syncDraftAvailability(List<TransferSourceItem> latestItems) {
    final Map<String, TransferSourceItem> latestByVariantId =
        <String, TransferSourceItem>{
          for (final TransferSourceItem item in latestItems)
            item.productVariantId: item,
        };
    for (final MapEntry<String, _DraftTransferLine> entry
        in _draftLinesByVariantId.entries) {
      final TransferSourceItem? latest = latestByVariantId[entry.key];
      if (latest == null) {
        continue;
      }
      entry.value.syncSourceItem(latest);
    }
  }

  WarehouseSummary? _warehouseById(String? warehouseId) {
    if (warehouseId == null) {
      return null;
    }
    for (final WarehouseSummary warehouse in _warehouses) {
      if (warehouse.id == warehouseId) {
        return warehouse;
      }
    }
    return null;
  }

  void _addLine(
    TransferSourceItem item,
    InventorySkuLocationEntry sourceLocation,
  ) {
    final _DraftTransferLine? existing = _draftLinesByVariantId[item.productVariantId];
    if (existing != null) {
      if (existing.isBulkSource) {
        existing.quantityController.text = existing.sourceLocation.quantity
            .toString();
        setState(() {});
        return;
      }
      final int currentQty = existing.requestedQuantity;
      final int nextQty = currentQty >= item.availableToTransfer
          ? item.availableToTransfer
          : currentQty + 1;
      existing.quantityController.text = nextQty.toString();
      setState(() {});
      return;
    }

    setState(() {
      _draftLinesByVariantId[item.productVariantId] = _DraftTransferLine(
        item: item,
        sourceLocation: sourceLocation,
      );
    });
  }

  void _removeLine(String productVariantId) {
    final _DraftTransferLine? removed = _draftLinesByVariantId.remove(
      productVariantId,
    );
    removed?.dispose();
    setState(() {});
  }

  int get _draftLineCount => _draftLinesByVariantId.length;

  TransferSourceItem? get _selectedSourceItem {
    final String? selectedVariantId = _selectedVariantId;
    if (selectedVariantId == null) {
      return null;
    }
    for (final TransferSourceItem item in _sourceItems) {
      if (item.productVariantId == selectedVariantId) {
        return item;
      }
    }
    return null;
  }

  InventorySkuLocationVariantSummary? get _selectedLocationSummary {
    final String? selectedVariantId = _selectedVariantId;
    if (selectedVariantId == null) {
      return null;
    }
    for (final InventorySkuLocationVariantSummary summary
        in _locationSnapshot.variants) {
      if (summary.variant.id == selectedVariantId) {
        return summary;
      }
    }
    return null;
  }

  bool get _canSave {
    if (_isSaving ||
        _sourceWarehouseId == null ||
        _destinationWarehouseId == null ||
        _sourceWarehouseId == _destinationWarehouseId ||
        _draftLinesByVariantId.isEmpty) {
      return false;
    }

    return _draftLinesByVariantId.values.every((_DraftTransferLine line) {
      final int quantity = line.requestedQuantity;
      return quantity > 0 && quantity <= line.item.availableToTransfer;
    });
  }

  Future<void> _saveTransfer() async {
    if (!_canSave) {
      return;
    }

    final String? sourceWarehouseId = _sourceWarehouseId;
    final String? destinationWarehouseId = _destinationWarehouseId;
    if (sourceWarehouseId == null || destinationWarehouseId == null) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final List<TransferRequestItem> items = _draftLinesByVariantId.values
          .map(
            (_DraftTransferLine line) => TransferRequestItem(
              id: '',
              productVariantId: line.item.productVariantId,
              sku: line.item.sku,
              itemName: line.item.itemName,
              uom: line.item.uom,
              qtyRequested: line.requestedQuantity,
              qtyApproved: 0,
              qtyDispatched: 0,
              qtyReceived: 0,
              onHandInBulkAndPick: line.item.onHandInBulkAndPick,
              reservedForTransfer: line.item.reservedForTransfer,
            ),
          )
          .toList(growable: false);

      final String transferId = await getIt<TransferService>().saveTransfer(
        fromWarehouseId: sourceWarehouseId,
        toWarehouseId: destinationWarehouseId,
        transferId: null,
        notes: _notesController.text.trim(),
        items: items,
      );
      if (!mounted) {
        return;
      }
      context.go('${AppRoutePaths.inventoryTransfers}/$transferId');
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
      setState(() {
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = MediaQuery.sizeOf(context).width >= 1100;
    final WarehouseSummary? sourceWarehouse = _warehouseById(_sourceWarehouseId);
    final WarehouseSummary? destinationWarehouse =
        _warehouseById(_destinationWarehouseId);

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadReferenceData,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'New Transfer',
                      style: context.theme.textTheme.headlineSmall?.copyWith(
                        color: context.shellPrimaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Build a transfer request from source stock that is already available in bulk and pick.',
                      style: context.theme.textTheme.bodyMedium?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              TextButton(
                onPressed: () => context.go(AppRoutePaths.inventoryTransfers),
                child: const Text('Back'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (isDesktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: _SourceWarehousePanel(
                    warehouses: _warehouses,
                    selectedWarehouseId: _sourceWarehouseId,
                    variantOptions: _variantOptions,
                    selectedVariantId: _selectedVariantId,
                    selectedSourceItem: _selectedSourceItem,
                    selectedLocationSummary: _selectedLocationSummary,
                    onSourceChanged: (String? value) {
                      if (value == null) {
                        return;
                      }
                      setState(() {
                        _sourceWarehouseId = value;
                        _selectedVariantId = null;
                        if (_destinationWarehouseId == value) {
                          _destinationWarehouseId = _warehouses
                              .where((WarehouseSummary warehouse) {
                                return warehouse.id != value;
                              })
                              .map((WarehouseSummary warehouse) => warehouse.id)
                              .cast<String?>()
                              .firstWhere(
                                (String? item) => item != null,
                                orElse: () => null,
                              );
                        }
                      });
                      _loadReferenceData();
                    },
                    onVariantSelected: (String? value) {
                      setState(() {
                        _selectedVariantId = value;
                      });
                    },
                    onAddLine: _addLine,
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: _DestinationWarehousePanel(
                    warehouses: _warehouses,
                    sourceWarehouseId: _sourceWarehouseId,
                    selectedWarehouseId: _destinationWarehouseId,
                    selectedWarehouse: destinationWarehouse,
                    lineCount: _draftLineCount,
                    notesController: _notesController,
                    onDestinationChanged: (String? value) {
                      setState(() {
                        _destinationWarehouseId = value;
                      });
                    },
                  ),
                ),
              ],
            )
          else
            Column(
              children: <Widget>[
                _SourceWarehousePanel(
                  warehouses: _warehouses,
                  selectedWarehouseId: _sourceWarehouseId,
                  variantOptions: _variantOptions,
                  selectedVariantId: _selectedVariantId,
                  selectedSourceItem: _selectedSourceItem,
                  selectedLocationSummary: _selectedLocationSummary,
                  onSourceChanged: (String? value) {
                    if (value == null) {
                      return;
                    }
                    setState(() {
                      _sourceWarehouseId = value;
                      _selectedVariantId = null;
                      if (_destinationWarehouseId == value) {
                        _destinationWarehouseId = _warehouses
                            .where((WarehouseSummary warehouse) {
                              return warehouse.id != value;
                            })
                            .map((WarehouseSummary warehouse) => warehouse.id)
                            .cast<String?>()
                            .firstWhere(
                              (String? item) => item != null,
                              orElse: () => null,
                            );
                      }
                    });
                    _loadReferenceData();
                  },
                  onVariantSelected: (String? value) {
                    setState(() {
                      _selectedVariantId = value;
                    });
                  },
                  onAddLine: _addLine,
                ),
                const SizedBox(height: 20),
                _DestinationWarehousePanel(
                  warehouses: _warehouses,
                  sourceWarehouseId: _sourceWarehouseId,
                  selectedWarehouseId: _destinationWarehouseId,
                  selectedWarehouse: destinationWarehouse,
                  lineCount: _draftLineCount,
                  notesController: _notesController,
                  onDestinationChanged: (String? value) {
                    setState(() {
                      _destinationWarehouseId = value;
                    });
                  },
                ),
              ],
            ),
          const SizedBox(height: 20),
          _SelectedTransferLinesPanel(
            sourceWarehouse: sourceWarehouse,
            lines: _draftLinesByVariantId.values.toList(growable: false),
            onRemoveLine: _removeLine,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _canSave ? _saveTransfer : null,
              icon: const Icon(Icons.save_rounded),
              label: Text(_isSaving ? 'Saving...' : 'Create Transfer'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceWarehousePanel extends StatelessWidget {
  const _SourceWarehousePanel({
    required this.warehouses,
    required this.selectedWarehouseId,
    required this.variantOptions,
    required this.selectedVariantId,
    required this.selectedSourceItem,
    required this.selectedLocationSummary,
    required this.onSourceChanged,
    required this.onVariantSelected,
    required this.onAddLine,
  });

  final List<WarehouseSummary> warehouses;
  final String? selectedWarehouseId;
  final List<InventoryProductVariantLookup> variantOptions;
  final String? selectedVariantId;
  final TransferSourceItem? selectedSourceItem;
  final InventorySkuLocationVariantSummary? selectedLocationSummary;
  final ValueChanged<String?> onSourceChanged;
  final ValueChanged<String?> onVariantSelected;
  final void Function(
    TransferSourceItem item,
    InventorySkuLocationEntry sourceLocation,
  ) onAddLine;

  @override
  Widget build(BuildContext context) {
    return _TransferPanel(
      title: 'Giving Warehouse (Source)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DropdownButtonFormField<String>(
            initialValue: selectedWarehouseId,
            decoration: const InputDecoration(labelText: 'Source warehouse'),
            items: warehouses
                .map(
                  (WarehouseSummary warehouse) => DropdownMenuItem<String>(
                    value: warehouse.id,
                    child: Text(warehouse.name),
                  ),
                )
                .toList(growable: false),
            onChanged: onSourceChanged,
          ),
          const SizedBox(height: 16),
          _TransferVariantAutocomplete(
            variantOptions: variantOptions,
            selectedVariantId: selectedVariantId,
            labelText: 'Search source SKU',
            hintText: 'Search local product variant',
            onSelected: onVariantSelected,
          ),
          const SizedBox(height: 16),
          if (selectedVariantId == null)
            _SourcePlaceholderCard(
              message:
                  'Select a local product variant to show its open, pick, and bulk slots.',
            )
          else if (selectedLocationSummary == null)
            _SourcePlaceholderCard(
              message:
                  'This variant has no local open, pick, or bulk slot in the selected warehouse yet.',
            )
          else
            _SelectedSourceVariantCard(
              summary: selectedLocationSummary!,
              transferItem: selectedSourceItem,
              onAddLine: selectedSourceItem == null
                  ? null
                  : (InventorySkuLocationEntry sourceLocation) =>
                        onAddLine(selectedSourceItem!, sourceLocation),
            ),
        ],
      ),
    );
  }
}

class _DestinationWarehousePanel extends StatelessWidget {
  const _DestinationWarehousePanel({
    required this.warehouses,
    required this.sourceWarehouseId,
    required this.selectedWarehouseId,
    required this.selectedWarehouse,
    required this.lineCount,
    required this.notesController,
    required this.onDestinationChanged,
  });

  final List<WarehouseSummary> warehouses;
  final String? sourceWarehouseId;
  final String? selectedWarehouseId;
  final WarehouseSummary? selectedWarehouse;
  final int lineCount;
  final TextEditingController notesController;
  final ValueChanged<String?> onDestinationChanged;

  @override
  Widget build(BuildContext context) {
    final List<WarehouseSummary> destinationWarehouses = warehouses
        .where((WarehouseSummary warehouse) => warehouse.id != sourceWarehouseId)
        .toList(growable: false);

    return _TransferPanel(
      title: 'Receiving Warehouse (Destination)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DropdownButtonFormField<String>(
            initialValue: selectedWarehouseId,
            decoration: const InputDecoration(
              labelText: 'Destination warehouse',
            ),
            items: destinationWarehouses
                .map(
                  (WarehouseSummary warehouse) => DropdownMenuItem<String>(
                    value: warehouse.id,
                    child: Text(warehouse.name),
                  ),
                )
                .toList(growable: false),
            onChanged: onDestinationChanged,
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: _InfoCard(
                  label: 'Warehouse',
                  value: selectedWarehouse?.name ?? 'Select destination',
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _InfoCard(
                  label: 'Pending inbound',
                  value: '$lineCount line${lineCount == 1 ? '' : 's'}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: context.shellBorderColor,
                style: BorderStyle.solid,
              ),
            ),
            child: Text(
              'Destination stock projection appears after transfer items are committed.',
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: notesController,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Notes (optional)',
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectedTransferLinesPanel extends StatelessWidget {
  const _SelectedTransferLinesPanel({
    required this.sourceWarehouse,
    required this.lines,
    required this.onRemoveLine,
    required this.onChanged,
  });

  final WarehouseSummary? sourceWarehouse;
  final List<_DraftTransferLine> lines;
  final ValueChanged<String> onRemoveLine;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return _TransferPanel(
      title: 'Transfer Lines',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            sourceWarehouse == null
                ? 'Add source items to prepare this transfer.'
                : 'Review the quantities that will move out of ${sourceWarehouse!.name}.',
            style: context.theme.textTheme.bodyMedium?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 16),
          if (lines.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: context.shellPanelMutedColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.shellBorderColor),
              ),
              child: Text(
                'No transfer lines added yet.',
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellMutedTextColor,
                ),
              ),
            )
          else
            ...lines.map(
              (_DraftTransferLine line) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.shellPanelMutedColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: context.shellBorderColor),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        flex: 4,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              line.item.sku,
                              style: context.theme.textTheme.titleSmall?.copyWith(
                                color: context.shellPrimaryTextColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              line.item.itemName,
                              style: context.theme.textTheme.bodyMedium?.copyWith(
                                color: context.shellMutedTextColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_zoneLabel(line.sourceLocation.zoneType)} • ${line.sourceLocation.binCode} • ${line.sourceLocation.cellLabel}${line.sourceLocation.entryCode == null ? '' : ' • ${line.sourceLocation.entryCode}'}',
                              style: context.theme.textTheme.bodySmall?.copyWith(
                                color: context.shellMutedTextColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Available ${line.item.availableToTransfer}',
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 120,
                        child: TextField(
                          controller: line.quantityController,
                          keyboardType: line.isBulkSource
                              ? TextInputType.none
                              : TextInputType.number,
                          readOnly: line.isBulkSource,
                          decoration: const InputDecoration(
                            labelText: 'Qty',
                            isDense: true,
                          ),
                          onChanged: (_) => onChanged(),
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        tooltip: 'Remove line',
                        onPressed: () => onRemoveLine(line.item.productVariantId),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TransferPanel extends StatelessWidget {
  const _TransferPanel({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: context.theme.textTheme.headlineSmall?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _TransferVariantAutocomplete extends StatefulWidget {
  const _TransferVariantAutocomplete({
    required this.variantOptions,
    required this.selectedVariantId,
    required this.labelText,
    required this.onSelected,
    this.hintText,
  });

  final List<InventoryProductVariantLookup> variantOptions;
  final String? selectedVariantId;
  final String labelText;
  final String? hintText;
  final ValueChanged<String?> onSelected;

  @override
  State<_TransferVariantAutocomplete> createState() =>
      _TransferVariantAutocompleteState();
}

class _TransferVariantAutocompleteState
    extends State<_TransferVariantAutocomplete> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: _labelFor(widget.selectedVariantId) ?? '',
    );
  }

  @override
  void didUpdateWidget(covariant _TransferVariantAutocomplete oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String nextText = _labelFor(widget.selectedVariantId) ?? '';
    if (_controller.text != nextText) {
      _controller.text = nextText;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? _labelFor(String? variantId) {
    if (variantId == null) {
      return null;
    }

    for (final InventoryProductVariantLookup variant in widget.variantOptions) {
      if (variant.id == variantId) {
        return variant.displayLabel;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Autocomplete<InventoryProductVariantLookup>(
      initialValue: TextEditingValue(text: _controller.text),
      displayStringForOption:
          (InventoryProductVariantLookup option) => option.displayLabel,
      optionsBuilder: (TextEditingValue textEditingValue) {
        final String query = textEditingValue.text.trim().toLowerCase();
        if (query.isEmpty) {
          return widget.variantOptions;
        }

        return widget.variantOptions.where((
          InventoryProductVariantLookup option,
        ) {
          return option.searchIndex.contains(query);
        });
      },
      onSelected: (InventoryProductVariantLookup option) {
        _controller.text = option.displayLabel;
        widget.onSelected(option.id);
        setState(() {});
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
              decoration: InputDecoration(
                labelText: widget.labelText,
                hintText: widget.hintText,
                suffixIcon: (_controller.text.isEmpty &&
                        widget.selectedVariantId == null)
                    ? null
                    : IconButton(
                        tooltip: 'Clear variant',
                        onPressed: () {
                          textEditingController.clear();
                          _controller.clear();
                          widget.onSelected(null);
                          setState(() {});
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
              onFieldSubmitted: (_) => onFieldSubmitted(),
              onChanged: (String value) {
                final String selectedLabel =
                    _labelFor(widget.selectedVariantId) ?? '';
                if (widget.selectedVariantId != null &&
                    value.trim() != selectedLabel) {
                  widget.onSelected(null);
                }
                _controller.text = value;
                setState(() {});
              },
            );
          },
      optionsViewBuilder:
          (
            BuildContext context,
            AutocompleteOnSelected<InventoryProductVariantLookup> onSelected,
            Iterable<InventoryProductVariantLookup> options,
          ) {
            final List<InventoryProductVariantLookup> matches =
                options.take(20).toList(growable: false);
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                color: context.shellPanelColor,
                elevation: 6,
                borderRadius: BorderRadius.circular(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: SizedBox(
                    width: MediaQuery.sizeOf(context).width - 32,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shrinkWrap: true,
                      itemCount: matches.length,
                      separatorBuilder:
                          (BuildContext context, int index) =>
                              Divider(height: 1, color: context.shellBorderColor),
                      itemBuilder: (BuildContext context, int index) {
                        final InventoryProductVariantLookup option =
                            matches[index];
                        return ListTile(
                          dense: true,
                          title: Text(option.displayLabel),
                          subtitle: Text(
                            '${option.quantityOnHand} on hand',
                            style: context.theme.textTheme.bodySmall?.copyWith(
                              color: context.shellMutedTextColor,
                            ),
                          ),
                          onTap: () => onSelected(option),
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
    );
  }
}

class _SourcePlaceholderCard extends StatelessWidget {
  const _SourcePlaceholderCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Text(
        message,
        style: context.theme.textTheme.bodyMedium?.copyWith(
          color: context.shellMutedTextColor,
        ),
      ),
    );
  }
}

class _SelectedSourceVariantCard extends StatelessWidget {
  const _SelectedSourceVariantCard({
    required this.summary,
    required this.transferItem,
    required this.onAddLine,
  });

  final InventorySkuLocationVariantSummary summary;
  final TransferSourceItem? transferItem;
  final ValueChanged<InventorySkuLocationEntry>? onAddLine;

  @override
  Widget build(BuildContext context) {
    return _SourceLocationRows(
      locations: summary.locations,
      onAddLine: onAddLine,
    );
  }
}

class _SourceLocationRows extends StatelessWidget {
  const _SourceLocationRows({
    required this.locations,
    required this.onAddLine,
  });

  final List<InventorySkuLocationEntry> locations;
  final ValueChanged<InventorySkuLocationEntry>? onAddLine;

  @override
  Widget build(BuildContext context) {
    if (locations.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.shellPanelMutedColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.shellBorderColor),
        ),
        child: Text(
          'No local slot rows found for this variant.',
          style: context.theme.textTheme.bodyMedium?.copyWith(
            color: context.shellMutedTextColor,
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: <Widget>[
                const Expanded(flex: 2, child: Text('Zone')),
                const Expanded(flex: 2, child: Text('Bin')),
                const Expanded(flex: 2, child: Text('Slot')),
                const Expanded(flex: 3, child: Text('Entry')),
                const Expanded(flex: 1, child: Text('Qty')),
                const SizedBox(width: 88),
              ],
            ),
          ),
          const Divider(height: 1),
          ...locations.asMap().entries.map(
            (MapEntry<int, InventorySkuLocationEntry> row) => Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        flex: 2,
                        child: Text(_zoneLabel(row.value.zoneType)),
                      ),
                      Expanded(flex: 2, child: Text(row.value.binCode)),
                      Expanded(flex: 2, child: Text(row.value.cellLabel)),
                      Expanded(
                        flex: 3,
                        child: Text(
                          row.value.entryCode?.trim().isNotEmpty == true
                              ? row.value.entryCode!
                              : row.value.zoneName,
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                      ),
                      Expanded(flex: 1, child: Text('${row.value.quantity}')),
                      SizedBox(
                        width: 88,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton(
                            onPressed: onAddLine == null
                                ? null
                                : () => onAddLine!(row.value),
                            child: const Text('Add'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (row.key != locations.length - 1) const Divider(height: 1),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _zoneLabel(dynamic zoneType) {
    final String value = '$zoneType';
    if (value.contains('openBin')) {
      return 'Open';
    }
    if (value.contains('pickZone')) {
      return 'Pick';
    }
    if (value.contains('bulkZone')) {
      return 'Bulk';
    }
    return value;
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: context.theme.textTheme.bodyMedium?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: context.theme.textTheme.titleMedium?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _DraftTransferLine {
  _DraftTransferLine({
    required this.item,
    required this.sourceLocation,
  }) : quantityController = TextEditingController(
         text: _zoneLabel(sourceLocation.zoneType) == 'Bulk'
             ? sourceLocation.quantity.toString()
             : '1',
       );

  TransferSourceItem item;
  final InventorySkuLocationEntry sourceLocation;
  final TextEditingController quantityController;

  bool get isBulkSource => _zoneLabel(sourceLocation.zoneType) == 'Bulk';

  int get requestedQuantity => int.tryParse(quantityController.text.trim()) ?? 0;

  void syncSourceItem(TransferSourceItem nextItem) {
    item = nextItem;
    if (isBulkSource) {
      quantityController.text = sourceLocation.quantity.toString();
      return;
    }
    final int quantity = requestedQuantity;
    if (quantity > nextItem.availableToTransfer) {
      quantityController.text = nextItem.availableToTransfer.toString();
    }
  }

  void dispose() {
    quantityController.dispose();
  }
}

String _zoneLabel(dynamic zoneType) {
  final String value = '$zoneType';
  if (value.contains('openBin')) {
    return 'Open';
  }
  if (value.contains('pickZone')) {
    return 'Pick';
  }
  if (value.contains('bulkZone')) {
    return 'Bulk';
  }
  return value;
}
