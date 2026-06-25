import 'package:flutter/material.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/stain/0_data/models/stain_item.dart';
import 'package:production_inventory_system/features/stain/1_domain/services/stain_service.dart';

class StainWorkspaceScreenProvider extends StatelessWidget {
  const StainWorkspaceScreenProvider({required this.viewKey, super.key});

  final String viewKey;

  @override
  Widget build(BuildContext context) {
    return StainWorkspaceScreen(viewKey: viewKey);
  }
}

class StainWorkspaceScreen extends StatefulWidget {
  const StainWorkspaceScreen({required this.viewKey, super.key});

  final String viewKey;

  @override
  State<StainWorkspaceScreen> createState() => _StainWorkspaceScreenState();
}

class _StainWorkspaceScreenState extends State<StainWorkspaceScreen> {
  late final StainService _service;
  String? _lastWarehouseId;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;
  List<StainItem> _items = const <StainItem>[];

  @override
  void initState() {
    super.initState();
    _service = getIt<StainService>();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (_lastWarehouseId != warehouseId) {
      _lastWarehouseId = warehouseId;
      _loadItems();
    }
  }

  Future<void> _loadItems() async {
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null) {
      setState(() {
        _items = const <StainItem>[];
        _isLoading = false;
        _errorMessage = 'Select a warehouse first to view stain items.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final StainItemsLoadResult result = await _service.fetchStainItems(
        warehouseId: warehouseId,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _items = result.items;
        _isLoading = false;
        if (result.loadedFromCache && result.items.isEmpty) {
          _errorMessage =
              'Cached stain items are not available for this warehouse yet.';
        }
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _items = const <StainItem>[];
        _isLoading = false;
        _errorMessage = 'Unable to load stain items right now.';
      });
    }
  }

  Future<void> _handleReturnToStage(StainItem item) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Return To Stage'),
              content: Text(
                'Return unit ${item.unitNumber ?? '-'} to ${item.currentStageName?.trim().isNotEmpty == true ? item.currentStageName! : 'its source stage'}?',
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Return'),
                ),
              ],
            );
          },
        ) ??
        false;
    if (!confirmed || !mounted) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _service.returnItemFromStain(productionItemId: item.id);
      await _loadItems();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stain item returned to stage.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _handleRejectFromStain(StainItem item) async {
    final TextEditingController reasonController = TextEditingController();
    final String? reason = await showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Reject Stain Item'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Reject unit ${item.unitNumber ?? '-'} from stain handling.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonController,
                maxLength: 240,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Reason',
                  hintText: 'Optional rejection note',
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(reasonController.text.trim()),
              child: const Text('Reject'),
            ),
          ],
        );
      },
    );
    reasonController.dispose();
    if (reason == null || !mounted) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _service.rejectItemFromStain(
        productionItemId: item.id,
        reason: reason.isEmpty ? null : reason,
      );
      await _loadItems();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stain item rejected.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = AppSessionScope.of(context);
    final String warehouseName =
        session.selectedWarehouse?.name ?? 'No warehouse selected';
    final int withReasonCount = _items.where((StainItem item) {
      return item.reason?.trim().isNotEmpty == true;
    }).length;
    final int readyForQcCount = _items.where((StainItem item) {
      final String status = item.status.toLowerCase();
      return status.contains('ready') || status.contains('qc');
    }).length;

    return RefreshIndicator(
      onRefresh: _loadItems,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: <Widget>[
          _StainHero(
            warehouseName: warehouseName,
            itemCount: _items.length,
            onRefresh: _loadItems,
          ),
          const SizedBox(height: 20),
          Row(
            children: <Widget>[
              Expanded(
                child: _MetricCard(
                  label: 'Flagged Items',
                  value: '${_items.length}',
                  caption: 'Live stain workload for this warehouse',
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _MetricCard(
                  label: 'With Reason',
                  value: '$withReasonCount',
                  caption: 'Items with captured stain notes',
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _MetricCard(
                  label: 'Re-QC Related',
                  value: '$readyForQcCount',
                  caption: 'Items already in or near re-QC',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_errorMessage != null)
            _InfoPanel(message: _errorMessage!)
          else if (_items.isEmpty)
            const _InfoPanel(
              message:
                  'No stain items are currently assigned to this warehouse.',
            )
          else
            _StainItemsPanel(
              items: _items,
              isSaving: _isSaving,
              onReturnToStage: _handleReturnToStage,
              onRejectFromStain: _handleRejectFromStain,
            ),
        ],
      ),
    );
  }
}

class _StainHero extends StatelessWidget {
  const _StainHero({
    required this.warehouseName,
    required this.itemCount,
    required this.onRefresh,
  });

  final String warehouseName;
  final int itemCount;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: context.tokens.heroGradient,
        borderRadius: BorderRadius.circular(context.tokens.cardRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: context.shellPanelMutedColor,
                    borderRadius: BorderRadius.circular(
                      context.tokens.pillRadius,
                    ),
                    border: Border.all(color: context.shellBorderColor),
                  ),
                  child: Text(
                    'Production Stain',
                    style: context.theme.textTheme.labelLarge?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Stain items for $warehouseName',
                  style: context.theme.textTheme.displaySmall?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '$itemCount flagged item${itemCount == 1 ? '' : 's'} loaded from the stain workspace service.',
                  style: context.theme.textTheme.bodyLarge?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          IconButton.filledTonal(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.caption,
  });

  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.shellSoftTextColor,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: context.theme.textTheme.headlineMedium?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              caption,
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          style: context.theme.textTheme.bodyLarge?.copyWith(
            color: context.shellMutedTextColor,
          ),
        ),
      ),
    );
  }
}

