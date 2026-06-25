import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/transfer/0_data/models/transfer_models.dart';
import 'package:production_inventory_system/features/transfer/1_domain/services/transfer_service.dart';

class TransferDetailScreenProvider extends StatelessWidget {
  const TransferDetailScreenProvider({required this.transferId, super.key});

  final String transferId;

  @override
  Widget build(BuildContext context) =>
      TransferDetailScreen(transferId: transferId);
}

class TransferDetailScreen extends StatefulWidget {
  const TransferDetailScreen({required this.transferId, super.key});

  final String transferId;

  @override
  State<TransferDetailScreen> createState() => _TransferDetailScreenState();
}

class _TransferDetailScreenState extends State<TransferDetailScreen> {
  TransferRequestDetail? _detail;
  bool _hasCachedSnapshot = false;
  bool _isLoading = true;
  final TextEditingController _notesController = TextEditingController();
  final Map<String, TextEditingController> _requestedQtyControllers =
      <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final TransferRequestDetailSnapshot snapshot =
          await getIt<TransferService>().fetchTransferDetail(
            transferId: widget.transferId,
          );
      if (!mounted) {
        return;
      }
      final TransferRequestDetail? detail = snapshot.detail;
      setState(() {
        _detail = detail;
        _hasCachedSnapshot = snapshot.hasCachedSnapshot;
        _notesController.text = detail?.notes ?? '';
        _requestedQtyControllers
          ..clear()
          ..addEntries(
            (detail?.items ?? const <TransferRequestItem>[]).map(
              (TransferRequestItem item) =>
                  MapEntry<String, TextEditingController>(
                    item.id,
                    TextEditingController(text: item.qtyRequested.toString()),
                  ),
            ),
          );
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _save() async {
    final TransferRequestDetail? detail = _detail;
    if (detail == null) {
      return;
    }

    final List<TransferRequestItem> nextItems = detail.items
        .map(
          (TransferRequestItem item) => TransferRequestItem(
            id: item.id,
            productVariantId: item.productVariantId,
            sku: item.sku,
            itemName: item.itemName,
            uom: item.uom,
            qtyRequested:
                int.tryParse(_requestedQtyControllers[item.id]?.text ?? '') ??
                item.qtyRequested,
            qtyApproved: item.qtyApproved,
            qtyDispatched: item.qtyDispatched,
            qtyReceived: item.qtyReceived,
            onHandInBulkAndPick: item.onHandInBulkAndPick,
            reservedForTransfer: item.reservedForTransfer,
          ),
        )
        .toList();

    await getIt<TransferService>().saveTransfer(
      fromWarehouseId: detail.fromWarehouseId,
      toWarehouseId: detail.toWarehouseId,
      transferId: detail.id,
      notes: _notesController.text,
      items: nextItems,
    );
    await _load();
  }

  Future<void> _confirmTransition(String toStatus, {String? note}) async {
    final bool confirm =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext context) => AlertDialog(
            title: Text('Move to $toStatus?'),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('No'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Yes'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirm) {
      return;
    }

    await getIt<TransferService>().transitionTransfer(
      transferId: widget.transferId,
      toStatus: toStatus,
      cancellationNote: note,
    );
    await _load();
  }

  Future<void> _approve() async {
    final TransferRequestDetail? detail = _detail;
    if (detail == null) {
      return;
    }

    final Map<String, TextEditingController> controllers =
        <String, TextEditingController>{
          for (final TransferRequestItem item in detail.items)
            item.id: TextEditingController(text: item.qtyRequested.toString()),
        };

    final bool confirm =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext context) => AlertDialog(
            title: const Text('Approve quantities'),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  children: detail.items
                      .map(
                        (TransferRequestItem item) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: TextField(
                            controller: controllers[item.id],
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: '${item.sku} approved',
                              helperText:
                                  'Requested ${item.qtyRequested}, available ${item.availableToTransfer}',
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Approve'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirm) {
      return;
    }

    final Map<String, int> approved = <String, int>{
      for (final TransferRequestItem item in detail.items)
        item.id: int.tryParse(controllers[item.id]!.text.trim()) ?? 0,
    };

    await getIt<TransferService>().approveTransfer(
      transferId: widget.transferId,
      approvedByItemId: approved,
    );
    await _load();
  }

  Future<void> _cancel() async {
    final TextEditingController noteController = TextEditingController();
    final bool confirm =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext context) => AlertDialog(
            title: const Text('Cancel transfer'),
            content: TextField(
              controller: noteController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Cancellation note (required)',
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('No'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Cancel transfer'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirm) {
      return;
    }

    if (noteController.text.trim().isEmpty) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cancellation note is required.')),
      );
      return;
    }

    await _confirmTransition('cancelled', note: noteController.text);
  }

  @override
  Widget build(BuildContext context) {
    final bool isOfflineMode = AppSessionScope.of(context).isOfflineMode;
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final TransferRequestDetail? detail = _detail;
    if (detail == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            isOfflineMode && !_hasCachedSnapshot
                ? 'This transfer is not stored on this device yet. Reconnect to load it from the server, or open a transfer that was created or synced locally.'
                : 'Transfer not found.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (isOfflineMode)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Offline mode: transfer changes are saved locally first and queued for sync. Delete stays online-only for now.',
              ),
            ),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${detail.requestCode} • ${detail.status}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton(
                onPressed: () => context.go('/inventory/transfers'),
                child: const Text('Back'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('From: ${detail.fromWarehouseName}'),
          Text('To: ${detail.toWarehouseName}'),
          TextField(
            controller: _notesController,
            enabled: detail.status == 'open',
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Notes'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton(
                onPressed: detail.status == 'open' ? _save : null,
                child: const Text('Save'),
              ),
              FilledButton(
                onPressed: detail.status == 'open' ? _approve : null,
                child: const Text('Approve'),
              ),
              FilledButton(
                onPressed:
                    detail.status == 'open' || detail.status == 'approved'
                    ? _cancel
                    : null,
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: detail.status == 'approved'
                    ? () => _confirmTransition('in_transit')
                    : null,
                child: const Text('Mark In Transit'),
              ),
              FilledButton(
                onPressed: detail.status == 'in_transit'
                    ? () => _confirmTransition('delivered')
                    : null,
                child: const Text('Mark Delivered'),
              ),
              FilledButton(
                onPressed: detail.status == 'delivered'
                    ? () => _confirmTransition('received')
                    : null,
                child: const Text('Mark Received'),
              ),
              OutlinedButton(
                onPressed: !isOfflineMode
                    ? () async {
                        final bool confirm =
                            await showDialog<bool>(
                              context: context,
                              builder: (BuildContext context) => AlertDialog(
                                title: const Text('Delete transfer?'),
                                actions: <Widget>[
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('No'),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    child: const Text('Delete'),
                                  ),
                                ],
                              ),
                            ) ??
                            false;
                        if (!confirm) {
                          return;
                        }
                        await getIt<TransferService>().deleteTransfer(
                          transferId: widget.transferId,
                        );
                        if (!context.mounted) {
                          return;
                        }
                        context.go('/inventory/transfers');
                      }
                    : null,
                child: const Text('Delete'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Row(
              children: <Widget>[
                Expanded(
                  flex: 2,
                  child: Card(
                    child: ListView(
                      children: detail.items
                          .map(
                            (TransferRequestItem item) => ListTile(
                              title: Text(item.sku),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  TextField(
                                    controller:
                                        _requestedQtyControllers[item.id],
                                    enabled: detail.status == 'open',
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Requested qty',
                                      isDense: true,
                                    ),
                                  ),
                                  Text(
                                    'appr:${item.qtyApproved} disp:${item.qtyDispatched} recv:${item.qtyReceived}',
                                  ),
                                  Text(
                                    'available:${item.availableToTransfer} bulk/pick:${item.onHandInBulkAndPick} reserved:${item.reservedForTransfer}',
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Card(
                    child: ListView(
                      padding: const EdgeInsets.all(12),
                      children: <Widget>[
                        Text(
                          'Timeline',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        if (detail.events.isEmpty)
                          const Text(
                            'No transfer events are cached for this request yet.',
                          ),
                        ...detail.events.map(
                          (TransferRequestEvent event) => ListTile(
                            dense: true,
                            title: Text(event.eventTitle),
                            subtitle: Text(
                              '${event.eventDetail ?? ''}\n${event.actorName ?? 'System'} • ${event.createdAt.toIso8601String()}',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
