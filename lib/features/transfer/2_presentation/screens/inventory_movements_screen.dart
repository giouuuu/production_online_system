import 'package:flutter/material.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/transfer/0_data/models/transfer_models.dart';
import 'package:production_inventory_system/features/transfer/1_domain/services/transfer_service.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

class InventoryMovementsScreenProvider extends StatelessWidget {
  const InventoryMovementsScreenProvider({super.key});

  @override
  Widget build(BuildContext context) => const InventoryMovementsScreen();
}

class InventoryMovementsScreen extends StatefulWidget {
  const InventoryMovementsScreen({super.key});

  @override
  State<InventoryMovementsScreen> createState() =>
      _InventoryMovementsScreenState();
}

class _InventoryMovementsScreenState extends State<InventoryMovementsScreen> {
  final AppSessionController _sessionController = getIt<AppSessionController>();
  String? _movementType;
  bool _hasCachedSnapshot = false;
  bool _isLoading = true;
  List<InventoryTransferMovementRecord> _records =
      <InventoryTransferMovementRecord>[];
  List<WarehouseSummary> _warehouses = <WarehouseSummary>[];
  String? _warehouseIdFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final String? sessionWarehouseId = _sessionController.selectedWarehouse?.id;
    final String? warehouseId = _warehouseIdFilter ?? sessionWarehouseId;
    if (warehouseId == null) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }
    setState(() => _isLoading = true);
    final String? movementType = switch (_movementType) {
      'transfer_out' => 'transfer_out',
      'transfer_in' => 'transfer_in',
      _ => null,
    };

    try {
      final TransferService service = getIt<TransferService>();
      final InventoryTransferMovementSnapshot snapshot = await service
          .fetchTransferMovements(
            warehouseId: warehouseId,
            movementType: movementType,
          );
      final List<WarehouseSummary> warehouses = await service.fetchWarehouses();
      if (!mounted) {
        return;
      }
      setState(() {
        _records = snapshot.records;
        _warehouses = warehouses;
        _hasCachedSnapshot = snapshot.hasCachedSnapshot;
        _warehouseIdFilter ??= warehouseId;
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
    final bool isOfflineMode = AppSessionScope.of(context).isOfflineMode;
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
                'Offline mode: movement history is shown from local cache only.',
              ),
            ),
          Row(
            children: <Widget>[
              DropdownButton<String?>(
                value: _movementType,
                hint: const Text('Movement type'),
                items: const <DropdownMenuItem<String?>>[
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Transfer (out/in)'),
                  ),
                  DropdownMenuItem<String?>(
                    value: 'transfer_out',
                    child: Text('Transfer out'),
                  ),
                  DropdownMenuItem<String?>(
                    value: 'transfer_in',
                    child: Text('Transfer in'),
                  ),
                ],
                onChanged: (String? value) {
                  setState(() => _movementType = value);
                  _load();
                },
              ),
              const SizedBox(width: 12),
              DropdownButton<String?>(
                value: _warehouseIdFilter,
                hint: const Text('Warehouse'),
                items: _warehouses
                    .map(
                      (WarehouseSummary warehouse) => DropdownMenuItem<String?>(
                        value: warehouse.id,
                        child: Text(warehouse.name),
                      ),
                    )
                    .toList(),
                onChanged: (String? value) {
                  setState(() => _warehouseIdFilter = value);
                  _load();
                },
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _load, child: const Text('Refresh')),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _records.isEmpty
                ? Card(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          isOfflineMode && !_hasCachedSnapshot
                              ? 'No cached transfer movement history is available on this device yet. Reconnect and open this screen once online to cache it.'
                              : 'No transfer movement records match the current filters.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  )
                : Card(
                    child: ListView.builder(
                      itemCount: _records.length,
                      itemBuilder: (_, int index) {
                        final InventoryTransferMovementRecord record =
                            _records[index];
                        return ListTile(
                          title: Text(
                            '${record.movementType} • ${record.sku} • qty ${record.quantity}',
                          ),
                          subtitle: Text(
                            '${record.itemName}\n${record.warehouseName} • ${record.movedAt.toIso8601String()}',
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
