import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_colors.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/app/widgets/branded_loading_indicator.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart'
    show WarehouseLine;
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_cutting_job.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_item_stage_summary.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_order_detail.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_packing_temp_bin.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_stage_queue_item.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_stage_rejection_panel.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_unit_item.dart';
import 'package:production_inventory_system/features/production/0_data/models/warehouse_line_record.dart';
import 'package:production_inventory_system/features/production/1_domain/helpers/production_stage_assignment_helpers.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_order_service.dart';
import 'package:production_inventory_system/features/warehouse/1_domain/services/warehouse_dashboard_service.dart';
import 'package:production_inventory_system/features/warehouse/1_domain/services/warehouse_storage_service.dart';
import 'package:production_inventory_system/features/production/1_domain/use_cases/start_cutting_details.dart';
import 'package:production_inventory_system/features/production/2_presentation/bloc/production_stage_workspace_bloc.dart';
import 'package:production_inventory_system/features/production/2_presentation/bloc/production_stage_workspace_event.dart';
import 'package:production_inventory_system/features/production/2_presentation/bloc/production_stage_workspace_state.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_production_stage_option.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_storage_zone.dart';

part 'stage_workspace/stage_workspace_stage_flow_dialogs.dart';
part 'stage_workspace/stage_workspace_queue_logic.dart';
part 'stage_workspace/stage_workspace_priority_and_cutting.dart';
part 'stage_workspace/stage_workspace_row_actions.dart';
part 'stage_workspace/stage_workspace_item_actions.dart';
part 'stage_workspace/stage_workspace_models.dart';
part 'stage_workspace/components/stage_workspace_header_components.dart';
part 'stage_workspace/components/stage_workspace_queue_components.dart';
part 'stage_workspace/components/stage_workspace_cutting_components.dart';
part 'stage_workspace/components/stage_workspace_item_components.dart';
part 'stage_workspace/components/stage_workspace_misc_components.dart';

class ProductionStageWorkspaceScreen extends StatefulWidget {
  const ProductionStageWorkspaceScreen({required this.stageLabel, super.key});

  final String stageLabel;

  @override
  State<ProductionStageWorkspaceScreen> createState() =>
      _ProductionStageWorkspaceScreenState();
}

