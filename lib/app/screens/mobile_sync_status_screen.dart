import 'package:flutter/material.dart';
import 'package:production_inventory_system/app/services/device_sync_service.dart';
import 'package:production_inventory_system/app/services/mobile_sync_status_service.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_order_service.dart';

class MobileSyncStatusScreen extends StatefulWidget {
  const MobileSyncStatusScreen({super.key});

  @override
  State<MobileSyncStatusScreen> createState() => _MobileSyncStatusScreenState();
}

class _MobileSyncStatusScreenState extends State<MobileSyncStatusScreen> {
  final AppSessionController _sessionController = getIt<AppSessionController>();
  MobileSyncStatusSnapshot? _snapshot;
  bool _isLoading = true;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final MobileSyncStatusSnapshot snapshot =
          await getIt<MobileSyncStatusService>().loadSnapshot();
      if (!mounted) {
        return;
      }
      setState(() {
        _snapshot = snapshot;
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

  Future<void> _syncDevice() async {
    final String? warehouseId = _sessionController.deviceAssignedWarehouseId;
    final String? accountId = _sessionController.activeAccountId;
    if (warehouseId == null || warehouseId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(deviceAssignmentRequiredSyncMessage)),
      );
      return;
    }
    if (accountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in before syncing this device.')),
      );
      return;
    }

    setState(() => _isSyncing = true);
    final AppSessionController sessionController =
        getIt<AppSessionController>();
    try {
      final int dirtyRowCount = await getIt<ProductionOrderService>()
          .countPendingProductionSyncRows(warehouseId: warehouseId);
      sessionController.setProductionSyncState(
        isInProgress: true,
        pendingCount: dirtyRowCount,
        failedCount: 0,
        message: 'Syncing device data...',
      );

      await getIt<DeviceSyncService>().syncWarehouse(
        accountId: accountId,
        warehouseId: warehouseId,
      );
      sessionController.notifyProductionDataChanged();
      sessionController.notifyInventoryDataChanged();
      sessionController.setProductionSyncState(
        isInProgress: false,
        message: 'Device sync completed.',
      );
      await _load();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Device sync completed.')));
    } catch (error) {
      sessionController.setProductionSyncState(
        isInProgress: false,
        message: 'Device sync failed: $error',
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final MobileSyncStatusSnapshot? snapshot = _snapshot;
    final List<MobileSyncTableStat> dirtyTables =
        (snapshot?.tableStats ?? const <MobileSyncTableStat>[])
            .where((MobileSyncTableStat stat) => stat.dirtyRowCount > 0)
            .toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isSyncing ? null : _syncDevice,
              icon: _isSyncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded),
              label: Text(_isSyncing ? 'Syncing Device...' : 'Sync Device'),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Dirty Rows By Table',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  if (dirtyTables.isEmpty)
                    const Text('No dirty rows on this device.')
                  else
                    ...dirtyTables.map(
                      (MobileSyncTableStat stat) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(stat.label),
                        trailing: Text(
                          '${stat.dirtyRowCount}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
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
