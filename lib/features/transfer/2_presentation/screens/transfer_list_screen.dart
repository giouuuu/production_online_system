import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:production_inventory_system/app/config/app_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/transfer/0_data/models/transfer_models.dart';
import 'package:production_inventory_system/features/transfer/1_domain/services/transfer_service.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

class TransferListScreenProvider extends StatelessWidget {
  const TransferListScreenProvider({super.key});

  @override
  Widget build(BuildContext context) => const TransferListScreen();
}

class TransferListScreen extends StatefulWidget {
  const TransferListScreen({super.key});

  @override
  State<TransferListScreen> createState() => _TransferListScreenState();
}

class _TransferListScreenState extends State<TransferListScreen> {
  final TextEditingController _searchController = TextEditingController();
  final AppSessionController _sessionController = getIt<AppSessionController>();
  List<TransferRequestSummary> _transfers = <TransferRequestSummary>[];
  List<WarehouseSummary> _warehouses = <WarehouseSummary>[];
  bool _hasCachedSnapshot = false;
  bool _isLoading = true;
  String? _statusFilter;
  String? _fromWarehouseFilter;
  String? _toWarehouseFilter;
  DateTime? _dateFrom;
  DateTime? _dateTo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final String? warehouseId = _sessionController.selectedWarehouse?.id;
    if (warehouseId == null) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }

    setState(() => _isLoading = true);
    try {
      final TransferService service = getIt<TransferService>();
      final TransferRequestListSnapshot records = await service.fetchTransfers(
        warehouseId: warehouseId,
        status: _statusFilter,
        search: _searchController.text,
        fromWarehouseId: _fromWarehouseFilter,
        toWarehouseId: _toWarehouseFilter,
        dateFrom: _dateFrom,
        dateTo: _dateTo,
      );
      final List<WarehouseSummary> warehouses = await service.fetchWarehouses();
      if (!mounted) {
        return;
      }
      setState(() {
        _transfers = records.records;
        _warehouses = warehouses;
        _hasCachedSnapshot = records.hasCachedSnapshot;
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

  @override
  Widget build(BuildContext context) {
    final AppSessionController session = AppSessionScope.of(context);
    final bool isOfflineMode = session.isOfflineMode;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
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
                'Offline mode: transfer requests are running local-first on this device. New and updated transfers will sync when the connection returns.',
              ),
            ),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Transfer Requests',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              FilledButton.icon(
                onPressed: () => context.go(AppRoutePaths.inventoryTransfersCreate),
                icon: const Icon(Icons.add_rounded),
                label: const Text('New Transfer'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: <Widget>[
              SizedBox(
                width: 220,
                child: TextField(
                  controller: _searchController,
                  decoration: const InputDecoration(
                    labelText: 'Search request code',
                  ),
                  onSubmitted: (_) => _load(),
                ),
              ),
              DropdownButton<String?>(
                value: _statusFilter,
                hint: const Text('Status'),
                items: const <DropdownMenuItem<String?>>[
                  DropdownMenuItem<String?>(value: null, child: Text('All')),
                  DropdownMenuItem<String?>(value: 'open', child: Text('open')),
                  DropdownMenuItem<String?>(
                    value: 'approved',
                    child: Text('approved'),
                  ),
                  DropdownMenuItem<String?>(
                    value: 'in_transit',
                    child: Text('in_transit'),
                  ),
                  DropdownMenuItem<String?>(
                    value: 'delivered',
                    child: Text('delivered'),
                  ),
                  DropdownMenuItem<String?>(
                    value: 'received',
                    child: Text('received'),
                  ),
                  DropdownMenuItem<String?>(
                    value: 'cancelled',
                    child: Text('cancelled'),
                  ),
                ],
                onChanged: (String? value) {
                  setState(() => _statusFilter = value);
                  _load();
                },
              ),
              DropdownButton<String?>(
                value: _fromWarehouseFilter,
                hint: const Text('From warehouse'),
                items: <DropdownMenuItem<String?>>[
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All from'),
                  ),
                  ..._warehouses.map(
                    (WarehouseSummary warehouse) => DropdownMenuItem<String?>(
                      value: warehouse.id,
                      child: Text(warehouse.name),
                    ),
                  ),
                ],
                onChanged: (String? value) {
                  setState(() => _fromWarehouseFilter = value);
                  _load();
                },
              ),
              DropdownButton<String?>(
                value: _toWarehouseFilter,
                hint: const Text('To warehouse'),
                items: <DropdownMenuItem<String?>>[
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All to'),
                  ),
                  ..._warehouses.map(
                    (WarehouseSummary warehouse) => DropdownMenuItem<String?>(
                      value: warehouse.id,
                      child: Text(warehouse.name),
                    ),
                  ),
                ],
                onChanged: (String? value) {
                  setState(() => _toWarehouseFilter = value);
                  _load();
                },
              ),
              OutlinedButton(
                onPressed: () async {
                  final DateTime? picked = await showDatePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    initialDate: _dateFrom ?? DateTime.now(),
                  );
                  if (picked == null) {
                    return;
                  }
                  setState(() => _dateFrom = picked);
                  _load();
                },
                child: Text(
                  _dateFrom == null
                      ? 'Date from'
                      : _dateFrom!.toIso8601String().split('T').first,
                ),
              ),
              OutlinedButton(
                onPressed: () async {
                  final DateTime? picked = await showDatePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    initialDate: _dateTo ?? DateTime.now(),
                  );
                  if (picked == null) {
                    return;
                  }
                  setState(() => _dateTo = picked);
                  _load();
                },
                child: Text(
                  _dateTo == null
                      ? 'Date to'
                      : _dateTo!.toIso8601String().split('T').first,
                ),
              ),
              FilledButton(onPressed: _load, child: const Text('Filter')),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _transfers.isEmpty
                ? _TransferEmptyState(
                    message: isOfflineMode && !_hasCachedSnapshot
                        ? 'No transfer requests are stored on this device yet. Reconnect once to pull existing server transfers, or create a new one offline.'
                        : 'No transfer requests match the current filters.',
                  )
                : Card(
                    child: ListView.separated(
                      itemCount: _transfers.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (BuildContext context, int index) {
                        final TransferRequestSummary transfer =
                            _transfers[index];
                        return ListTile(
                          title: Text(
                            '${transfer.requestCode} • ${transfer.status}',
                          ),
                          subtitle: Text(
                            '${transfer.fromWarehouseName} -> ${transfer.toWarehouseName}',
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (String value) async {
                              if (value == 'open') {
                                context.go(
                                  '/inventory/transfers/${transfer.id}',
                                );
                              }
                              if (value == 'delete') {
                                final bool confirm =
                                    await showDialog<bool>(
                                      context: context,
                                      builder: (BuildContext context) =>
                                          AlertDialog(
                                            title: const Text(
                                              'Delete transfer?',
                                            ),
                                            content: const Text(
                                              'This action cannot be undone.',
                                            ),
                                            actions: <Widget>[
                                              TextButton(
                                                onPressed: () => Navigator.pop(
                                                  context,
                                                  false,
                                                ),
                                                child: const Text('No'),
                                              ),
                                              FilledButton(
                                                onPressed: () => Navigator.pop(
                                                  context,
                                                  true,
                                                ),
                                                child: const Text('Delete'),
                                              ),
                                            ],
                                          ),
                                    ) ??
                                    false;
                                if (!confirm) {
                                  return;
                                }
                                try {
                                  await getIt<TransferService>().deleteTransfer(
                                    transferId: transfer.id,
                                  );
                                  await _load();
                                } catch (error) {
                                  if (!context.mounted) {
                                    return;
                                  }
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('$error')),
                                  );
                                }
                              }
                            },
                            itemBuilder: (_) => <PopupMenuEntry<String>>[
                              const PopupMenuItem<String>(
                                value: 'open',
                                child: Text('Open'),
                              ),
                              PopupMenuItem<String>(
                                value: 'delete',
                                enabled: !isOfflineMode,
                                child: Text(
                                  isOfflineMode ? 'Delete (offline)' : 'Delete',
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _TransferEmptyState extends StatelessWidget {
  const _TransferEmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