class _ProductionStageWorkspaceScreenState
    extends State<ProductionStageWorkspaceScreen> {
  List<ProductionOrderDetail> _orders = <ProductionOrderDetail>[];
  Map<String, List<ProductionUnitItem>> _itemsByDetailId =
      <String, List<ProductionUnitItem>>{};
  Map<String, ProductionItemStageSummary> _stageSummariesByDetailId =
      <String, ProductionItemStageSummary>{};
  final Map<String, Future<List<ProductionUnitItem>>> _detailItemsLoadFutures =
      <String, Future<List<ProductionUnitItem>>>{};
  List<WarehouseLine> _warehouseLines = <WarehouseLine>[];
  List<WarehouseLineRecord> _warehouseLineRecords = <WarehouseLineRecord>[];
  Map<String, ProductionStageQueueItem> _stageQueueItemByDetailId =
      <String, ProductionStageQueueItem>{};
  List<ProductionCuttingJob> _cuttingJobs = <ProductionCuttingJob>[];
  List<ProductionPackingTempBinItemRecord> _packingTempBinItems =
      <ProductionPackingTempBinItemRecord>[];
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isLoadingCuttingJobs = false;
  bool _isLoadingPackingTempBins = false;
  bool _isProcessingOverlayVisible = false;
  OverlayEntry? _processingOverlayEntry;
  String? _cuttingJobsError;
  String? _packingTempBinError;
  String? _loadError;
  String? _lastWarehouseId;
  String? _selectedDetailLineId;
  String? _selectedIssueItemId;
  String _searchQuery = '';
  String? _selectedPoNumber;
  _QueueTableTab _queueTableTab = _QueueTableTab.queue;
  bool _canUpdateProductionOrders = false;
  int? _lastProductionRefreshToken;

  Map<String, List<ProductionUnitItem>> _cloneItemsByDetailId(
    Map<String, List<ProductionUnitItem>> source,
  ) {
    return source.map(
      (String detailId, List<ProductionUnitItem> items) =>
          MapEntry(detailId, List<ProductionUnitItem>.from(items)),
    );
  }

  @override
  void dispose() {
    _hideProcessingOverlay();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final AppSessionController session = AppSessionScope.of(context);
    final String? warehouseId = session.selectedWarehouse?.id;
    final int refreshToken = session.productionRefreshToken;
    if (_lastWarehouseId != warehouseId) {
      _lastWarehouseId = warehouseId;
      _lastProductionRefreshToken = refreshToken;
      _loadStageBoard();
      return;
    }

    if (_lastProductionRefreshToken != refreshToken) {
      _lastProductionRefreshToken = refreshToken;
      _loadStageBoard();
    }
  }

  void _loadStageBoard() {
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;

    if (warehouseId == null) {
      setState(() {
        _orders = <ProductionOrderDetail>[];
        _warehouseLines = <WarehouseLine>[];
        _warehouseLineRecords = <WarehouseLineRecord>[];
        _stageSummariesByDetailId = <String, ProductionItemStageSummary>{};
        _stageQueueItemByDetailId = <String, ProductionStageQueueItem>{};
        _cuttingJobs = <ProductionCuttingJob>[];
        _packingTempBinItems = <ProductionPackingTempBinItemRecord>[];
        _canUpdateProductionOrders = false;
        _cuttingJobsError = null;
        _packingTempBinError = null;
        _isLoadingPackingTempBins = false;
        _isLoading = false;
        _loadError = 'Select a warehouse first to manage production stages.';
      });
      return;
    }

    context.read<ProductionStageWorkspaceBloc>().add(
      ProductionStageWorkspaceEvent.load(
        warehouseId: warehouseId,
        stage: widget.stageLabel,
      ),
    );
    _loadCuttingJobs();
    _loadPackingTempBinItems(warehouseId);
  }

  Future<void> _loadCuttingJobs() async {
    if (widget.stageLabel != 'Cutting') {
      return;
    }

    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null) {
      return;
    }

    setState(() {
      _isLoadingCuttingJobs = true;
      _cuttingJobsError = null;
    });

    try {
      final List<ProductionCuttingJob> jobs =
          await getIt<ProductionOrderService>().fetchCuttingJobs(
            warehouseId: warehouseId,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _cuttingJobs = jobs;
        _isLoadingCuttingJobs = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _cuttingJobs = <ProductionCuttingJob>[];
        _cuttingJobsError = error is StateError
            ? error.message
            : 'Cutting job history is not available.';
        _isLoadingCuttingJobs = false;
      });
    }
  }

  Future<void> _loadPackingTempBinItems(String warehouseId) async {
    if (widget.stageLabel != 'Packing') {
      if (mounted) {
        setState(() {
          _packingTempBinItems = <ProductionPackingTempBinItemRecord>[];
          _packingTempBinError = null;
          _isLoadingPackingTempBins = false;
        });
      }
      return;
    }

    setState(() {
      _isLoadingPackingTempBins = true;
      _packingTempBinError = null;
    });

    try {
      final List<ProductionPackingTempBinItemRecord> items =
          await getIt<ProductionOrderService>().getPackingTempBinItems(
            warehouseId: warehouseId,
          );
      if (!mounted || _lastWarehouseId != warehouseId) {
        return;
      }
      setState(() {
        _packingTempBinItems = items;
        _isLoadingPackingTempBins = false;
      });
    } catch (error) {
      if (!mounted || _lastWarehouseId != warehouseId) {
        return;
      }
      setState(() {
        _packingTempBinItems = <ProductionPackingTempBinItemRecord>[];
        _packingTempBinError = error is StateError
            ? error.message
            : 'Packing temp-bin items are not available right now.';
        _isLoadingPackingTempBins = false;
      });
    }
  }

  void _logIdleStageLines() {
    if (_warehouseLineRecords.isEmpty) {
      return;
    }

    final String currentStage = _normalizeStageValue(widget.stageLabel);
    final List<WarehouseLineRecord> idleStageLines = _warehouseLineRecords
        .where((WarehouseLineRecord line) {
          final String lineStage = _normalizeStageValue(
            line.stageCode ?? line.stageName ?? '',
          );
          return lineStage == currentStage && !_isWarehouseLineWorking(line.id);
        })
        .toList(growable: false);

    debugPrint(
      '[ProductionStageWorkspaceScreen] stage=${widget.stageLabel} idle_lines=${idleStageLines.isEmpty ? 'none' : idleStageLines.map((WarehouseLineRecord line) => line.name).join(', ')}',
    );
  }

  // ignore: unused_element
  Future<void> _openAssignmentPicker() async {
    if (!_canUpdateProductionOrders) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You do not have permission to assign production orders.',
          ),
        ),
      );
      return;
    }

    final _StageAssignmentAction? action = await _showAssignmentPickerDialog();
    if (action == null || !mounted) {
      return;
    }

    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null) {
      return;
    }

    context.read<ProductionStageWorkspaceBloc>().add(
      action.kind == _StageAssignmentKind.wholeOrder
          ? ProductionStageWorkspaceEvent.assignOrder(
              warehouseId: warehouseId,
              stage: widget.stageLabel,
              orderId: action.orderId,
            )
          : ProductionStageWorkspaceEvent.assignOrderLines(
              warehouseId: warehouseId,
              stage: widget.stageLabel,
              orderId: action.orderId,
              lineIds: action.lineIds,
            ),
    );
  }

  Future<void> _markWholeOrderDone(ProductionOrderDetail order) async {
    final bool confirmed = await _confirmStageAction(
      title: 'Mark whole PO done?',
      message:
          'This will complete the ${widget.stageLabel} stage for ${order.poNumber}.',
      confirmLabel: 'Mark done',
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
      ProductionStageWorkspaceEvent.completeOrder(
        warehouseId: warehouseId,
        stage: widget.stageLabel,
        orderId: order.id,
      ),
    );
  }

  Future<void> _markLineDone({
    required String orderId,
    required ProductionOrderLineDetail line,
    List<ProductionUnitItem> selectedItems = const <ProductionUnitItem>[],
    List<ProductionUnitItem>? availableItemsOverride,
    String? queueTypeOverride,
  }) async {
    final String queueType =
        queueTypeOverride ?? _queueTypeForTab(_queueTableTab);
    final List<ProductionUnitItem> availableItems =
        availableItemsOverride ??
        (queueType == 'redo'
            ? _redoItemsForLine(line.id)
            : _queueItemsForLine(line.id));
    final _StageDoneRequest? request = await _showStageDoneDialog(
      line: line,
      availableItems: availableItems,
      selectedItems: selectedItems,
      queueType: queueType,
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
      ProductionStageWorkspaceEvent.completeLine(
        warehouseId: warehouseId,
        stage: widget.stageLabel,
        orderId: orderId,
        lineId: line.id,
        completedQuantity: request.completedQuantity,
        productionItemIds: request.productionItemIds,
        nextWarehouseLineId: request.nextWarehouseLineId,
        queueType: queueType,
      ),
    );
  }

  ProductionUnitItem? _findScannedProductionItem(
    List<ProductionUnitItem> items,
    String rawValue,
  ) {
    final String normalized = rawValue.trim().toLowerCase();
    if (normalized.isEmpty) {
      return null;
    }

    for (final ProductionUnitItem item in items) {
      final String serial = item.serialCode?.trim().toLowerCase() ?? '';
      final String unitLabel = 'unit ${item.unitNumber}'.toLowerCase();
      if (item.id.toLowerCase() == normalized ||
          item.shortId.toLowerCase() == normalized ||
          serial == normalized ||
          unitLabel == normalized) {
        return item;
      }
    }

    return null;
  }

  Future<_StageDoneRequest?> _showStageDoneDialog({
    required ProductionOrderLineDetail line,
    required List<ProductionUnitItem> availableItems,
    required List<ProductionUnitItem> selectedItems,
    required String queueType,
  }) {
    final TextEditingController scanController = TextEditingController();
    final FocusNode scanFocusNode = FocusNode();
    final Set<String> selectedItemIds = selectedItems
        .where((ProductionUnitItem item) {
          return availableItems.any(
            (ProductionUnitItem availableItem) => availableItem.id == item.id,
          );
        })
        .map((ProductionUnitItem item) => item.id)
        .toSet();
    String? inlineError;

    return showDialog<_StageDoneRequest>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            final bool hasSelectedItems = selectedItemIds.isNotEmpty;
            final bool canSubmit = hasSelectedItems;

            void refocusScanField() {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (scanFocusNode.canRequestFocus) {
                  scanFocusNode.requestFocus();
                }
              });
            }

            void applyProductionItemScan(String rawValue) {
              if (rawValue.trim().isEmpty) {
                refocusScanField();
                return;
              }

              final ProductionUnitItem? item = _findScannedProductionItem(
                availableItems,
                rawValue,
              );
              setModalState(() {
                scanController.clear();
                if (item == null) {
                  inlineError =
                      'No available unit matched QR production item ID "$rawValue".';
                  return;
                }

                selectedItemIds.add(item.id);
                inlineError = null;
              });
              refocusScanField();
            }

            return AlertDialog(
              title: const Text('Stage done'),
              content: SizedBox(
                width: 520,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Line ${line.lineNumber} / ${line.productName}',
                      style: context.theme.textTheme.titleSmall?.copyWith(
                        color: context.shellPrimaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      queueType == 'redo'
                          ? 'Completing redo queue items.'
                          : 'Completing available stage queue items.',
                      style: context.theme.textTheme.bodyMedium?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: scanController,
                      focusNode: scanFocusNode,
                      autofocus: widget.stageLabel == 'Embroidery',
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: 'Scan production item QR',
                        hintText: 'QR contains production_item.id',
                        prefixIcon: const Icon(Icons.qr_code_scanner_rounded),
                        suffixIcon: IconButton(
                          tooltip: 'Apply scan',
                          onPressed: () {
                            applyProductionItemScan(scanController.text);
                          },
                          icon: const Icon(Icons.add_task_rounded),
                        ),
                      ),
                      onSubmitted: applyProductionItemScan,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Selected items',
                            style: context.theme.textTheme.titleSmall?.copyWith(
                              color: context.shellPrimaryTextColor,
                            ),
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: availableItems.isEmpty
                              ? null
                              : () => setModalState(() {
                                  selectedItemIds
                                    ..clear()
                                    ..addAll(
                                      availableItems.map(
                                        (ProductionUnitItem item) => item.id,
                                      ),
                                    );
                                  inlineError = null;
                                }),
                          icon: const Icon(Icons.done_all_rounded),
                          label: const Text('Done all'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (availableItems.isEmpty)
                      Text(
                        'No individual items are available to complete.',
                        style: context.theme.textTheme.bodyMedium?.copyWith(
                          color: context.shellMutedTextColor,
                        ),
                      )
                    else
                      SizedBox(
                        height: 260,
                        child: ListView.builder(
                          itemCount: availableItems.length,
                          itemBuilder: (BuildContext context, int index) {
                            final ProductionUnitItem item =
                                availableItems[index];
                            return CheckboxListTile(
                              value: selectedItemIds.contains(item.id),
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text('Unit #${item.unitNumber}'),
                              subtitle: Text(item.serialCode ?? item.shortId),
                              onChanged: (bool? value) {
                                setModalState(() {
                                  if (value ?? false) {
                                    selectedItemIds.add(item.id);
                                  } else {
                                    selectedItemIds.remove(item.id);
                                  }
                                  inlineError = null;
                                });
                              },
                            );
                          },
                        ),
                      ),
                    if (hasSelectedItems) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        '${selectedItemIds.length} selected for completion.',
                        style: context.theme.textTheme.bodyMedium?.copyWith(
                          color: context.shellMutedTextColor,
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
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: canSubmit
                      ? () {
                          final List<String> itemIds = selectedItemIds.toList(
                            growable: false,
                          );
                          Navigator.of(context).pop(
                            _StageDoneRequest(
                              completedQuantity: itemIds.length,
                              productionItemIds: itemIds,
                              nextWarehouseLineId: null,
                            ),
                          );
                        }
                      : () {
                          setModalState(() {
                            inlineError =
                                'Scan an item or tap Done all to continue.';
                          });
                        },
                  child: const Text('Done'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<
      ProductionStageWorkspaceBloc,
      ProductionStageWorkspaceState
    >(
      listener: (BuildContext context, ProductionStageWorkspaceState state) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) {
            return;
          }

          final snapshot = state.snapshot;
          setState(() {
            if (snapshot != null) {
              _orders = snapshot.orders;
              _itemsByDetailId = _cloneItemsByDetailId(
                snapshot.itemsByDetailId,
              );
              _stageSummariesByDetailId =
                  Map<String, ProductionItemStageSummary>.from(
                    snapshot.stageSummariesByDetailId,
                  );
              _warehouseLines = snapshot.warehouseLines;
              _warehouseLineRecords = snapshot.warehouseLineRecords;
              _canUpdateProductionOrders = snapshot.canUpdateProductionOrders;
              _stageQueueItemByDetailId = <String, ProductionStageQueueItem>{};
              _syncSelection();
            }

            _isLoading = state.isLoading;
            _isSaving = state.isSaving;
            _loadError = snapshot != null && !snapshot.canViewProductionOrders
                ? 'You do not have permission to view production orders in this warehouse.'
                : state.loadError;
          });
          _syncProcessingOverlay();

          if (snapshot != null &&
              (!_usesSummaryFirstWorkspaceFlow() ||
                  _selectedDetailLineId != null ||
                  _selectedIssueItemId != null ||
                  _queueTableTab != _QueueTableTab.queue)) {
            final List<_StageQueueDetailEntry> visibleQueueEntries =
                _filterQueueEntries(_buildQueueEntries());
            final List<_StageIssueItemEntry> visibleIssueEntries =
                _queueTableTab == _QueueTableTab.queue ||
                    _queueTableTab == _QueueTableTab.cuttingJobs ||
                    _queueTableTab == _QueueTableTab.tempBinItems
                ? const <_StageIssueItemEntry>[]
                : _buildIssueItemEntries(_queueTableTab);
            _primeDetailItemsForEntry(
              _resolveSelectedEntry(
                visibleQueueEntries: visibleQueueEntries,
                visibleIssueEntries: visibleIssueEntries,
              ),
            );
          }

          _logIdleStageLines();

          if (state.feedbackMessage != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.feedbackMessage!)));
          }
        });
      },
      child: _buildStageBody(context),
    );
  }

  Widget _buildStageBody(BuildContext context) {
    final List<_StageQueueDetailEntry> allQueueEntries = _buildQueueEntries();
    final List<_StageQueueDetailEntry> visibleQueueEntries =
        _filterQueueEntries(allQueueEntries);
    final List<_PackingTempBinGroup> visibleTempBinGroups =
        _buildPackingTempBinGroups();
    final List<_StageIssueItemEntry> visibleIssueEntries =
        _queueTableTab == _QueueTableTab.queue ||
            _queueTableTab == _QueueTableTab.cuttingJobs ||
            _queueTableTab == _QueueTableTab.tempBinItems
        ? const <_StageIssueItemEntry>[]
        : _buildIssueItemEntries(_queueTableTab);
    final _StageQueueDetailEntry? selectedEntry = _resolveSelectedEntry(
      visibleQueueEntries: visibleQueueEntries,
      visibleIssueEntries: visibleIssueEntries,
    );
    final List<String> stagePoNumbers =
        _orders
            .where((ProductionOrderDetail order) {
              return _stageLines(order).isNotEmpty ||
                  order.lines.any((ProductionOrderLineDetail line) {
                    final List<ProductionUnitItem> stageItems =
                        _stageItemsForLine(line.id);
                    return stageItems.any(
                      (ProductionUnitItem item) =>
                          item.isHold || _isRedoItem(item),
                    );
                  });
            })
            .map((ProductionOrderDetail order) => order.poNumber)
            .followedBy(
              visibleTempBinGroups.map((_PackingTempBinGroup group) {
                return group.poNumber;
              }),
            )
            .toSet()
            .toList()
          ..sort();
    final List<ProductionUnitItem> selectedItems = selectedEntry == null
        ? <ProductionUnitItem>[]
        : _sortedDetailItems(selectedEntry.line.id);
    final List<ProductionUnitItem> selectedQueueItems = _queueItemsForLine(
      selectedEntry?.line.id,
    );
    final List<ProductionUnitItem> selectedRedoItems = _redoItemsForLine(
      selectedEntry?.line.id,
    );
    final int queueItemCount = visibleQueueEntries.length;
    final List<_StageQueueDetailEntry> cuttingStartEntries =
        _cuttingStartEntries();
    final int redoItemCount = allQueueEntries.fold<int>(
      0,
      (int total, _StageQueueDetailEntry entry) =>
          total + _redoItemCountForLine(entry.line.id),
    );
    final int tempBinItemCount = visibleTempBinGroups.length;
    final int cuttingJobCount = _cuttingJobs.length;
    final int workingLineCount = _workingStageLineEntries().length;
    if (_isLoading) {
      return const Center(child: BrandedLoadingIndicator());
    }

    if (_loadError != null) {
      return _InlineStageState(
        title: 'Stage Board Unavailable',
        message: _loadError!,
        actionLabel: 'Retry',
        onAction: () async {
          _loadStageBoard();
        },
      );
    }

    return Padding(
      padding: EdgeInsets.all(context.tokens.pagePadding),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final Orientation orientation = MediaQuery.orientationOf(context);
          final bool useVerticalLayout = orientation == Orientation.portrait
              ? constraints.maxWidth < 1100
              : constraints.maxWidth < 900;
          final bool showDetailSidebar =
              !useVerticalLayout && selectedEntry != null;
          Future<void> handleQueueEntrySelected(
            _StageQueueDetailEntry entry,
          ) async {
            setState(() {
              _selectedDetailLineId = entry.line.id;
              _selectedIssueItemId = null;
            });
            _primeDetailItemsForEntry(entry);
            if (!useVerticalLayout) {
              return;
            }
            await _showDetailModal(entry: entry);
          }

          Future<void> handleIssueEntrySelected(
            _StageIssueItemEntry entry,
          ) async {
            setState(() {
              _selectedDetailLineId = entry.line.id;
              _selectedIssueItemId = entry.item.id;
            });
            _primeDetailItemsForEntry(entry.lineEntry);
            if (!useVerticalLayout) {
              return;
            }
            await _showDetailModal(
              entry: entry.lineEntry,
              selectedIssueItemId: entry.item.id,
            );
          }

          void highlightQueueEntry(_StageQueueDetailEntry entry) {
            setState(() {
              _selectedDetailLineId = entry.line.id;
              _selectedIssueItemId = null;
            });
            _primeDetailItemsForEntry(entry);
          }

          void highlightIssueEntry(_StageIssueItemEntry entry) {
            setState(() {
              _selectedDetailLineId = entry.line.id;
              _selectedIssueItemId = entry.item.id;
            });
            _primeDetailItemsForEntry(entry.lineEntry);
          }

          if (useVerticalLayout) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: _StageSectionCard(
                  title: '',
                  subtitle: '',
                  expandChild: false,
                  headerTrailing: _StageQueueSearchBar(
                    selectedTab: _queueTableTab,
                    searchQuery: _searchQuery,
                    queueCount: queueItemCount,
                    redoCount: redoItemCount,
                    tempBinItemCount: tempBinItemCount,
                    cuttingJobCount: cuttingJobCount,
                    showCuttingJobs: widget.stageLabel == 'Cutting',
                    showTempBinItems: widget.stageLabel == 'Packing',
                    isRefreshing: _isLoading,
                    useRowLayout: false,
                    poNumbers: stagePoNumbers,
                    selectedPoNumber: _selectedPoNumber,
                    workingLineCount: workingLineCount,
                    onStartCutting: widget.stageLabel == 'Cutting'
                        ? _openStartCuttingDialog
                        : null,
                    canStartCutting: _canOpenStartCuttingDialog(
                      cuttingStartEntries,
                    ),
                    onSelectedTab: (_QueueTableTab tab) {
                      setState(() {
                        _queueTableTab = tab;
                        _syncSelection();
                      });
                      _handleTabSelection(tab);
                    },
                    onPoChanged: (String? value) {
                      setState(() {
                        _selectedPoNumber = value;
                        _syncSelection();
                      });
                    },
                    onSearchChanged: (String value) {
                      setState(() {
                        _searchQuery = value;
                        _syncSelection();
                      });
                    },
                    onClear: () {
                      setState(() {
                        _searchQuery = '';
                        _syncSelection();
                      });
                    },
                    onRefresh: _loadStageBoard,
                    onShowWorkingLines: _showWorkingLinesSheet,
                    onShowStageScan: _canShowStageScanAction()
                        ? _showStageScanDialog
                        : null,
                  ),
                  child: _StageQueueTable(
                    stageLabel: widget.stageLabel,
                    selectedTab: _queueTableTab,
                    entries: visibleQueueEntries,
                    issueEntries: visibleIssueEntries,
                    tempBinGroups: visibleTempBinGroups,
                    isLoadingTempBinItems: _isLoadingPackingTempBins,
                    tempBinError: _packingTempBinError,
                    cuttingJobs: _cuttingJobs,
                    isLoadingCuttingJobs: _isLoadingCuttingJobs,
                    cuttingJobsError: _cuttingJobsError,
                    emptyMessage: _emptyQueueMessageForTab(_queueTableTab),
                    selectedLineId: selectedEntry?.line.id,
                    selectedIssueItemId: _selectedIssueItemId,
                    warehouseName:
                        AppSessionScope.of(context).selectedWarehouse?.name ??
                        'No warehouse selected',
                    currentWarehouseId:
                        AppSessionScope.of(context).selectedWarehouse?.id ?? '',
                    warehouseLines: _warehouseLines,
                    warehouseLineRecords: _warehouseLineRecords,
                    stageQueueItemByDetailId: _stageQueueItemByDetailId,
                    actualItemCountForLine: _actualItemCountForLine,
                    hasQueueActionsForLine: (String lineId) =>
                        _queueItemsForLine(lineId).isNotEmpty,
                    hasAssignedWarehouseLineForLine:
                        _hasAssignedWarehouseLineForLine,
                    isWarehouseLineWorking: _isWarehouseLineWorking,
                    requireSelectionForQueueActions:
                        _usesSummaryFirstWorkspaceFlow(),
                    canUpdateProductionOrders: _canUpdateProductionOrders,
                    stageStatusForActions: _stageStatusForActions,
                    canPrioritizeLine: _canPrioritizeEntry,
                    onSelect: (_StageQueueDetailEntry entry) {
                      handleQueueEntrySelected(entry);
                    },
                    onHighlightEntry: highlightQueueEntry,
                    onIssueSelect: (_StageIssueItemEntry entry) {
                      handleIssueEntrySelected(entry);
                    },
                    onHighlightIssueEntry: highlightIssueEntry,
                    onCuttingJobAction: _handleCuttingJobAction,
                    onMultipleCuttingPartialDone:
                        _handleMultipleCuttingPartialDone,
                    onStageActionSelected: _handleStageRowAction,
                    onIssueActionSelected: _handleIssueItemAction,
                    onMoveTempBinToOpenBin: _moveTempBinToOpenBin,
                    expandBody: false,
                  ),
                ),
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: showDetailSidebar
                    ? Row(
                        children: <Widget>[
                          Expanded(
                            flex: 9,
                            child: _StageSectionCard(
                              title: '',
                              subtitle: '',
                              headerTrailing: _StageQueueSearchBar(
                                selectedTab: _queueTableTab,
                                searchQuery: _searchQuery,
                                queueCount: queueItemCount,
                                redoCount: redoItemCount,
                                tempBinItemCount: tempBinItemCount,
                                cuttingJobCount: cuttingJobCount,
                                showCuttingJobs: widget.stageLabel == 'Cutting',
                                showTempBinItems:
                                    widget.stageLabel == 'Packing',
                                isRefreshing: _isLoading,
                                useRowLayout: false,
                                poNumbers: stagePoNumbers,
                                selectedPoNumber: _selectedPoNumber,
                                workingLineCount: workingLineCount,
                                onStartCutting: widget.stageLabel == 'Cutting'
                                    ? _openStartCuttingDialog
                                    : null,
                                canStartCutting: _canOpenStartCuttingDialog(
                                  cuttingStartEntries,
                                ),
                                onSelectedTab: (_QueueTableTab tab) {
                                  setState(() {
                                    _queueTableTab = tab;
                                    _syncSelection();
                                  });
                                  _handleTabSelection(tab);
                                },
                                onPoChanged: (String? value) {
                                  setState(() {
                                    _selectedPoNumber = value;
                                    _syncSelection();
                                  });
                                },
                                onSearchChanged: (String value) {
                                  setState(() {
                                    _searchQuery = value;
                                    _syncSelection();
                                  });
                                },
                                onClear: () {
                                  setState(() {
                                    _searchQuery = '';
                                    _syncSelection();
                                  });
                                },
                                onRefresh: _loadStageBoard,
                                onShowWorkingLines: _showWorkingLinesSheet,
                                onShowStageScan: _canShowStageScanAction()
                                    ? _showStageScanDialog
                                    : null,
                              ),
                              child: _StageQueueTable(
                                stageLabel: widget.stageLabel,
                                selectedTab: _queueTableTab,
                                entries: visibleQueueEntries,
                                issueEntries: visibleIssueEntries,
                                tempBinGroups: visibleTempBinGroups,
                                isLoadingTempBinItems:
                                    _isLoadingPackingTempBins,
                                tempBinError: _packingTempBinError,
                                cuttingJobs: _cuttingJobs,
                                isLoadingCuttingJobs: _isLoadingCuttingJobs,
                                cuttingJobsError: _cuttingJobsError,
                                emptyMessage: _emptyQueueMessageForTab(
                                  _queueTableTab,
                                ),
                                selectedLineId: selectedEntry.line.id,
                                selectedIssueItemId: _selectedIssueItemId,
                                warehouseName:
                                    AppSessionScope.of(
                                      context,
                                    ).selectedWarehouse?.name ??
                                    'No warehouse selected',
                                currentWarehouseId:
                                    AppSessionScope.of(
                                      context,
                                    ).selectedWarehouse?.id ??
                                    '',
                                warehouseLines: _warehouseLines,
                                warehouseLineRecords: _warehouseLineRecords,
                                stageQueueItemByDetailId:
                                    _stageQueueItemByDetailId,
                                actualItemCountForLine: _actualItemCountForLine,
                                hasQueueActionsForLine: (String lineId) =>
                                    _queueItemCountForLine(lineId) > 0,
                                hasAssignedWarehouseLineForLine:
                                    _hasAssignedWarehouseLineForLine,
                                isWarehouseLineWorking: _isWarehouseLineWorking,
                                requireSelectionForQueueActions:
                                    _usesSummaryFirstWorkspaceFlow(),
                                canUpdateProductionOrders:
                                    _canUpdateProductionOrders,
                                stageStatusForActions: _stageStatusForActions,
                                canPrioritizeLine: _canPrioritizeEntry,
                                onSelect: (_StageQueueDetailEntry entry) {
                                  handleQueueEntrySelected(entry);
                                },
                                onHighlightEntry: highlightQueueEntry,
                                onIssueSelect: (_StageIssueItemEntry entry) {
                                  handleIssueEntrySelected(entry);
                                },
                                onHighlightIssueEntry: highlightIssueEntry,
                                onCuttingJobAction: _handleCuttingJobAction,
                                onMultipleCuttingPartialDone:
                                    _handleMultipleCuttingPartialDone,
                                onStageActionSelected: _handleStageRowAction,
                                onIssueActionSelected: _handleIssueItemAction,
                                onMoveTempBinToOpenBin: _moveTempBinToOpenBin,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 4,
                            child: _StageSectionCard(
                              title: selectedEntry.order.poNumber,
                              subtitle:
                                  'Line ${selectedEntry.line.lineNumber} / ${selectedEntry.line.productName}',
                              keepHeaderTrailingInline: true,
                              headerTrailing: _buildSelectedDetailHeaderAction(
                                selectedEntry,
                              ),
                              child: _StageItemPanel(
                                items: selectedItems,
                                queueItems: selectedQueueItems,
                                redoItems: selectedRedoItems,
                                completedStageLabel: _formatStageStatus(
                                  _completedStageStatus(),
                                ),
                                onMarkWholeDone: () =>
                                    _markWholeOrderDone(selectedEntry.order),
                              ),
                            ),
                          ),
                        ],
                      )
                    : _StageSectionCard(
                        title: '',
                        subtitle: '',
                        headerTrailing: _StageQueueSearchBar(
                          selectedTab: _queueTableTab,
                          searchQuery: _searchQuery,
                          queueCount: queueItemCount,
                          redoCount: redoItemCount,
                          tempBinItemCount: tempBinItemCount,
                          cuttingJobCount: cuttingJobCount,
                          showCuttingJobs: widget.stageLabel == 'Cutting',
                          showTempBinItems: widget.stageLabel == 'Packing',
                          isRefreshing: _isLoading,
                          useRowLayout: true,
                          poNumbers: stagePoNumbers,
                          selectedPoNumber: _selectedPoNumber,
                          workingLineCount: workingLineCount,
                          onStartCutting: widget.stageLabel == 'Cutting'
                              ? _openStartCuttingDialog
                              : null,
                          canStartCutting: _canOpenStartCuttingDialog(
                            cuttingStartEntries,
                          ),
                          onSelectedTab: (_QueueTableTab tab) {
                            setState(() {
                              _queueTableTab = tab;
                              _syncSelection();
                            });
                            _handleTabSelection(tab);
                          },
                          onPoChanged: (String? value) {
                            setState(() {
                              _selectedPoNumber = value;
                              _syncSelection();
                            });
                          },
                          onSearchChanged: (String value) {
                            setState(() {
                              _searchQuery = value;
                              _syncSelection();
                            });
                          },
                          onClear: () {
                            setState(() {
                              _searchQuery = '';
                              _syncSelection();
                            });
                          },
                          onRefresh: _loadStageBoard,
                          onShowWorkingLines: _showWorkingLinesSheet,
                          onShowStageScan: _canShowStageScanAction()
                              ? _showStageScanDialog
                              : null,
                        ),
                        child: _StageQueueTable(
                          stageLabel: widget.stageLabel,
                          selectedTab: _queueTableTab,
                          entries: visibleQueueEntries,
                          issueEntries: visibleIssueEntries,
                          tempBinGroups: visibleTempBinGroups,
                          isLoadingTempBinItems: _isLoadingPackingTempBins,
                          tempBinError: _packingTempBinError,
                          cuttingJobs: _cuttingJobs,
                          isLoadingCuttingJobs: _isLoadingCuttingJobs,
                          cuttingJobsError: _cuttingJobsError,
                          emptyMessage: _emptyQueueMessageForTab(
                            _queueTableTab,
                          ),
                          selectedLineId: selectedEntry?.line.id,
                          selectedIssueItemId: _selectedIssueItemId,
                          warehouseName:
                              AppSessionScope.of(
                                context,
                              ).selectedWarehouse?.name ??
                              'No warehouse selected',
                          currentWarehouseId:
                              AppSessionScope.of(
                                context,
                              ).selectedWarehouse?.id ??
                              '',
                          warehouseLines: _warehouseLines,
                          warehouseLineRecords: _warehouseLineRecords,
                          stageQueueItemByDetailId: _stageQueueItemByDetailId,
                          actualItemCountForLine: _actualItemCountForLine,
                          hasQueueActionsForLine: (String lineId) =>
                              _queueItemCountForLine(lineId) > 0,
                          hasAssignedWarehouseLineForLine:
                              _hasAssignedWarehouseLineForLine,
                          isWarehouseLineWorking: _isWarehouseLineWorking,
                          requireSelectionForQueueActions:
                              _usesSummaryFirstWorkspaceFlow(),
                          canUpdateProductionOrders: _canUpdateProductionOrders,
                          stageStatusForActions: _stageStatusForActions,
                          canPrioritizeLine: _canPrioritizeEntry,
                          onSelect: (_StageQueueDetailEntry entry) {
                            handleQueueEntrySelected(entry);
                          },
                          onHighlightEntry: highlightQueueEntry,
                          onIssueSelect: (_StageIssueItemEntry entry) {
                            handleIssueEntrySelected(entry);
                          },
                          onHighlightIssueEntry: highlightIssueEntry,
                          onCuttingJobAction: _handleCuttingJobAction,
                          onMultipleCuttingPartialDone:
                              _handleMultipleCuttingPartialDone,
                          onStageActionSelected: _handleStageRowAction,
                          onIssueActionSelected: _handleIssueItemAction,
                          onMoveTempBinToOpenBin: _moveTempBinToOpenBin,
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showDetailModal({
    required _StageQueueDetailEntry entry,
    String? selectedIssueItemId,
  }) {
    final Future<List<ProductionUnitItem>> itemsFuture =
        _ensureDetailItemsLoaded(entry.line.id);

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return FractionallySizedBox(
          heightFactor: 0.9,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: _StageSectionCard(
              title: entry.order.poNumber,
              subtitle: selectedIssueItemId == null
                  ? 'Line ${entry.line.lineNumber} / ${entry.line.productName}'
                  : 'Redo item selected on line ${entry.line.lineNumber} / ${entry.line.productName}',
              keepHeaderTrailingInline: true,
              headerTrailing: _buildSelectedDetailHeaderAction(entry),
              child: FutureBuilder<List<ProductionUnitItem>>(
                future: itemsFuture,
                builder:
                    (
                      BuildContext context,
                      AsyncSnapshot<List<ProductionUnitItem>> snapshot,
                    ) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: BrandedLoadingIndicator());
                      }

                      if (snapshot.hasError) {
                        final String errorMessage =
                            snapshot.error?.toString() ??
                            'Unable to load item details for this line right now.';
                        return _InlineStageState(
                          title: 'Items Unavailable',
                          message: errorMessage,
                          actionLabel: 'Retry',
                          onAction: () async {
                            Navigator.of(context).pop();
                            await _showDetailModal(
                              entry: entry,
                              selectedIssueItemId: selectedIssueItemId,
                            );
                          },
                        );
                      }

                      try {
                        final List<ProductionUnitItem> detailItems =
                            <ProductionUnitItem>[
                              ...(snapshot.data ??
                                  const <ProductionUnitItem>[]),
                            ]..sort((
                              ProductionUnitItem left,
                              ProductionUnitItem right,
                            ) {
                              return left.unitNumber.compareTo(
                                right.unitNumber,
                              );
                            });
                        final List<ProductionUnitItem> queueItems =
                            _queueItemsFromLoadedItems(detailItems);
                        final List<ProductionUnitItem> redoItems =
                            _redoItemsFromLoadedItems(detailItems);

                        return _StageItemPanel(
                          items: detailItems,
                          queueItems: queueItems,
                          redoItems: redoItems,
                          completedStageLabel: _formatStageStatus(
                            _completedStageStatus(),
                          ),
                          onMarkWholeDone: () =>
                              _markWholeOrderDone(entry.order),
                          initialFilter: selectedIssueItemId == null
                              ? _ItemFilter.all
                              : _ItemFilter.redo,
                        );
                      } catch (error, stackTrace) {
                        debugPrint(
                          '[ProductionStageWorkspaceScreen] detail modal build failed '
                          'detailId=${entry.line.id} error=$error\n$stackTrace',
                        );
                        return _InlineStageState(
                          title: 'Items Unavailable',
                          message: error.toString(),
                          actionLabel: 'Retry',
                          onAction: () async {
                            Navigator.of(context).pop();
                            await _showDetailModal(
                              entry: entry,
                              selectedIssueItemId: selectedIssueItemId,
                            );
                          },
                        );
                      }
                    },
              ),
            ),
          ),
        );
      },
    );
  }

  void _applyStateChange(VoidCallback action) {
    setState(action);
    _syncProcessingOverlay();
  }

  void _syncProcessingOverlay() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (_isSaving) {
        _showProcessingOverlay();
      } else {
        _hideProcessingOverlay();
      }
    });
  }

  void _showProcessingOverlay() {
    if (_isProcessingOverlayVisible || !mounted) {
      return;
    }
    final OverlayState overlay = Overlay.of(context, rootOverlay: true);
    _isProcessingOverlayVisible = true;
    _processingOverlayEntry = OverlayEntry(
      builder: (BuildContext overlayContext) {
        final ThemeData theme = overlayContext.theme;
        final ColorScheme colorScheme = theme.colorScheme;
        return Stack(
          children: <Widget>[
            ModalBarrier(
              color: colorScheme.scrim.withValues(alpha: 0.24),
              dismissible: false,
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: overlayContext.shellPanelColor,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: overlayContext.shellBorderColor),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: colorScheme.shadow.withValues(alpha: 0.12),
                        blurRadius: 24,
                        offset: Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: overlayContext.shellAccentColor,
                              border: Border.all(
                                color: overlayContext.shellPanelColor,
                              ),
                            ),
                            child: Center(
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: overlayContext.isDarkMode
                                      ? AppColors.black
                                      : AppColors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  '${widget.stageLabel} Processing',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: overlayContext.shellPrimaryTextColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Syncing local stage changes',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: overlayContext.shellMutedTextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Please wait. Actions are locked until this update finishes.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: overlayContext.shellMutedTextColor,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: <Widget>[
                          _buildProcessingStatusChip(
                            overlayContext,
                            label: 'Stage',
                            value: widget.stageLabel,
                          ),
                          _buildProcessingStatusChip(
                            overlayContext,
                            label: 'Mode',
                            value: 'Syncing',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    overlay.insert(_processingOverlayEntry!);
  }

  void _hideProcessingOverlay() {
    if (!_isProcessingOverlayVisible) {
      return;
    }
    _processingOverlayEntry?.remove();
    _processingOverlayEntry = null;
    _isProcessingOverlayVisible = false;
  }

  Widget _buildProcessingStatusChip(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: RichText(
        text: TextSpan(
          style: context.theme.textTheme.bodySmall?.copyWith(
            color: context.shellMutedTextColor,
          ),
          children: <InlineSpan>[
            TextSpan(text: '$label: '),
            TextSpan(
              text: value,
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.shellPrimaryTextColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<List<ProductionUnitItem>> _ensureDetailItemsLoaded(String detailId) {
    return _ensureDetailItemsLoadedWithOptions(detailId: detailId);
  }

  List<ProductionUnitItem> _sortedDetailItems(String detailId) {
    final List<ProductionUnitItem> items = List<ProductionUnitItem>.from(
      _itemsByDetailId[detailId] ?? <ProductionUnitItem>[],
      growable: true,
    );
    items.sort((
      ProductionUnitItem left,
      ProductionUnitItem right,
    ) {
      return left.unitNumber.compareTo(right.unitNumber);
    });
    return items;
  }

  Future<List<ProductionUnitItem>> _ensureDetailItemsLoadedWithOptions({
    required String detailId,
    bool forceRefresh = false,
  }) {
    if (!forceRefresh && _itemsByDetailId.containsKey(detailId)) {
      return Future<List<ProductionUnitItem>>.value(
        _itemsByDetailId[detailId] ?? const <ProductionUnitItem>[],
      );
    }

    final Future<List<ProductionUnitItem>>? existing =
        _detailItemsLoadFutures[detailId];
    if (existing != null) {
      return existing;
    }

    final ProductionOrderService service = getIt<ProductionOrderService>();
    final Future<List<ProductionUnitItem>> future = service
        .fetchProductionItemsForDetail(detailId: detailId)
        .then((List<ProductionUnitItem> items) {
          final List<ProductionUnitItem> detailItems = items
              .where((ProductionUnitItem item) {
                return item.productionOrderDetailId == detailId;
              })
              .toList(growable: false);
          if (mounted) {
            setState(() {
              final Map<String, List<ProductionUnitItem>> nextItemsByDetailId =
                  _cloneItemsByDetailId(_itemsByDetailId);
              nextItemsByDetailId[detailId] = detailItems;
              _itemsByDetailId = nextItemsByDetailId;
            });
          } else {
            final Map<String, List<ProductionUnitItem>> nextItemsByDetailId =
                _cloneItemsByDetailId(_itemsByDetailId);
            nextItemsByDetailId[detailId] = detailItems;
            _itemsByDetailId = nextItemsByDetailId;
          }
          return detailItems;
        })
        .catchError((Object error, StackTrace stackTrace) {
          debugPrint(
            '[ProductionStageWorkspaceScreen] detail items load failed '
            'detailId=$detailId error=$error\n$stackTrace',
          );
          throw error;
        })
        .whenComplete(() {
          _detailItemsLoadFutures.remove(detailId);
        });

    _detailItemsLoadFutures[detailId] = future;
    return future;
  }

  void _primeDetailItemsForEntry(_StageQueueDetailEntry? entry) {
    if (entry == null) {
      return;
    }

    final List<ProductionUnitItem>? cachedItems =
        _itemsByDetailId[entry.line.id];
    final bool shouldForceRefresh =
        (cachedItems == null || cachedItems.isEmpty) &&
        _actualItemCountForLine(entry.line) > 0;
    if (cachedItems != null && cachedItems.isNotEmpty && !shouldForceRefresh) {
      return;
    }

    _ensureDetailItemsLoadedWithOptions(
      detailId: entry.line.id,
      forceRefresh: shouldForceRefresh,
    );
  }

  void _handleTabSelection(_QueueTableTab tab) {
    if (!_usesSummaryFirstWorkspaceFlow() || tab != _QueueTableTab.redo) {
      return;
    }

    final List<String> redoDetailIds = _orders
        .expand((ProductionOrderDetail order) => order.lines)
        .map((ProductionOrderLineDetail line) => line.id)
        .where(
          (String detailId) =>
              (_stageSummariesByDetailId[detailId]?.redoCount ?? 0) > 0,
        )
        .where((String detailId) => !_itemsByDetailId.containsKey(detailId))
        .toList(growable: false);

    for (final String detailId in redoDetailIds) {
      _ensureDetailItemsLoadedWithOptions(detailId: detailId);
    }
  }
}