class _StainItemsPanel extends StatelessWidget {
  const _StainItemsPanel({
    required this.items,
    required this.isSaving,
    required this.onReturnToStage,
    required this.onRejectFromStain,
  });

  final List<StainItem> items;
  final bool isSaving;
  final Future<void> Function(StainItem item) onReturnToStage;
  final Future<void> Function(StainItem item) onRejectFromStain;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            decoration: BoxDecoration(
              color: context.shellPanelMutedColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border(
                bottom: BorderSide(color: context.shellBorderColor),
              ),
            ),
            child: Text(
              'Stain Items',
              style: context.theme.textTheme.titleLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, _) =>
                Divider(height: 1, color: context.shellBorderColor),
            itemBuilder: (BuildContext context, int index) {
              final StainItem item = items[index];
              return Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      flex: 28,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.poNumber,
                            style: context.theme.textTheme.titleMedium
                                ?.copyWith(
                                  color: context.shellPrimaryTextColor,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${item.lineLabel} • Unit ${item.unitNumber ?? '-'}',
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellMutedTextColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.displayId,
                            style: context.theme.textTheme.bodySmall?.copyWith(
                              color: context.shellSoftTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 34,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.productName,
                            style: context.theme.textTheme.titleMedium
                                ?.copyWith(
                                  color: context.shellPrimaryTextColor,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.sku,
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellMutedTextColor,
                            ),
                          ),
                          if (item.reason != null) ...<Widget>[
                            const SizedBox(height: 6),
                            Text(
                              item.reason!,
                              style: context.theme.textTheme.bodySmall
                                  ?.copyWith(color: context.shellSoftTextColor),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 18,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _StatusPill(
                          label:
                              item.currentStageName?.trim().isNotEmpty == true
                              ? item.currentStageName!
                              : item.status,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 14,
                      child: Text(
                        _formatDateTime(item.taggedAt),
                        style: context.theme.textTheme.bodyMedium?.copyWith(
                          color: context.shellMutedTextColor,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 20,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.end,
                          children: <Widget>[
                            OutlinedButton(
                              onPressed: isSaving
                                  ? null
                                  : () => onReturnToStage(item),
                              child: const Text('Return'),
                            ),
                            FilledButton.tonal(
                              onPressed: isSaving
                                  ? null
                                  : () => onRejectFromStain(item),
                              child: const Text('Reject'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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

String _formatDateTime(DateTime? value) {
  if (value == null) {
    return 'No timestamp';
  }

  final DateTime local = value.toLocal();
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

  final String minute = local.minute.toString().padLeft(2, '0');
  return '${months[local.month - 1]} ${local.day}, ${local.year} ${local.hour}:$minute';
}
