import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/app/widgets/branded_loading_indicator.dart';
import 'package:production_inventory_system/core/local/app_local_database.dart'
    hide Color, Colors;
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_item_timeline_event.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_rejected_item.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_stage_rejection_panel.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_order_service.dart';

class ProductionRejectedScreenProvider extends StatelessWidget {
  const ProductionRejectedScreenProvider({super.key});

  @override
  Widget build(BuildContext context) {
    return const ProductionRejectedScreen();
  }
}

class ProductionRejectedScreen extends StatefulWidget {
  const ProductionRejectedScreen({super.key});

  @override
  State<ProductionRejectedScreen> createState() =>
      _ProductionRejectedScreenState();
}

class _ProductionRejectedScreenState extends State<ProductionRejectedScreen> {
  late final ProductionOrderService _service;
  String? _lastWarehouseId;
  bool _isLoading = true;
  String? _errorMessage;
  List<ProductionRejectedItem> _items = const <ProductionRejectedItem>[];

  @override
  void initState() {
    super.initState();
    _service = getIt<ProductionOrderService>();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (_lastWarehouseId != warehouseId) {
      _lastWarehouseId = warehouseId;
      _loadRejectedItems();
    }
  }

  Future<void> _loadRejectedItems() async {
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null) {
      setState(() {
        _isLoading = false;
        _items = const <ProductionRejectedItem>[];
        _errorMessage = 'Select a warehouse first to review rejected items.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final List<ProductionRejectedItem> items = await _service
          .fetchRejectedItems(warehouseId: warehouseId);
      if (!mounted) {
        return;
      }
      setState(() {
        _items = items
            .where(
              (ProductionRejectedItem item) => item.isVisibleOnRejectedPage,
            )
            .toList(growable: false);
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _items = const <ProductionRejectedItem>[];
        _isLoading = false;
        _errorMessage = error is StateError
            ? error.message
            : 'Unable to load rejected production items right now.';
      });
    }
  }

  Future<void> _resizeRejectedItem(ProductionRejectedItem item) async {
    if (!_canMutateRejectedItem(item)) {
      return;
    }
    final String? message = await _showResizeDialog(item);
    if (!mounted || message == null) {
      return;
    }

    await _handleRejectedMutationSuccess(message);
  }

  Future<void> _combineRejectedItems(ProductionRejectedItem item) async {
    if (!_canMutateRejectedItem(item)) {
      return;
    }
    final String? message = await _showCombineDialog(item);
    if (!mounted || message == null) {
      return;
    }

    await _handleRejectedMutationSuccess(message);
  }

  Future<void> _recutRejectedItem(ProductionRejectedItem item) async {
    if (!_canMutateRejectedItem(item)) {
      return;
    }
    final String? message = await _showRecutDialog(item);
    if (!mounted || message == null) {
      return;
    }

    await _handleRejectedMutationSuccess(message);
  }

  Future<void> _scrapRejectedItem(ProductionRejectedItem item) async {
    if (!_canMutateRejectedItem(item)) {
      return;
    }
    final String? reason = await _showScrapDialog(item);
    if (!mounted || reason == null) {
      return;
    }

    await _runRejectedMutation(
      () =>
          _service.scrapRejectedItem(productionItemId: item.id, reason: reason),
    );
  }

  Future<void> _runRejectedMutation(Future<String> Function() action) async {
    try {
      final String message = await action();
      if (!mounted) {
        return;
      }
      await _handleRejectedMutationSuccess(message);
    } catch (error) {
      if (!mounted) {
        return;
      }
      final String message = error is StateError
          ? error.message
          : 'Unable to update this rejected item right now.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  bool _canMutateRejectedItem(ProductionRejectedItem item) {
    return item.isOpenRejectedReview;
  }

  Future<void> _handleRejectedMutationSuccess(String message) async {
    AppSessionScope.of(context).notifyProductionDataChanged();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    await _loadRejectedItems();
  }

  ProductionRejectedItem? _findScannedRejectedItem(String rawValue) {
    final String normalized = rawValue.trim().toLowerCase();
    if (normalized.isEmpty) {
      return null;
    }

    for (final ProductionRejectedItem item in _items) {
      final String itemId = item.id.trim().toLowerCase();
      final String unitLabel = 'unit ${item.unitNumber ?? ''}'
          .trim()
          .toLowerCase();
      final String unitNumber = item.unitNumber?.toString() ?? '';
      if (normalized == itemId ||
          normalized == unitLabel ||
          normalized == unitNumber ||
          normalized.endsWith(itemId) ||
          normalized.contains(itemId)) {
        return item;
      }
    }

    return null;
  }

  Future<void> _showRejectedScanDialog() async {
    final TextEditingController scanController = TextEditingController();
    final FocusNode scanFocusNode = FocusNode();
    ProductionRejectedItem? matchedItem;
    String? dialogMessage;
    bool isRunningAction = false;

    Future<void> dialogResult = showDialog<void>(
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

              final ProductionRejectedItem? item = _findScannedRejectedItem(
                rawValue,
              );
              setModalState(() {
                scanController.clear();
                matchedItem = item;
                dialogMessage = item == null
                    ? 'This scanned item is not currently in rejected.'
                    : null;
              });
              refocusScanField();
            }

            Future<void> runMatchedAction(
              Future<void> Function(ProductionRejectedItem item) action,
            ) async {
              final ProductionRejectedItem? currentItem = matchedItem;
              if (currentItem == null || isRunningAction) {
                return;
              }

              setModalState(() {
                isRunningAction = true;
                dialogMessage = null;
              });

              await action(currentItem);
              if (!mounted || !context.mounted) {
                return;
              }

              final ProductionRejectedItem? refreshedItem = _items
                  .where(
                    (ProductionRejectedItem item) => item.id == currentItem.id,
                  )
                  .cast<ProductionRejectedItem?>()
                  .firstWhere(
                    (ProductionRejectedItem? item) => item != null,
                    orElse: () => null,
                  );

              setModalState(() {
                matchedItem = refreshedItem;
                isRunningAction = false;
                if (refreshedItem == null) {
                  dialogMessage =
                      'This item is no longer in rejected after the last action.';
                }
              });
            }

            return AlertDialog(
              scrollable: true,
              title: const Text('Scan rejected item'),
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
                      'Scan a production item. If it is currently in rejected, its actions will appear below.',
                      style: context.theme.textTheme.bodyMedium?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                    if (dialogMessage != null) ...<Widget>[
                      const SizedBox(height: 12),
                      Text(
                        dialogMessage!,
                        style: context.theme.textTheme.bodyMedium?.copyWith(
                          color: context.theme.colorScheme.error,
                        ),
                      ),
                    ],
                    if (matchedItem != null) ...<Widget>[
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
                              matchedItem!.productName,
                              style: context.theme.textTheme.titleMedium
                                  ?.copyWith(
                                    color: context.shellPrimaryTextColor,
                                  ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${matchedItem!.poNumber} / Line ${matchedItem!.lineNumber ?? '-'} / Unit ${matchedItem!.unitNumber ?? '-'}',
                              style: context.theme.textTheme.bodyMedium
                                  ?.copyWith(
                                    color: context.shellPrimaryTextColor,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${matchedItem!.productCode} / ${matchedItem!.sku}',
                              style: context.theme.textTheme.bodySmall
                                  ?.copyWith(
                                    color: context.shellMutedTextColor,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              matchedItem!.variantLabel,
                              style: context.theme.textTheme.bodySmall
                                  ?.copyWith(
                                    color: context.shellMutedTextColor,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Rejected from ${matchedItem!.sourceStageName ?? matchedItem!.sourceStageCode ?? 'Stage'}',
                              style: context.theme.textTheme.bodySmall
                                  ?.copyWith(
                                    color: context.shellMutedTextColor,
                                  ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Actions',
                              style: context.theme.textTheme.titleSmall
                                  ?.copyWith(
                                    color: context.shellPrimaryTextColor,
                                  ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: <Widget>[
                                OutlinedButton.icon(
                                  onPressed: isRunningAction
                                      ? null
                                      : () => runMatchedAction(
                                          _resizeRejectedItem,
                                        ),
                                  icon: const Icon(Icons.straighten_rounded),
                                  label: const Text('Resize / mutate'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: isRunningAction
                                      ? null
                                      : () => runMatchedAction(
                                          _recutRejectedItem,
                                        ),
                                  icon: const Icon(Icons.content_cut_rounded),
                                  label: const Text('Recut'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: isRunningAction
                                      ? null
                                      : () => runMatchedAction(
                                          _combineRejectedItems,
                                        ),
                                  icon: const Icon(Icons.merge_type_rounded),
                                  label: const Text('Combine items'),
                                ),
                                FilledButton.tonalIcon(
                                  onPressed: isRunningAction
                                      ? null
                                      : () => runMatchedAction(
                                          _scrapRejectedItem,
                                        ),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                  ),
                                  label: const Text('Scrap permanently'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: isRunningAction
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );

    await dialogResult.whenComplete(() {
      scanController.dispose();
      scanFocusNode.dispose();
    });
  }

  Future<String?> _showResizeDialog(ProductionRejectedItem item) {
    final MediaQueryData mediaQuery = MediaQuery.of(context);
    final bool useMobileLayout = mediaQuery.size.width < 720;

    if (useMobileLayout) {
      return showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (BuildContext context) {
          return FractionallySizedBox(
            heightFactor: 0.96,
            child: _ResizeRejectedItemDialog(
              item: item,
              useCompactLayout: true,
            ),
          );
        },
      );
    }

    return showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 32,
            vertical: 24,
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: math.min(mediaQuery.size.width * 0.82, 920.0),
            height: math.min(mediaQuery.size.height * 0.9, 780.0),
            child: _ResizeRejectedItemDialog(
              item: item,
              useCompactLayout: false,
            ),
          ),
        );
      },
    );
  }

  Future<String?> _showCombineDialog(ProductionRejectedItem item) {
    final MediaQueryData mediaQuery = MediaQuery.of(context);
    final bool useCompactLayout = mediaQuery.size.width < 720;

    if (useCompactLayout) {
      return showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (BuildContext context) {
          return FractionallySizedBox(
            heightFactor: 0.98,
            child: _CombineRejectedItemsDialog(
              item: item,
              allItems: _items,
              useCompactLayout: true,
            ),
          );
        },
      );
    }

    return showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 28,
            vertical: 20,
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: math.min(mediaQuery.size.width * 0.9, 1180.0),
            height: math.min(mediaQuery.size.height * 0.92, 860.0),
            child: _CombineRejectedItemsDialog(
              item: item,
              allItems: _items,
              useCompactLayout: false,
            ),
          ),
        );
      },
    );
  }

  Future<String?> _showRecutDialog(ProductionRejectedItem item) {
    final MediaQueryData mediaQuery = MediaQuery.of(context);
    final bool useCompactLayout = mediaQuery.size.width < 720;

    if (useCompactLayout) {
      return showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (BuildContext context) {
          return FractionallySizedBox(
            heightFactor: 0.92,
            child: _RecutRejectedItemDialog(item: item, useCompactLayout: true),
          );
        },
      );
    }

    return showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 32,
            vertical: 24,
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: math.min(mediaQuery.size.width * 0.82, 920.0),
            height: math.min(mediaQuery.size.height * 0.9, 740.0),
            child: _RecutRejectedItemDialog(
              item: item,
              useCompactLayout: false,
            ),
          ),
        );
      },
    );
  }

  Future<void> _showRejectedItemTimeline(ProductionRejectedItem item) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        final MediaQueryData mediaQuery = MediaQuery.of(context);
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: math.min(mediaQuery.size.width * 0.86, 820.0),
            height: math.min(mediaQuery.size.height * 0.88, 760.0),
            child: _RejectedItemTimelineDialog(item: item),
          ),
        );
      },
    );
  }

  Future<String?> _showScrapDialog(ProductionRejectedItem item) {
    final TextEditingController reasonController = TextEditingController();
    String? inlineError;

    return showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return AlertDialog(
              title: const Text('Scrap rejected item?'),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'This will scrap ${item.poNumber} unit ${item.unitNumber ?? '-'}.',
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: reasonController,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(labelText: 'Reason'),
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
                  onPressed: () {
                    final String reason = reasonController.text.trim();
                    if (reason.isEmpty) {
                      setModalState(() {
                        inlineError = 'Enter a scrap reason.';
                      });
                      return;
                    }
                    Navigator.of(context).pop(reason);
                  },
                  child: const Text('Scrap'),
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
    if (_isLoading) {
      return const Center(child: BrandedLoadingIndicator());
    }

    return Padding(
      padding: EdgeInsets.all(context.tokens.pagePadding),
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
                      'Rejected',
                      style: context.theme.textTheme.headlineSmall?.copyWith(
                        color: context.shellPrimaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Review rejected production items, resize recoverable units, combine panel repairs, or scrap unusable units.',
                      style: context.theme.textTheme.bodyMedium?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                onPressed: _items.isEmpty ? null : _showRejectedScanDialog,
                icon: const Icon(Icons.qr_code_scanner_rounded),
                tooltip: 'Scan rejected item',
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: _loadRejectedItems,
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Refresh rejected items',
              ),
            ],
          ),
          const SizedBox(height: 18),
          Expanded(
            child: _errorMessage != null
                ? _RejectedEmptyState(message: _errorMessage!)
                : _items.isEmpty
                ? const _RejectedEmptyState(
                    message: 'No rejected production items need review.',
                  )
                : LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                          final bool useTableLayout =
                              constraints.maxWidth >= 1080;
                          if (useTableLayout) {
                            return _RejectedItemsTable(
                              items: _items,
                              onOpenTimeline: _showRejectedItemTimeline,
                              onResize: _resizeRejectedItem,
                              onRecut: _recutRejectedItem,
                              onCombine: _combineRejectedItems,
                              onScrap: _scrapRejectedItem,
                            );
                          }
                          return ListView.separated(
                            itemCount: _items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (BuildContext context, int index) {
                              final ProductionRejectedItem item = _items[index];
                              return _RejectedItemCard(
                                item: item,
                                onOpenTimeline: () =>
                                    _showRejectedItemTimeline(item),
                                onResize: () => _resizeRejectedItem(item),
                                onRecut: () => _recutRejectedItem(item),
                                onCombine: () => _combineRejectedItems(item),
                                onScrap: () => _scrapRejectedItem(item),
                              );
                            },
                          );
                        },
                  ),
          ),
        ],
      ),
    );
  }
}

class _RejectedItemsTable extends StatelessWidget {
  const _RejectedItemsTable({
    required this.items,
    required this.onOpenTimeline,
    required this.onResize,
    required this.onRecut,
    required this.onCombine,
    required this.onScrap,
  });

  final List<ProductionRejectedItem> items;
  final ValueChanged<ProductionRejectedItem> onOpenTimeline;
  final ValueChanged<ProductionRejectedItem> onResize;
  final ValueChanged<ProductionRejectedItem> onRecut;
  final ValueChanged<ProductionRejectedItem> onCombine;
  final ValueChanged<ProductionRejectedItem> onScrap;

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      thumbVisibility: true,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 1100,
          child: ListView(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: context.shellPanelColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.shellBorderColor),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Row(
                  children: <Widget>[
                    _RejectedTableHeaderCell(flex: 18, label: 'Unit'),
                    _RejectedTableHeaderCell(flex: 28, label: 'Product'),
                    _RejectedTableHeaderCell(flex: 22, label: 'Rejected From'),
                    _RejectedTableHeaderCell(
                      flex: 8,
                      label: 'Actions',
                      alignEnd: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ...items.map((ProductionRejectedItem item) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RejectedTableRow(
                    item: item,
                    onOpenTimeline: () => onOpenTimeline(item),
                    onResize: () => onResize(item),
                    onRecut: () => onRecut(item),
                    onCombine: () => onCombine(item),
                    onScrap: () => onScrap(item),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _RejectedTableHeaderCell extends StatelessWidget {
  const _RejectedTableHeaderCell({
    required this.flex,
    required this.label,
    this.alignEnd = false,
  });

  final int flex;
  final String label;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Align(
        alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
        child: Text(
          label.toUpperCase(),
          style: context.theme.textTheme.labelMedium?.copyWith(
            color: context.shellSoftTextColor,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.9,
          ),
        ),
      ),
    );
  }
}

class _RejectedTableRow extends StatelessWidget {
  const _RejectedTableRow({
    required this.item,
    required this.onOpenTimeline,
    required this.onResize,
    required this.onRecut,
    required this.onCombine,
    required this.onScrap,
  });

  final ProductionRejectedItem item;
  final VoidCallback onOpenTimeline;
  final VoidCallback onResize;
  final VoidCallback onRecut;
  final VoidCallback onCombine;
  final VoidCallback onScrap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpenTimeline,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: context.shellCanvasColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.shellBorderColor),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                flex: 18,
                child: _RejectedColumn(
                  title: 'Unit ${item.unitNumber ?? '-'}',
                  lines: <String>[
                    '${item.poNumber} / Line ${item.lineNumber ?? '-'}',
                    item.customerName,
                    'Rejected ${_formatDateTime(item.rejectedAt)}',
                  ],
                ),
              ),
              Expanded(
                flex: 28,
                child: _RejectedColumn(
                  title: item.productName,
                  lines: <String>[
                    '${item.productCode} / ${item.sku}',
                    item.variantLabel,
                    item.sizeName ?? item.sizePrefix ?? '',
                  ],
                ),
              ),
              Expanded(
                flex: 22,
                child: _RejectedStageCell(
                  stageLabel:
                      item.sourceStageName ?? item.sourceStageCode ?? 'Stage',
                  rejectReason: item.rejectReason,
                  rejectedPanels: item.rejectedPanels,
                ),
              ),
              Expanded(
                flex: 8,
                child: Align(
                  alignment: Alignment.topRight,
                  child: _RejectedActionsMenu(
                    onResize: onResize,
                    onRecut: onRecut,
                    onCombine: onCombine,
                    onScrap: onScrap,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RejectedItemCard extends StatelessWidget {
  const _RejectedItemCard({
    required this.item,
    required this.onOpenTimeline,
    required this.onResize,
    required this.onRecut,
    required this.onCombine,
    required this.onScrap,
  });

  final ProductionRejectedItem item;
  final VoidCallback onOpenTimeline;
  final VoidCallback onResize;
  final VoidCallback onRecut;
  final VoidCallback onCombine;
  final VoidCallback onScrap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(context.tokens.cardRadius),
        onTap: onOpenTimeline,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.shellCanvasColor,
            borderRadius: BorderRadius.circular(context.tokens.cardRadius),
            border: Border.all(color: context.shellBorderColor),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                flex: 18,
                child: _RejectedColumn(
                  title: 'Unit ${item.unitNumber ?? '-'}',
                  lines: <String>[
                    '${item.poNumber} / Line ${item.lineNumber ?? '-'}',
                    item.customerName,
                    'Rejected ${_formatDateTime(item.rejectedAt)}',
                  ],
                ),
              ),
              Expanded(
                flex: 28,
                child: _RejectedColumn(
                  title: item.productName,
                  lines: <String>[
                    '${item.productCode} / ${item.sku}',
                    item.variantLabel,
                    item.sizeName ?? item.sizePrefix ?? '',
                  ],
                ),
              ),
              Expanded(
                flex: 22,
                child: _RejectedStageCell(
                  stageLabel:
                      item.sourceStageName ?? item.sourceStageCode ?? 'Stage',
                  rejectReason: item.rejectReason,
                  rejectedPanels: item.rejectedPanels,
                ),
              ),
              _RejectedActionsMenu(
                onResize: onResize,
                onRecut: onRecut,
                onCombine: onCombine,
                onScrap: onScrap,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RejectedActionsMenu extends StatelessWidget {
  const _RejectedActionsMenu({
    required this.onResize,
    required this.onRecut,
    required this.onCombine,
    required this.onScrap,
  });

  final VoidCallback onResize;
  final VoidCallback onRecut;
  final VoidCallback onCombine;
  final VoidCallback onScrap;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_RejectedAction>(
      onSelected: (_RejectedAction action) {
        switch (action) {
          case _RejectedAction.resize:
            onResize();
            return;
          case _RejectedAction.recut:
            onRecut();
            return;
          case _RejectedAction.combine:
            onCombine();
            return;
          case _RejectedAction.scrap:
            onScrap();
            return;
        }
      },
      itemBuilder: (BuildContext context) =>
          const <PopupMenuEntry<_RejectedAction>>[
            PopupMenuItem<_RejectedAction>(
              value: _RejectedAction.resize,
              child: Text('Resize / mutate'),
            ),
            PopupMenuItem<_RejectedAction>(
              value: _RejectedAction.recut,
              child: Text('Recut'),
            ),
            PopupMenuItem<_RejectedAction>(
              value: _RejectedAction.combine,
              child: Text('Combine items'),
            ),
            PopupMenuItem<_RejectedAction>(
              value: _RejectedAction.scrap,
              child: Text('Scrap permanently'),
            ),
          ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: context.shellPanelColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.shellBorderColor),
        ),
        child: Icon(
          Icons.more_horiz_rounded,
          color: context.shellPrimaryTextColor,
        ),
      ),
    );
  }
}

class _RejectedColumn extends StatelessWidget {
  const _RejectedColumn({required this.title, required this.lines});

  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title.isEmpty ? '-' : title,
            style: context.theme.textTheme.titleMedium?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 6),
          ...lines
              .where((String line) => line.trim().isNotEmpty)
              .map(
                (String line) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    line,
                    style: context.theme.textTheme.bodyMedium?.copyWith(
                      color: context.shellMutedTextColor,
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _RejectedStageCell extends StatelessWidget {
  const _RejectedStageCell({
    required this.stageLabel,
    required this.rejectReason,
    required this.rejectedPanels,
  });

  final String stageLabel;
  final String? rejectReason;
  final List<String> rejectedPanels;

  @override
  Widget build(BuildContext context) {
    final String panelSummary = rejectedPanels.isEmpty
        ? 'No panels listed'
        : rejectedPanels.take(3).join(', ');
    final bool hasMorePanels = rejectedPanels.length > 3;
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            stageLabel.isEmpty ? '-' : stageLabel,
            style: context.theme.textTheme.titleMedium?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _MiniCellBadge(
                label: _compactText(rejectReason, fallback: 'No reason'),
              ),
              _MiniCellBadge(
                label: hasMorePanels
                    ? '$panelSummary +${rejectedPanels.length - 3}'
                    : panelSummary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniCellBadge extends StatelessWidget {
  const _MiniCellBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.theme.textTheme.labelMedium?.copyWith(
          color: context.shellPrimaryTextColor,
        ),
      ),
    );
  }
}

class _RejectedEmptyState extends StatelessWidget {
  const _RejectedEmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        message,
        style: context.theme.textTheme.bodyLarge?.copyWith(
          color: context.shellMutedTextColor,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

enum _RejectedAction { resize, recut, combine, scrap }

class _CombineRejectedItemsDialog extends StatefulWidget {
  const _CombineRejectedItemsDialog({
    required this.item,
    required this.allItems,
    required this.useCompactLayout,
  });

  final ProductionRejectedItem item;
  final List<ProductionRejectedItem> allItems;
  final bool useCompactLayout;

  @override
  State<_CombineRejectedItemsDialog> createState() =>
      _CombineRejectedItemsDialogState();
}

class _CombineRejectedItemsDialogState
    extends State<_CombineRejectedItemsDialog> {
  late final ProductionOrderService _productionOrderService;
  late final AppLocalDatabase _database;
  late final TextEditingController _searchController;
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _inlineError;
  List<_ProductStageFlowOption> _stageOptions =
      const <_ProductStageFlowOption>[];
  List<ProductionStageRejectionPanel> _panelDefinitions =
      const <ProductionStageRejectionPanel>[];
  Set<String> _selectedStageIds = <String>{};
  ProductionRejectedItem? _selectedDonor;
  Set<String> _selectedDonorPanelKeys = <String>{};

  @override
  void initState() {
    super.initState();
    _productionOrderService = getIt<ProductionOrderService>();
    _database = getIt<AppLocalDatabase>();
    _searchController = TextEditingController();
    _loadDialogData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDialogData() async {
    final String? productId = widget.item.productId;
    final String? variantId = widget.item.productVariantId;
    if (productId == null || productId.trim().isEmpty || variantId == null) {
      setState(() {
        _isLoading = false;
        _inlineError = 'This rejected item is missing product information.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _inlineError = null;
    });

    try {
      final List<dynamic> results =
          await Future.wait<dynamic>(<Future<dynamic>>[
            _loadStageOptions(productId: productId),
            _productionOrderService.fetchStageRejectionPanels(
              productVariantId: variantId,
            ),
          ]);
      final List<_ProductStageFlowOption> stageOptions =
          results[0] as List<_ProductStageFlowOption>;
      final List<ProductionStageRejectionPanel> panelDefinitions =
          results[1] as List<ProductionStageRejectionPanel>;
      if (!mounted) {
        return;
      }
      setState(() {
        _stageOptions = stageOptions;
        _panelDefinitions = panelDefinitions;
        _selectedStageIds = _initialStageSelection(stageOptions);
        _selectedDonor = _compatibleDonors.isNotEmpty
            ? _compatibleDonors.first
            : null;
        _selectedDonorPanelKeys = <String>{};
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        _inlineError = error is StateError
            ? error.message
            : 'Unable to load combine options right now.';
      });
    }
  }

  List<ProductionRejectedItem> get _compatibleDonors {
    final String primaryProductId = widget.item.productId ?? '';
    return widget.allItems
        .where((ProductionRejectedItem donor) {
          return donor.id != widget.item.id &&
              donor.productId == primaryProductId &&
              donor.isPendingReview;
        })
        .toList(growable: false)
      ..sort((ProductionRejectedItem a, ProductionRejectedItem b) {
        return (a.unitNumber ?? 0).compareTo(b.unitNumber ?? 0);
      });
  }

  List<ProductionRejectedItem> get _filteredDonors {
    final String query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      return _compatibleDonors;
    }
    return _compatibleDonors
        .where((ProductionRejectedItem donor) {
          final String panels = donor.rejectedPanels.join(' ').toLowerCase();
          final String haystack = <String>[
            donor.poNumber,
            donor.productName,
            donor.variantLabel,
            donor.rejectReason ?? '',
            donor.unitNumber?.toString() ?? '',
            panels,
          ].join(' ').toLowerCase();
          return haystack.contains(query);
        })
        .toList(growable: false);
  }

  Set<String> get _primaryRejectedKeys => widget.item.rejectedPanels
      .map(_normalizePanelKey)
      .where((String key) => key.isNotEmpty)
      .toSet();

  Set<String> _rejectedPanelKeysFor(ProductionRejectedItem item) {
    return item.rejectedPanels
        .map(_normalizePanelKey)
        .where((String key) => key.isNotEmpty)
        .toSet();
  }

  Set<String> _consumedPanelKeysFor(ProductionRejectedItem item) {
    return item.consumedDonorPanelKeys
        .map(_normalizePanelKey)
        .where((String key) => key.isNotEmpty)
        .toSet();
  }

  bool _isPanelRejectedOnPrimary(String panelKey) {
    return _primaryRejectedKeys.contains(panelKey);
  }

  bool _isPanelSelected(String panelKey) {
    return _selectedDonorPanelKeys.contains(panelKey);
  }

  bool _isPanelRejectedOnDonor(String panelKey) {
    final ProductionRejectedItem? donor = _selectedDonor;
    if (donor == null) {
      return false;
    }
    return _rejectedPanelKeysFor(donor).contains(panelKey);
  }

  bool _isPanelConsumedOnDonor(String panelKey) {
    final ProductionRejectedItem? donor = _selectedDonor;
    if (donor == null) {
      return false;
    }
    return _consumedPanelKeysFor(donor).contains(panelKey);
  }

  bool _isPanelSelectableFromDonor(String panelKey) {
    if (_selectedDonor == null) {
      return false;
    }
    if (!_isPanelRejectedOnPrimary(panelKey)) {
      return false;
    }
    if (_isPanelRejectedOnDonor(panelKey) ||
        _isPanelConsumedOnDonor(panelKey)) {
      return false;
    }
    return true;
  }

  String _panelLabelForKey(String panelKey) {
    for (final ProductionStageRejectionPanel panel in _panelDefinitions) {
      if (_normalizePanelKey(panel.panelCode) == panelKey) {
        return panel.panelName.trim().isNotEmpty
            ? panel.panelName
            : panel.panelCode;
      }
    }
    return panelKey.replaceAll('_', ' ');
  }

  String _normalizePanelKey(String? value) {
    return value?.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '_') ??
        '';
  }

  Future<List<_ProductStageFlowOption>> _loadStageOptions({
    required String productId,
  }) async {
    final List<ProductProductionStage> flows =
        await (_database.select(_database.productProductionStages)..where(
              ($ProductProductionStagesTable table) =>
                  table.productId.equals(productId),
            ))
            .get();
    flows.sort(
      (ProductProductionStage left, ProductProductionStage right) =>
          left.sortOrder.compareTo(right.sortOrder),
    );
    final Set<String> stageIds = flows
        .map((ProductProductionStage row) => row.stageId)
        .toSet();
    final List<ProductionStage> stages = stageIds.isEmpty
        ? const <ProductionStage>[]
        : await (_database.select(_database.productionStages)..where(
                ($ProductionStagesTable table) => table.id.isIn(stageIds),
              ))
            .get();
    final Map<String, ProductionStage> stagesById = <String, ProductionStage>{
      for (final ProductionStage row in stages) row.id: row,
    };
    return flows
        .map(
          (ProductProductionStage row) =>
              _ProductStageFlowOption.fromLocalRow(row, stagesById[row.stageId]),
        )
        .where((_ProductStageFlowOption option) => option.isActive)
        .toList(growable: false);
  }

  Set<String> _initialStageSelection(List<_ProductStageFlowOption> stages) {
    if (stages.isEmpty) {
      return <String>{};
    }

    final String sourceKey = _normalizeStageKey(
      widget.item.sourceStageCode ?? widget.item.sourceStageName,
    );
    final int sourceIndex = stages.indexWhere((_ProductStageFlowOption option) {
      return _normalizeStageKey(option.code) == sourceKey ||
          _normalizeStageKey(option.name) == sourceKey;
    });

    if (sourceIndex >= 0) {
      return stages
          .skip(sourceIndex)
          .map((_ProductStageFlowOption option) => option.id)
          .toSet();
    }

    return stages
        .where((_ProductStageFlowOption option) => option.isRequired)
        .map((_ProductStageFlowOption option) => option.id)
        .toSet();
  }

  String _normalizeStageKey(String? value) {
    return value?.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '') ?? '';
  }

  List<String> get _orderedSelectedStageIds => _stageOptions
      .where(
        (_ProductStageFlowOption option) =>
            _selectedStageIds.contains(option.id),
      )
      .map((_ProductStageFlowOption option) => option.id)
      .toList(growable: false);

  _ProductStageFlowOption? get _returnStageOption {
    for (final _ProductStageFlowOption option in _stageOptions) {
      if (_selectedStageIds.contains(option.id)) {
        return option;
      }
    }
    return null;
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    final ProductionRejectedItem? donor = _selectedDonor;
    if (widget.item.status.trim().toLowerCase() != 'rejected') {
      setState(() {
        _inlineError = 'The primary item must still be in rejected review.';
      });
      return;
    }
    if (donor == null) {
      setState(() {
        _inlineError = 'Select a donor item to continue.';
      });
      return;
    }
    if (donor.status.trim().toLowerCase() != 'rejected') {
      setState(() {
        _inlineError = 'The donor item must still be rejected.';
      });
      return;
    }
    if (donor.productId != widget.item.productId) {
      setState(() {
        _inlineError = 'The donor item must belong to the same product.';
      });
      return;
    }
    if (_selectedDonorPanelKeys.isEmpty) {
      setState(() {
        _inlineError = 'Select at least one donor panel to repair this item.';
      });
      return;
    }
    final List<String> unresolvedPanelKeys = _primaryRejectedKeys
        .where((String key) => !_selectedDonorPanelKeys.contains(key))
        .toList(growable: false);
    if (unresolvedPanelKeys.isNotEmpty) {
      final String unresolvedPanels = unresolvedPanelKeys
          .map(_panelLabelForKey)
          .join(', ');
      setState(() {
        _inlineError =
            'Still unresolved: $unresolvedPanels. Select donor replacements for every damaged panel before combining.';
      });
      return;
    }
    final List<String> requiredStageIds = _orderedSelectedStageIds;
    if (requiredStageIds.isEmpty) {
      setState(() {
        _inlineError =
            'Select at least one stage the recovered item still needs.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _inlineError = null;
    });

    try {
      final String message = await _productionOrderService.combineRejectedItems(
        primaryProductionItemId: widget.item.id,
        donorProductionItemId: donor.id,
        donorPanelKeys: _panelDefinitions
            .where((ProductionStageRejectionPanel panel) {
              return _selectedDonorPanelKeys.contains(
                _normalizePanelKey(panel.panelCode),
              );
            })
            .map(
              (ProductionStageRejectionPanel panel) =>
                  panel.id.trim().isNotEmpty ? panel.id : panel.panelCode,
            )
            .toList(growable: false),
        returnStageId: requiredStageIds.first,
        requiredStageIds: requiredStageIds,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(message);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSubmitting = false;
        _inlineError = error is StateError
            ? error.message
            : 'Unable to combine these rejected items right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget content = Column(
      children: <Widget>[
        _buildHeader(context),
        Expanded(
          child: _isLoading
              ? const Center(child: BrandedLoadingIndicator())
              : SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    widget.useCompactLayout ? 18 : 24,
                    0,
                    widget.useCompactLayout ? 18 : 24,
                    24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _buildPrimarySummary(context),
                      const SizedBox(height: 14),
                      _buildDonorSection(context),
                      const SizedBox(height: 14),
                      _buildPreviewSection(context),
                      const SizedBox(height: 14),
                      _buildStagesSection(context),
                      if (_inlineError != null) ...<Widget>[
                        const SizedBox(height: 14),
                        _buildInlineError(context, _inlineError!),
                      ],
                    ],
                  ),
                ),
        ),
        _buildFooter(context),
      ],
    );

    if (widget.useCompactLayout) {
      return Material(
        color: context.shellCanvasColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: content,
      );
    }

    return Material(color: context.shellCanvasColor, child: content);
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        widget.useCompactLayout ? 18 : 24,
        widget.useCompactLayout ? 18 : 22,
        widget.useCompactLayout ? 18 : 24,
        16,
      ),
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        border: Border(bottom: BorderSide(color: context.shellBorderColor)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Combine rejected items',
                  style: context.theme.textTheme.headlineSmall?.copyWith(
                    color: context.shellPrimaryTextColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Select a donor item to receive all problem panels. The primary item becomes the recovered clean item and returns to the first checked stage.',
                  style: context.theme.textTheme.bodyMedium?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Close',
          ),
        ],
      ),
    );
  }

  Widget _buildPrimarySummary(BuildContext context) {
    final List<_SummaryField> fields = <_SummaryField>[
      _SummaryField(label: 'PO number', value: widget.item.poNumber),
      _SummaryField(
        label: 'Unit number',
        value: widget.item.unitNumber?.toString() ?? '-',
      ),
      _SummaryField(label: 'Product name', value: widget.item.productName),
      _SummaryField(
        label: 'Current size / variant',
        value: widget.item.variantLabel.trim().isNotEmpty
            ? widget.item.variantLabel
            : widget.item.sizeName ?? widget.item.sizePrefix ?? '-',
      ),
      _SummaryField(
        label: 'Source stage',
        value:
            widget.item.sourceStageName ?? widget.item.sourceStageCode ?? '-',
      ),
      _SummaryField(
        label: 'Rejection reason',
        value: widget.item.rejectReason?.trim().isNotEmpty == true
            ? widget.item.rejectReason!
            : 'No rejection reason provided',
      ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 14,
        children: fields
            .map((_SummaryField field) {
              return SizedBox(
                width: widget.useCompactLayout ? double.infinity : 220,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      field.label,
                      style: context.theme.textTheme.labelSmall?.copyWith(
                        color: context.shellMutedTextColor,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      field.value,
                      style: context.theme.textTheme.titleSmall?.copyWith(
                        color: context.shellPrimaryTextColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            })
            .toList(growable: false),
      ),
    );
  }

  Widget _buildDonorSection(BuildContext context) {
    final List<ProductionRejectedItem> donors = _filteredDonors;

    return _buildMonoSection(
      context,
      title: 'Item to combine with',
      subtitle:
          'Search compatible units from the same product that are still pending review.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search compatible units...',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: context.shellCanvasColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: context.shellBorderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: context.shellBorderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: context.shellAccentColor),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (donors.isEmpty)
            Text(
              'No compatible donor items are available.',
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.shellMutedTextColor,
              ),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: widget.useCompactLayout ? 280 : 240,
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: donors.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (BuildContext context, int index) {
                  final ProductionRejectedItem donor = donors[index];
                  final bool selected = _selectedDonor?.id == donor.id;
                  final int totalPanels = _panelDefinitions.length;
                  final int consumedPanels = _consumedPanelKeysFor(
                    donor,
                  ).length;
                  final int rejectedPanels = _rejectedPanelKeysFor(
                    donor,
                  ).length;
                  final int cleanPanels = math.max(
                    totalPanels - consumedPanels - rejectedPanels,
                    0,
                  );
                  return InkWell(
                    onTap: _isSubmitting
                        ? null
                        : () {
                            setState(() {
                              _selectedDonor = donor;
                              _selectedDonorPanelKeys = <String>{};
                              _inlineError = null;
                            });
                          },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: selected
                            ? context.shellPanelColor
                            : context.shellCanvasColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? context.shellAccentColor
                              : context.shellBorderColor,
                          width: selected ? 1.4 : 1,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected
                                    ? context.shellAccentColor
                                    : context.shellBorderColor,
                                width: selected ? 6 : 2,
                              ),
                              color: context.shellCanvasColor,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Unit ${donor.unitNumber ?? '-'} • ${donor.variantLabel}',
                                  style: context.theme.textTheme.titleSmall
                                      ?.copyWith(
                                        color: context.shellPrimaryTextColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  donor.productName,
                                  style: context.theme.textTheme.bodyMedium
                                      ?.copyWith(
                                        color: context.shellMutedTextColor,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: <Widget>[
                                    _MonoBadge(
                                      label:
                                          donor.rejectReason
                                                  ?.trim()
                                                  .isNotEmpty ==
                                              true
                                          ? donor.rejectReason!
                                          : 'No rejection reason',
                                    ),
                                    _MonoBadge(
                                      label:
                                          '$cleanPanels clean / $totalPanels panels',
                                    ),
                                    if (donor.rejectedPanels.isNotEmpty)
                                      _MonoBadge(
                                        label:
                                            'Rejected: ${donor.rejectedPanels.join(', ')}',
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPreviewSection(BuildContext context) {
    final Widget recoveredCard = _buildPanelPreviewCard(
      context,
      title: 'Recovered after combine',
      unitLabel: 'Unit ${widget.item.unitNumber ?? '-'}',
      subtitle:
          'Problem panels must be replaced by clean donor panels before submit.',
      isRecovered: true,
    );
    final Widget donorCard = _buildPanelPreviewCard(
      context,
      title: 'Donor after combine',
      unitLabel: _selectedDonor == null
          ? 'Select a donor item'
          : 'Unit ${_selectedDonor!.unitNumber ?? '-'}',
      subtitle:
          'Tap clean donor panels to fill the matching rejected slots on the recovered item.',
      isRecovered: false,
    );

    return widget.useCompactLayout
        ? Column(
            children: <Widget>[
              recoveredCard,
              const SizedBox(height: 12),
              donorCard,
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: recoveredCard),
              const SizedBox(width: 12),
              Expanded(child: donorCard),
            ],
          );
  }

  Widget _buildPanelPreviewCard(
    BuildContext context, {
    required String title,
    required String unitLabel,
    required String subtitle,
    required bool isRecovered,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: context.theme.textTheme.titleMedium?.copyWith(
              color: context.shellPrimaryTextColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            unitLabel,
            style: context.theme.textTheme.labelMedium?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: context.theme.textTheme.bodySmall?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _panelDefinitions
                .map((ProductionStageRejectionPanel panel) {
                  final String panelKey = _normalizePanelKey(panel.panelCode);
                  return _buildPanelTile(
                    context,
                    panel: panel,
                    panelKey: panelKey,
                    isRecovered: isRecovered,
                  );
                })
                .toList(growable: false),
          ),
        ],
      ),
    );
  }

  Widget _buildPanelTile(
    BuildContext context, {
    required ProductionStageRejectionPanel panel,
    required String panelKey,
    required bool isRecovered,
  }) {
    final bool isProblem = _isPanelRejectedOnPrimary(panelKey);
    final bool isSelected = _isPanelSelected(panelKey);
    final bool isRejectedOnDonor = _isPanelRejectedOnDonor(panelKey);
    final bool isConsumedOnDonor = _isPanelConsumedOnDonor(panelKey);
    final bool isSelectable = _isPanelSelectableFromDonor(panelKey);

    Color backgroundColor = context.shellPanelMutedColor;
    Color foregroundColor = context.shellPrimaryTextColor;
    Color borderColor = context.shellBorderColor;
    String stateLabel = 'Clean';
    VoidCallback? onTap;

    if (isRecovered) {
      if (isProblem && !isSelected) {
        backgroundColor = context.theme.colorScheme.errorContainer;
        foregroundColor = context.theme.colorScheme.onErrorContainer;
        borderColor = context.theme.colorScheme.error;
        stateLabel = 'Problem';
      } else if (isProblem && isSelected) {
        backgroundColor = context.shellPanelColor;
        foregroundColor = context.shellPrimaryTextColor;
        borderColor = context.shellAccentColor;
        stateLabel = 'Resolved';
      } else {
        stateLabel = 'Clean';
      }
    } else {
      if (isRejectedOnDonor) {
        backgroundColor = context.theme.colorScheme.errorContainer;
        foregroundColor = context.theme.colorScheme.onErrorContainer;
        borderColor = context.theme.colorScheme.error;
        stateLabel = 'Rejected';
      } else if (isConsumedOnDonor) {
        backgroundColor = context.shellPanelMutedColor;
        foregroundColor = context.shellMutedTextColor;
        borderColor = context.shellBorderColor;
        stateLabel = 'Used';
      } else if (isSelected) {
        backgroundColor = context.shellPanelColor;
        foregroundColor = context.shellPrimaryTextColor;
        borderColor = context.shellAccentColor;
        stateLabel = 'Selected';
      } else if (isSelectable) {
        backgroundColor = context.shellCanvasColor;
        foregroundColor = context.shellPrimaryTextColor;
        borderColor = context.shellAccentColor;
        stateLabel = 'Tap to swap';
        onTap = _isSubmitting
            ? null
            : () {
                setState(() {
                  if (_selectedDonorPanelKeys.contains(panelKey)) {
                    _selectedDonorPanelKeys.remove(panelKey);
                  } else {
                    _selectedDonorPanelKeys.add(panelKey);
                  }
                  _inlineError = null;
                });
              };
      } else {
        backgroundColor = context.shellPanelMutedColor;
        foregroundColor = context.shellMutedTextColor;
        borderColor = context.shellBorderColor;
        stateLabel = _isPanelRejectedOnPrimary(panelKey)
            ? 'Unavailable'
            : 'Not needed';
      }
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: widget.useCompactLayout ? 140 : 154,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: isSelected ? 1.4 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              panel.panelName,
              style: context.theme.textTheme.titleSmall?.copyWith(
                color: foregroundColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              panel.panelCode,
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: foregroundColor.withValues(alpha: 0.78),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isProblem && !isSelected
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.black.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                stateLabel,
                style: context.theme.textTheme.labelSmall?.copyWith(
                  color: foregroundColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStagesSection(BuildContext context) {
    final _ProductStageFlowOption? returnStage = _returnStageOption;

    return _buildMonoSection(
      context,
      title: 'Stages still needed',
      subtitle:
          'The first checked stage in product order becomes the return stage. At least one stage is required.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (_stageOptions.isEmpty)
            Text(
              'No production stage flow is configured for this product.',
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.theme.colorScheme.error,
              ),
            )
          else
            ..._stageOptions.map((_ProductStageFlowOption option) {
              final bool isSelected = _selectedStageIds.contains(option.id);
              final bool isReturnStage =
                  returnStage != null && returnStage.id == option.id;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? context.shellCanvasColor
                      : context.shellPanelMutedColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isReturnStage
                        ? context.shellAccentColor
                        : context.shellBorderColor,
                  ),
                ),
                child: CheckboxListTile(
                  value: isSelected,
                  onChanged: _isSubmitting
                      ? null
                      : (bool? value) {
                          setState(() {
                            if (value ?? false) {
                              _selectedStageIds.add(option.id);
                            } else {
                              _selectedStageIds.remove(option.id);
                            }
                            _inlineError = null;
                          });
                        },
                  title: Text(
                    option.name,
                    style: context.theme.textTheme.titleSmall?.copyWith(
                      color: context.shellPrimaryTextColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Row(
                    children: <Widget>[
                      if (isReturnStage)
                        const _MonoBadge(label: 'Return stage', filled: true),
                      if (option.isRequired) ...<Widget>[
                        if (isReturnStage) const SizedBox(width: 8),
                        const _MonoBadge(label: 'Required'),
                      ],
                    ],
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                ),
              );
            }),
          const SizedBox(height: 6),
          Text(
            returnStage == null
                ? 'Select at least one return stage.'
                : 'Return stage: ${returnStage.name}',
            style: context.theme.textTheme.bodyMedium?.copyWith(
              color: returnStage == null
                  ? context.theme.colorScheme.error
                  : context.shellMutedTextColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInlineError(BuildContext context, String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        style: context.theme.textTheme.bodyMedium?.copyWith(
          color: context.theme.colorScheme.onErrorContainer,
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          widget.useCompactLayout ? 18 : 24,
          14,
          widget.useCompactLayout ? 18 : 24,
          widget.useCompactLayout ? 18 : 22,
        ),
        decoration: BoxDecoration(
          color: context.shellPanelColor,
          border: Border(top: BorderSide(color: context.shellBorderColor)),
        ),
        child: Row(
          children: <Widget>[
            TextButton(
              onPressed: _isSubmitting
                  ? null
                  : () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            const Spacer(),
            FilledButton(
              onPressed: _isSubmitting ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: context.shellAccentColor,
                foregroundColor: context.isDarkMode
                    ? Colors.black
                    : Colors.white,
              ),
              child: _isSubmitting
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text('Combining...'),
                      ],
                    )
                  : const Text('Combine and send to stage'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonoSection(
    BuildContext context, {
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: context.theme.textTheme.titleMedium?.copyWith(
              color: context.shellPrimaryTextColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: context.theme.textTheme.bodyMedium?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _ResizeRejectedItemDialog extends StatefulWidget {
  const _ResizeRejectedItemDialog({
    required this.item,
    required this.useCompactLayout,
  });

  final ProductionRejectedItem item;
  final bool useCompactLayout;

  @override
  State<_ResizeRejectedItemDialog> createState() =>
      _ResizeRejectedItemDialogState();
}

class _ResizeRejectedItemDialogState extends State<_ResizeRejectedItemDialog> {
  static const List<String> _sizeRankOrder = <String>[
    'XXS',
    'XS',
    'S',
    'M',
    'L',
    'XL',
    'XXL',
    'XXXL',
    'XXXXL',
  ];

  late final AppLocalDatabase _database;
  late final ProductionOrderService _productionOrderService;
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _inlineError;
  List<_ResizeVariantOption> _variantOptions = const <_ResizeVariantOption>[];
  List<_ProductStageFlowOption> _stageOptions =
      const <_ProductStageFlowOption>[];
  String? _selectedVariantId;
  Set<String> _selectedStageIds = <String>{};

  @override
  void initState() {
    super.initState();
    _database = getIt<AppLocalDatabase>();
    _productionOrderService = getIt<ProductionOrderService>();
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    final String? productId = widget.item.productId;
    final String? sourceVariantId = widget.item.productVariantId;
    if (productId == null ||
        productId.trim().isEmpty ||
        sourceVariantId == null ||
        sourceVariantId.trim().isEmpty) {
      setState(() {
        _isLoading = false;
        _inlineError =
            'This rejected item is missing product information for resize.';
      });
      return;
    }

    final int? currentSizeRank = _sizeRankForLabel(
      widget.item.sizePrefix ?? widget.item.sizeName,
    );
    if (currentSizeRank == null) {
      setState(() {
        _isLoading = false;
        _inlineError =
            'Current size is not mapped in the resize rank order yet.';
      });
      return;
    }

    try {
      final List<Object> results = await Future.wait<Object>(<Future<Object>>[
        _loadVariantOptions(
          productId: productId,
          sourceVariantId: sourceVariantId,
          currentSizeRank: currentSizeRank,
        ),
        _loadStageOptions(productId: productId),
      ]);
      if (!mounted) {
        return;
      }

      final List<_ResizeVariantOption> variants =
          results[0] as List<_ResizeVariantOption>;
      final List<_ProductStageFlowOption> stages =
          results[1] as List<_ProductStageFlowOption>;
      final Set<String> initialStageIds = _initialStageSelection(stages);

      setState(() {
        _variantOptions = variants;
        _stageOptions = stages;
        _selectedVariantId = variants.isNotEmpty ? variants.first.id : null;
        _selectedStageIds = initialStageIds;
        _isLoading = false;
        if (variants.isEmpty) {
          _inlineError =
              'No smaller active variants are available for this product.';
        } else if (stages.isEmpty) {
          _inlineError =
              'No product stage flow is configured for this product.';
        }
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        _inlineError = error is StateError
            ? error.message
            : 'Unable to load resize options right now.';
      });
    }
  }

  Future<List<_ResizeVariantOption>> _loadVariantOptions({
    required String productId,
    required String sourceVariantId,
    required int currentSizeRank,
  }) async {
    final ProductVariant? sourceVariant =
        await (_database.select(_database.productVariants)..where(
              ($ProductVariantsTable table) => table.id.equals(sourceVariantId),
            ))
            .getSingleOrNull();
    if (sourceVariant == null) {
      throw StateError('The current product variant is not available offline.');
    }

    final String sourceColor = sourceVariant.color.trim().toLowerCase();
    final List<ProductVariant> rows =
        await (_database.select(_database.productVariants)..where(
              ($ProductVariantsTable table) => table.productId.equals(productId),
            ))
            .get();
    rows.removeWhere((ProductVariant row) => !row.isActive);
    rows.sort((ProductVariant left, ProductVariant right) => left.sku.compareTo(right.sku));

    return rows
        .map(_ResizeVariantOption.fromLocalRow)
        .where((_ResizeVariantOption option) {
          if (option.id == sourceVariantId) {
            return false;
          }
          if (option.color.trim().toLowerCase() != sourceColor) {
            return false;
          }
          final int? rank = _sizeRankForLabel(
            option.sizePrefix ?? option.sizeName,
          );
          return rank != null && rank < currentSizeRank;
        })
        .toList(growable: false);
  }

  Future<List<_ProductStageFlowOption>> _loadStageOptions({
    required String productId,
  }) async {
    final List<ProductProductionStage> flows =
        await (_database.select(_database.productProductionStages)..where(
              ($ProductProductionStagesTable table) =>
                  table.productId.equals(productId),
            ))
            .get();
    flows.sort(
      (ProductProductionStage left, ProductProductionStage right) =>
          left.sortOrder.compareTo(right.sortOrder),
    );
    final Set<String> stageIds = flows
        .map((ProductProductionStage row) => row.stageId)
        .toSet();
    final List<ProductionStage> stages = stageIds.isEmpty
        ? const <ProductionStage>[]
        : await (_database.select(_database.productionStages)..where(
                ($ProductionStagesTable table) => table.id.isIn(stageIds),
              ))
            .get();
    final Map<String, ProductionStage> stagesById = <String, ProductionStage>{
      for (final ProductionStage row in stages) row.id: row,
    };
    return flows
        .map(
          (ProductProductionStage row) =>
              _ProductStageFlowOption.fromLocalRow(row, stagesById[row.stageId]),
        )
        .where((_ProductStageFlowOption option) => option.isActive)
        .toList(growable: false);
  }

  Set<String> _initialStageSelection(List<_ProductStageFlowOption> stages) {
    if (stages.isEmpty) {
      return <String>{};
    }

    final String sourceKey = _normalizeStageKey(
      widget.item.sourceStageCode ?? widget.item.sourceStageName,
    );
    final int sourceIndex = stages.indexWhere((_ProductStageFlowOption option) {
      return _normalizeStageKey(option.code) == sourceKey ||
          _normalizeStageKey(option.name) == sourceKey;
    });

    if (sourceIndex >= 0) {
      return stages
          .skip(sourceIndex)
          .map((_ProductStageFlowOption option) => option.id)
          .toSet();
    }

    return stages
        .where((_ProductStageFlowOption option) => option.isRequired)
        .map((_ProductStageFlowOption option) => option.id)
        .toSet();
  }

  int? _sizeRankForLabel(String? label) {
    final String normalized = label?.trim().toUpperCase() ?? '';
    if (normalized.isEmpty) {
      return null;
    }
    final int index = _sizeRankOrder.indexOf(normalized);
    return index >= 0 ? index : null;
  }

  String _normalizeStageKey(String? value) {
    return value?.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '') ?? '';
  }

  List<String> get _orderedSelectedStageIds => _stageOptions
      .where(
        (_ProductStageFlowOption option) =>
            _selectedStageIds.contains(option.id),
      )
      .map((_ProductStageFlowOption option) => option.id)
      .toList(growable: false);

  _ProductStageFlowOption? get _returnStageOption {
    for (final _ProductStageFlowOption option in _stageOptions) {
      if (_selectedStageIds.contains(option.id)) {
        return option;
      }
    }
    return null;
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }

    final String? variantId = _selectedVariantId;
    final List<String> requiredStageIds = _orderedSelectedStageIds;
    if (variantId == null || variantId.trim().isEmpty) {
      setState(() {
        _inlineError = 'Choose a smaller size before sending this item back.';
      });
      return;
    }
    if (requiredStageIds.isEmpty) {
      setState(() {
        _inlineError = 'Select at least one stage this item still needs.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _inlineError = null;
    });

    try {
      final String message = await _productionOrderService.resizeRejectedItem(
        productionItemId: widget.item.id,
        targetProductVariantId: variantId,
        returnStageId: requiredStageIds.first,
        requiredStageIds: requiredStageIds,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(message);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSubmitting = false;
        _inlineError = error is StateError
            ? error.message
            : 'Unable to resize this rejected item right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget content = Column(
      children: <Widget>[
        _buildHeader(context),
        Expanded(
          child: _isLoading
              ? const Center(child: BrandedLoadingIndicator())
              : SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    widget.useCompactLayout ? 20 : 28,
                    0,
                    widget.useCompactLayout ? 20 : 28,
                    24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _buildSummaryCard(context),
                      const SizedBox(height: 18),
                      _buildVariantSection(context),
                      const SizedBox(height: 18),
                      _buildStagesSection(context),
                      if (_inlineError != null) ...<Widget>[
                        const SizedBox(height: 18),
                        _buildInlineError(context, _inlineError!),
                      ],
                    ],
                  ),
                ),
        ),
        _buildFooter(context),
      ],
    );

    if (widget.useCompactLayout) {
      return Material(
        color: context.shellCanvasColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: content,
      );
    }

    return Material(color: context.shellCanvasColor, child: content);
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        widget.useCompactLayout ? 20 : 28,
        widget.useCompactLayout ? 18 : 24,
        widget.useCompactLayout ? 20 : 28,
        18,
      ),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        border: Border(bottom: BorderSide(color: context.shellBorderColor)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Resize / mutate rejected item',
                  style: context.theme.textTheme.headlineSmall?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Pick the smaller size to recover this item into, then choose the stages it still needs. The first checked stage becomes the return queue.',
                  style: context.theme.textTheme.bodyMedium?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          IconButton(
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Close',
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(BuildContext context) {
    final List<_SummaryField> fields = <_SummaryField>[
      _SummaryField(label: 'PO number', value: widget.item.poNumber),
      _SummaryField(
        label: 'Unit number',
        value: widget.item.unitNumber?.toString() ?? '-',
      ),
      _SummaryField(label: 'Product name', value: widget.item.productName),
      _SummaryField(
        label: 'Current size',
        value: widget.item.sizeName ?? widget.item.sizePrefix ?? '-',
      ),
      if (widget.item.sku.trim().isNotEmpty)
        _SummaryField(label: 'SKU', value: widget.item.sku),
      if ((widget.item.sourceStageName ?? widget.item.sourceStageCode ?? '')
          .trim()
          .isNotEmpty)
        _SummaryField(
          label: 'Source stage',
          value:
              widget.item.sourceStageName ?? widget.item.sourceStageCode ?? '',
        ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 14,
        children: fields
            .map((_SummaryField field) {
              return SizedBox(
                width: widget.useCompactLayout ? double.infinity : 220,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      field.label,
                      style: context.theme.textTheme.labelMedium?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      field.value,
                      style: context.theme.textTheme.titleSmall?.copyWith(
                        color: context.shellPrimaryTextColor,
                      ),
                    ),
                  ],
                ),
              );
            })
            .toList(growable: false),
      ),
    );
  }

  Widget _buildVariantSection(BuildContext context) {
    return _DialogSection(
      title: 'Downgrade size',
      subtitle:
          'Only active variants from the same product with a smaller size rank are available.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DropdownButtonFormField<String>(
            key: ValueKey<String?>(_selectedVariantId),
            initialValue: _selectedVariantId,
            items: _variantOptions
                .map((_ResizeVariantOption option) {
                  return DropdownMenuItem<String>(
                    value: option.id,
                    child: Text(option.label),
                  );
                })
                .toList(growable: false),
            onChanged: _isSubmitting || _variantOptions.isEmpty
                ? null
                : (String? value) {
                    setState(() {
                      _selectedVariantId = value;
                      _inlineError = null;
                    });
                  },
            decoration: const InputDecoration(
              labelText: 'Target variant',
              hintText: 'Choose the smaller size to recover into',
            ),
          ),
          if (_variantOptions.isEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              'No smaller active sizes are currently available for this product.',
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.theme.colorScheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStagesSection(BuildContext context) {
    final _ProductStageFlowOption? returnStage = _returnStageOption;

    return _DialogSection(
      title: 'Stages still needed',
      subtitle:
          'The checked stages stay in product order. The first checked stage becomes the return queue.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (_stageOptions.isEmpty)
            Text(
              'No production stage flow is configured for this product.',
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.theme.colorScheme.error,
              ),
            )
          else
            ..._stageOptions.map((_ProductStageFlowOption option) {
              final bool isSelected = _selectedStageIds.contains(option.id);
              final bool isReturnStage =
                  returnStage != null && returnStage.id == option.id;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? context.shellPanelColor
                      : context.shellCanvasColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isReturnStage
                        ? context.shellAccentColor
                        : context.shellBorderColor,
                  ),
                ),
                child: CheckboxListTile(
                  value: isSelected,
                  onChanged: _isSubmitting
                      ? null
                      : (bool? value) {
                          setState(() {
                            if (value ?? false) {
                              _selectedStageIds.add(option.id);
                            } else {
                              _selectedStageIds.remove(option.id);
                            }
                            _inlineError = null;
                          });
                        },
                  title: Text(
                    option.name,
                    style: context.theme.textTheme.titleSmall?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                  subtitle: Row(
                    children: <Widget>[
                      if (isReturnStage)
                        _StagePill(
                          label: 'Return queue',
                          backgroundColor: context.shellAccentColor,
                          foregroundColor: context.isDarkMode
                              ? Colors.black
                              : Colors.white,
                        ),
                      if (option.isRequired) ...<Widget>[
                        if (isReturnStage) const SizedBox(width: 8),
                        _StagePill(
                          label: 'Required',
                          backgroundColor: context.shellPanelMutedColor,
                          foregroundColor: context.shellPrimaryTextColor,
                        ),
                      ],
                    ],
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                ),
              );
            }),
          const SizedBox(height: 6),
          Text(
            returnStage == null
                ? 'Select at least one stage.'
                : 'Return queue: ${returnStage.name}',
            style: context.theme.textTheme.bodyMedium?.copyWith(
              color: returnStage == null
                  ? context.theme.colorScheme.error
                  : context.shellMutedTextColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInlineError(BuildContext context, String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        message,
        style: context.theme.textTheme.bodyMedium?.copyWith(
          color: context.theme.colorScheme.onErrorContainer,
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          widget.useCompactLayout ? 20 : 28,
          16,
          widget.useCompactLayout ? 20 : 28,
          widget.useCompactLayout ? 20 : 24,
        ),
        decoration: BoxDecoration(
          color: context.shellCanvasColor,
          border: Border(top: BorderSide(color: context.shellBorderColor)),
        ),
        child: Row(
          children: <Widget>[
            TextButton(
              onPressed: _isSubmitting
                  ? null
                  : () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            const Spacer(),
            FilledButton(
              onPressed: _isSubmitting ? null : _submit,
              child: _isSubmitting
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              context.theme.colorScheme.onPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text('Sending...'),
                      ],
                    )
                  : const Text('Send to selected stage'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecutRejectedItemDialog extends StatefulWidget {
  const _RecutRejectedItemDialog({
    required this.item,
    required this.useCompactLayout,
  });

  final ProductionRejectedItem item;
  final bool useCompactLayout;

  @override
  State<_RecutRejectedItemDialog> createState() =>
      _RecutRejectedItemDialogState();
}

class _RecutRejectedItemDialogState extends State<_RecutRejectedItemDialog> {
  late final AppLocalDatabase _database;
  late final ProductionOrderService _productionOrderService;
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _inlineError;
  List<_ProductStageFlowOption> _stageOptions =
      const <_ProductStageFlowOption>[];
  Set<String> _selectedStageIds = <String>{};

  @override
  void initState() {
    super.initState();
    _database = getIt<AppLocalDatabase>();
    _productionOrderService = getIt<ProductionOrderService>();
    _loadStageOptions();
  }

  Future<void> _loadStageOptions() async {
    final String? productId = widget.item.productId;
    if (productId == null || productId.trim().isEmpty) {
      setState(() {
        _isLoading = false;
        _inlineError = 'This rejected item is missing product information.';
      });
      return;
    }

    try {
      final List<ProductProductionStage> flows =
          await (_database.select(_database.productProductionStages)..where(
                ($ProductProductionStagesTable table) =>
                    table.productId.equals(productId),
              ))
              .get();
      flows.sort(
        (ProductProductionStage left, ProductProductionStage right) =>
            left.sortOrder.compareTo(right.sortOrder),
      );
      final Set<String> stageIds = flows
          .map((ProductProductionStage row) => row.stageId)
          .toSet();
      final List<ProductionStage> stageRows = stageIds.isEmpty
          ? const <ProductionStage>[]
          : await (_database.select(_database.productionStages)..where(
                  ($ProductionStagesTable table) => table.id.isIn(stageIds),
                ))
              .get();
      final Map<String, ProductionStage> stagesById = <String, ProductionStage>{
        for (final ProductionStage row in stageRows) row.id: row,
      };
      final List<_ProductStageFlowOption> stages = flows
          .map(
            (ProductProductionStage row) =>
                _ProductStageFlowOption.fromLocalRow(row, stagesById[row.stageId]),
          )
          .where((_ProductStageFlowOption option) => option.isActive)
          .toList(growable: false);

      if (!mounted) {
        return;
      }

      setState(() {
        _stageOptions = stages;
        _selectedStageIds = _initialStageSelection(stages);
        _isLoading = false;
        if (stages.isEmpty) {
          _inlineError = 'No product stage flow is configured for this item.';
        }
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        _inlineError = error is StateError
            ? error.message
            : 'Unable to load recut stages right now.';
      });
    }
  }

  Set<String> _initialStageSelection(List<_ProductStageFlowOption> stages) {
    if (stages.isEmpty) {
      return <String>{};
    }

    final String sourceKey = _normalizeStageKey(
      widget.item.sourceStageCode ?? widget.item.sourceStageName,
    );
    final int sourceIndex = stages.indexWhere((_ProductStageFlowOption option) {
      return _normalizeStageKey(option.code) == sourceKey ||
          _normalizeStageKey(option.name) == sourceKey;
    });

    if (sourceIndex >= 0) {
      return stages
          .take(sourceIndex + 1)
          .map((_ProductStageFlowOption option) => option.id)
          .toSet();
    }

    return stages
        .where((_ProductStageFlowOption option) => option.isRequired)
        .map((_ProductStageFlowOption option) => option.id)
        .toSet();
  }

  String _normalizeStageKey(String? value) {
    return value?.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '') ?? '';
  }

  List<String> get _orderedSelectedStageIds => _stageOptions
      .where(
        (_ProductStageFlowOption option) =>
            _selectedStageIds.contains(option.id),
      )
      .map((_ProductStageFlowOption option) => option.id)
      .toList(growable: false);

  _ProductStageFlowOption? get _returnStageOption {
    for (final _ProductStageFlowOption option in _stageOptions) {
      if (_selectedStageIds.contains(option.id)) {
        return option;
      }
    }
    return null;
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    if (widget.item.normalizedStatus != 'rejected') {
      setState(() {
        _inlineError = 'This item is no longer in rejected review.';
      });
      return;
    }

    final List<String> requiredStageIds = _orderedSelectedStageIds;
    if (requiredStageIds.isEmpty) {
      setState(() {
        _inlineError = 'Select at least one stage this item still needs.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _inlineError = null;
    });

    try {
      final String message = await _productionOrderService.recutRejectedItem(
        productionItemId: widget.item.id,
        returnStageId: requiredStageIds.first,
        requiredStageIds: requiredStageIds,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(message);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSubmitting = false;
        _inlineError = error is StateError
            ? error.message
            : 'Unable to return this item for recut right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<_SummaryField> summaryFields = <_SummaryField>[
      _SummaryField(label: 'PO number', value: widget.item.poNumber),
      _SummaryField(
        label: 'Unit number',
        value: widget.item.unitNumber?.toString() ?? '-',
      ),
      _SummaryField(label: 'Product name', value: widget.item.productName),
      _SummaryField(
        label: 'Variant',
        value: widget.item.variantLabel.trim().isEmpty
            ? '-'
            : widget.item.variantLabel,
      ),
      _SummaryField(
        label: 'Rejected from',
        value:
            widget.item.sourceStageName ?? widget.item.sourceStageCode ?? '-',
      ),
      _SummaryField(
        label: 'Reason',
        value: widget.item.rejectReason?.trim().isNotEmpty == true
            ? widget.item.rejectReason!
            : 'No rejection reason provided',
      ),
    ];

    final Widget content = Column(
      children: <Widget>[
        Container(
          padding: EdgeInsets.fromLTRB(
            widget.useCompactLayout ? 20 : 28,
            widget.useCompactLayout ? 18 : 24,
            widget.useCompactLayout ? 20 : 28,
            18,
          ),
          decoration: BoxDecoration(
            color: context.shellPanelMutedColor,
            border: Border(bottom: BorderSide(color: context.shellBorderColor)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Recut rejected item',
                      style: context.theme.textTheme.headlineSmall?.copyWith(
                        color: context.shellPrimaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Keep the same size and detail, then choose the stages that must happen again. The first checked stage becomes the return queue.',
                      style: context.theme.textTheme.bodyMedium?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              IconButton(
                onPressed: _isSubmitting
                    ? null
                    : () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Close',
              ),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: BrandedLoadingIndicator())
              : SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    widget.useCompactLayout ? 20 : 28,
                    0,
                    widget.useCompactLayout ? 20 : 28,
                    24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: context.shellPanelMutedColor,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: context.shellBorderColor),
                        ),
                        child: Wrap(
                          spacing: 16,
                          runSpacing: 14,
                          children: summaryFields
                              .map((_SummaryField field) {
                                return SizedBox(
                                  width: widget.useCompactLayout
                                      ? double.infinity
                                      : 220,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        field.label,
                                        style: context
                                            .theme
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellMutedTextColor,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        field.value,
                                        style: context
                                            .theme
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              color:
                                                  context.shellPrimaryTextColor,
                                            ),
                                      ),
                                    ],
                                  ),
                                );
                              })
                              .toList(growable: false),
                        ),
                      ),
                      const SizedBox(height: 18),
                      _DialogSection(
                        title: 'Stages still needed',
                        subtitle:
                            'Keep the checked stages in flow order. The first checked stage becomes the return queue.',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            if (_stageOptions.isEmpty)
                              Text(
                                'No production stage flow is configured for this product.',
                                style: context.theme.textTheme.bodyMedium
                                    ?.copyWith(
                                      color: context.theme.colorScheme.error,
                                    ),
                              )
                            else
                              ..._stageOptions.map((
                                _ProductStageFlowOption option,
                              ) {
                                final bool isSelected = _selectedStageIds
                                    .contains(option.id);
                                final bool isReturnStage =
                                    _returnStageOption?.id == option.id;
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? context.shellPanelColor
                                        : context.shellCanvasColor,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isReturnStage
                                          ? context.shellAccentColor
                                          : context.shellBorderColor,
                                    ),
                                  ),
                                  child: CheckboxListTile(
                                    value: isSelected,
                                    onChanged: _isSubmitting
                                        ? null
                                        : (bool? value) {
                                            setState(() {
                                              if (value ?? false) {
                                                _selectedStageIds.add(
                                                  option.id,
                                                );
                                              } else {
                                                _selectedStageIds.remove(
                                                  option.id,
                                                );
                                              }
                                              _inlineError = null;
                                            });
                                          },
                                    title: Text(
                                      option.name,
                                      style: context.theme.textTheme.titleSmall
                                          ?.copyWith(
                                            color:
                                                context.shellPrimaryTextColor,
                                          ),
                                    ),
                                    subtitle: Row(
                                      children: <Widget>[
                                        if (isReturnStage)
                                          _StagePill(
                                            label: 'Return queue',
                                            backgroundColor:
                                                context.shellAccentColor,
                                            foregroundColor: context.isDarkMode
                                                ? Colors.black
                                                : Colors.white,
                                          ),
                                        if (option.isRequired) ...<Widget>[
                                          if (isReturnStage)
                                            const SizedBox(width: 8),
                                          _StagePill(
                                            label: 'Required',
                                            backgroundColor:
                                                context.shellPanelMutedColor,
                                            foregroundColor:
                                                context.shellPrimaryTextColor,
                                          ),
                                        ],
                                      ],
                                    ),
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 4,
                                    ),
                                  ),
                                );
                              }),
                            const SizedBox(height: 6),
                            Text(
                              _returnStageOption == null
                                  ? 'Select at least one stage.'
                                  : 'Return queue: ${_returnStageOption!.name}',
                              style: context.theme.textTheme.bodyMedium
                                  ?.copyWith(
                                    color: _returnStageOption == null
                                        ? context.theme.colorScheme.error
                                        : context.shellMutedTextColor,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      if (_inlineError != null) ...<Widget>[
                        const SizedBox(height: 18),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: context.theme.colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            _inlineError!,
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.theme.colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              widget.useCompactLayout ? 20 : 28,
              16,
              widget.useCompactLayout ? 20 : 28,
              widget.useCompactLayout ? 20 : 24,
            ),
            decoration: BoxDecoration(
              color: context.shellCanvasColor,
              border: Border(top: BorderSide(color: context.shellBorderColor)),
            ),
            child: Row(
              children: <Widget>[
                TextButton(
                  onPressed: _isSubmitting
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  context.theme.colorScheme.onPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text('Sending...'),
                          ],
                        )
                      : const Text('Return for recut'),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    if (widget.useCompactLayout) {
      return Material(
        color: context.shellCanvasColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: content,
      );
    }

    return Material(color: context.shellCanvasColor, child: content);
  }
}

class _RejectedItemTimelineDialog extends StatefulWidget {
  const _RejectedItemTimelineDialog({required this.item});

  final ProductionRejectedItem item;

  @override
  State<_RejectedItemTimelineDialog> createState() =>
      _RejectedItemTimelineDialogState();
}

class _RejectedItemTimelineDialogState
    extends State<_RejectedItemTimelineDialog> {
  late final ProductionOrderService _productionOrderService;
  bool _isLoading = true;
  String? _errorMessage;
  List<ProductionItemTimelineEvent> _events =
      const <ProductionItemTimelineEvent>[];

  @override
  void initState() {
    super.initState();
    _productionOrderService = getIt<ProductionOrderService>();
    _loadTimeline();
  }

  Future<void> _loadTimeline() async {
    try {
      final List<ProductionItemTimelineEvent> events =
          await _productionOrderService.fetchProductionItemTimeline(
            productionItemId: widget.item.id,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _events = events;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage = error is StateError
            ? error.message
            : 'Unable to load this item timeline right now.';
      });
    }
  }

  String _eventTitle(ProductionItemTimelineEvent event) {
    final String type = event.eventType.trim().toLowerCase();
    if (type == 'rejected') {
      return 'Rejected';
    }
    if (type == 'stage_transition') {
      return 'Moved stage';
    }
    if (type == 'completed') {
      return 'Completed stage';
    }
    if (type.isEmpty) {
      return 'Timeline event';
    }
    return type
        .split(RegExp(r'[_\s]+'))
        .where((String part) => part.isNotEmpty)
        .map(
          (String part) =>
              '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  String _eventDescription(ProductionItemTimelineEvent event) {
    final String toStage = event.toStageName?.trim().isNotEmpty == true
        ? event.toStageName!.trim()
        : event.toStageCode?.trim() ?? '';
    final String fromStage = event.fromStageName?.trim().isNotEmpty == true
        ? event.fromStageName!.trim()
        : event.fromStageCode?.trim() ?? '';
    final List<String> parts = <String>[
      if (fromStage.isNotEmpty || toStage.isNotEmpty)
        fromStage.isNotEmpty && toStage.isNotEmpty
            ? '$fromStage -> $toStage'
            : (toStage.isNotEmpty ? toStage : fromStage),
      if (event.eventResult?.trim().isNotEmpty == true) event.eventResult!,
      if (event.reason?.trim().isNotEmpty == true) event.reason!,
    ];
    return parts.isEmpty ? 'No extra details recorded.' : parts.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final List<String> rejectedPanels = widget.item.rejectedPanels
        .where((String panel) => panel.trim().isNotEmpty)
        .toList(growable: false);

    return Material(
      color: context.shellCanvasColor,
      child: Column(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.fromLTRB(24, 22, 16, 16),
            decoration: BoxDecoration(
              color: context.shellPanelColor,
              border: Border(
                bottom: BorderSide(color: context.shellBorderColor),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Rejected item timeline',
                        style: context.theme.textTheme.headlineSmall?.copyWith(
                          color: context.shellPrimaryTextColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${widget.item.poNumber} • Unit ${widget.item.unitNumber ?? '-'} • ${widget.item.productName}',
                        style: context.theme.textTheme.bodyMedium?.copyWith(
                          color: context.shellMutedTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close',
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: BrandedLoadingIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _DialogSection(
                          title: 'Rejected panels',
                          subtitle:
                              'Panels linked to this rejected item are shown above the timeline.',
                          child: rejectedPanels.isEmpty
                              ? Text(
                                  'No rejected panels are currently recorded in the local snapshot.',
                                  style: context.theme.textTheme.bodyMedium
                                      ?.copyWith(
                                        color: context.shellMutedTextColor,
                                      ),
                                )
                              : Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: rejectedPanels
                                      .map(
                                        (String panel) =>
                                            _MiniCellBadge(label: panel),
                                      )
                                      .toList(growable: false),
                                ),
                        ),
                        const SizedBox(height: 18),
                        _DialogSection(
                          title: 'Timeline',
                          subtitle:
                              'Chronological stage events for this item from the local production cache.',
                          child: _errorMessage != null
                              ? Text(
                                  _errorMessage!,
                                  style: context.theme.textTheme.bodyMedium
                                      ?.copyWith(
                                        color: context.theme.colorScheme.error,
                                      ),
                                )
                              : _events.isEmpty
                              ? Text(
                                  'No stage events are cached yet for this item.',
                                  style: context.theme.textTheme.bodyMedium
                                      ?.copyWith(
                                        color: context.shellMutedTextColor,
                                      ),
                                )
                              : Column(
                                  children: _events
                                      .asMap()
                                      .entries
                                      .map((
                                        MapEntry<
                                          int,
                                          ProductionItemTimelineEvent
                                        >
                                        entry,
                                      ) {
                                        final ProductionItemTimelineEvent
                                        event = entry.value;
                                        return Container(
                                          margin: EdgeInsets.only(
                                            bottom:
                                                entry.key == _events.length - 1
                                                ? 0
                                                : 12,
                                          ),
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                            color: context.shellCanvasColor,
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            border: Border.all(
                                              color: context.shellBorderColor,
                                            ),
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Container(
                                                width: 34,
                                                height: 34,
                                                decoration: BoxDecoration(
                                                  color:
                                                      context.shellPanelColor,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: context
                                                        .shellBorderColor,
                                                  ),
                                                ),
                                                child: Icon(
                                                  Icons.timeline_rounded,
                                                  size: 18,
                                                  color:
                                                      context.shellAccentColor,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: <Widget>[
                                                    Text(
                                                      _eventTitle(event),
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
                                                      _formatDateTime(
                                                        event.createdAt,
                                                      ),
                                                      style: context
                                                          .theme
                                                          .textTheme
                                                          .labelMedium
                                                          ?.copyWith(
                                                            color: context
                                                                .shellMutedTextColor,
                                                          ),
                                                    ),
                                                    const SizedBox(height: 8),
                                                    Text(
                                                      _eventDescription(event),
                                                      style: context
                                                          .theme
                                                          .textTheme
                                                          .bodyMedium
                                                          ?.copyWith(
                                                            color: context
                                                                .shellPrimaryTextColor,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      })
                                      .toList(growable: false),
                                ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ResizeVariantOption {
  const _ResizeVariantOption({
    required this.id,
    required this.sku,
    required this.color,
    required this.sizePrefix,
    required this.sizeName,
  });

  final String id;
  final String sku;
  final String color;
  final String? sizePrefix;
  final String? sizeName;

  String get label {
    final String sizeLabel = sizePrefix?.trim().isNotEmpty == true
        ? sizePrefix!.trim()
        : sizeName?.trim().isNotEmpty == true
        ? sizeName!.trim()
        : 'Unknown size';
    return sku.trim().isEmpty ? sizeLabel : '$sizeLabel • $sku';
  }

  factory _ResizeVariantOption.fromLocalRow(ProductVariant row) {
    return _ResizeVariantOption(
      id: row.id,
      sku: row.sku,
      color: row.color,
      sizePrefix: row.size,
      sizeName: row.size,
    );
  }
}

class _ProductStageFlowOption {
  const _ProductStageFlowOption({
    required this.id,
    required this.code,
    required this.name,
    required this.sortOrder,
    required this.isRequired,
    required this.isActive,
  });

  final String id;
  final String code;
  final String name;
  final int sortOrder;
  final bool isRequired;
  final bool isActive;

  factory _ProductStageFlowOption.fromLocalRow(
    ProductProductionStage row,
    ProductionStage? stage,
  ) {
    return _ProductStageFlowOption(
      id: row.stageId,
      code: stage?.code ?? '',
      name: stage?.name ?? 'Stage',
      sortOrder: row.sortOrder,
      isRequired: row.isRequired,
      isActive: stage?.isActive ?? false,
    );
  }
}

class _DialogSection extends StatelessWidget {
  const _DialogSection({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: context.theme.textTheme.titleMedium?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: context.theme.textTheme.bodyMedium?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _StagePill extends StatelessWidget {
  const _StagePill({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: context.theme.textTheme.labelSmall?.copyWith(
          color: foregroundColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MonoBadge extends StatelessWidget {
  const _MonoBadge({required this.label, this.filled = false});

  final String label;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: filled ? context.shellAccentColor : context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: filled ? context.shellAccentColor : context.shellBorderColor,
        ),
      ),
      child: Text(
        label,
        style: context.theme.textTheme.labelSmall?.copyWith(
          color: filled
              ? (context.isDarkMode ? Colors.black : Colors.white)
              : context.shellPrimaryTextColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SummaryField {
  const _SummaryField({required this.label, required this.value});

  final String label;
  final String value;
}

String _formatDateTime(DateTime? value) {
  if (value == null) {
    return '-';
  }
  const List<String> months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final int hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
  final String minute = value.minute.toString().padLeft(2, '0');
  final String period = value.hour >= 12 ? 'PM' : 'AM';
  return '${months[value.month - 1]} ${value.day}, ${value.year} $hour:$minute $period';
}

String _compactText(
  String? value, {
  required String fallback,
  int maxLength = 52,
}) {
  final String normalized = value?.trim().replaceAll(RegExp(r'\s+'), ' ') ?? '';
  if (normalized.isEmpty) {
    return fallback;
  }
  if (normalized.length <= maxLength) {
    return normalized;
  }
  return '${normalized.substring(0, maxLength - 1)}...';
}
