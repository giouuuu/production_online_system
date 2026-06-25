import 'package:flutter/widgets.dart';
import 'package:production_inventory_system/core/shared/widgets/module_workspace_view.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_storage_zone.dart';
import 'package:production_inventory_system/features/warehouse/2_presentation/screens/warehouse_dashboard_screen.dart';
import 'package:production_inventory_system/features/warehouse/2_presentation/screens/warehouse_storage_zone_screen.dart';

class WarehouseWorkspaceScreenProvider extends StatelessWidget {
  const WarehouseWorkspaceScreenProvider({required this.viewKey, super.key});

  final String viewKey;

  @override
  Widget build(BuildContext context) {
    return WarehouseWorkspaceScreen(viewKey: viewKey);
  }
}

class WarehouseWorkspaceScreen extends StatelessWidget {
  const WarehouseWorkspaceScreen({required this.viewKey, super.key});

  final String viewKey;

  @override
  Widget build(BuildContext context) {
    if (viewKey == 'dashboard') {
      return const WarehouseDashboardScreenProvider();
    }

    if (viewKey == 'open-bins') {
      return const WarehouseStorageZoneScreen(
        zoneType: WarehouseZoneType.openBin,
      );
    }

    if (viewKey == 'pick-zone') {
      return const WarehouseStorageZoneScreen(
        zoneType: WarehouseZoneType.pickZone,
      );
    }

    if (viewKey == 'bulk-zone') {
      return const WarehouseStorageZoneScreen(
        zoneType: WarehouseZoneType.bulkZone,
      );
    }

    final ModuleWorkspaceContent content = switch (viewKey) {
      'dispatch-zones' => const ModuleWorkspaceContent(
        badge: 'Dispatch Zones',
        title: 'Outbound staging and handoff control',
        description:
            'Keep dispatch zones clean, validated, and ready for fulfillment teams to release only fully cleared orders.',
        metrics: <WorkspaceMetric>[
          WorkspaceMetric(
            label: 'Zones Active',
            value: '12',
            changeLabel: '3 in live release',
          ),
          WorkspaceMetric(
            label: 'Awaiting Validation',
            value: '7 orders',
            changeLabel: 'Missing final gate',
          ),
          WorkspaceMetric(
            label: 'Average Dwell',
            value: '38 min',
            changeLabel: 'Inside target',
          ),
        ],
        leftCollection: WorkspaceCollection(
          title: 'Zone checks',
          description: 'The last-mile controls before shipment.',
          items: <String>[
            'Dispatch status requires validated scan and packing confirmation.',
            'Wave staging should stay separated by release batch.',
            'Manual release attempts must be audited.',
          ],
        ),
        rightCollection: WorkspaceCollection(
          title: 'Current zone notes',
          description: 'A quick brief for dispatch supervisors.',
          items: <String>[
            'Zone D is waiting on two carton confirmation scans.',
            'Zone A can release immediately after final checklist pass.',
            'One order is on hold because the seal verification is incomplete.',
          ],
        ),
      ),
      _ => const ModuleWorkspaceContent(
        badge: 'Warehouse Control',
        title: 'Bin logic, zoning, and dispatch flow',
        description:
            'A dark, focused workspace for storage zoning, open-bin assignment, and outbound readiness.',
        metrics: <WorkspaceMetric>[
          WorkspaceMetric(
            label: 'Open Bins',
            value: '164',
            changeLabel: '21 with fresh scans',
          ),
          WorkspaceMetric(
            label: 'Bulk Slots',
            value: '82',
            changeLabel: '14 available',
          ),
          WorkspaceMetric(
            label: 'Dispatch Zones',
            value: '12',
            changeLabel: '3 in active wave',
          ),
        ],
        leftCollection: WorkspaceCollection(
          title: 'Zone telemetry',
          description: 'Operational view of the warehouse landscape.',
          items: <String>[
            'Receiving area processed 9 inbound moves this hour.',
            'Open-bin lane B is at 83% capacity.',
            'Dispatch zone D is awaiting final scan validation.',
          ],
        ),
        rightCollection: WorkspaceCollection(
          title: 'Team actions',
          description: 'Suggested actions for warehouse leads.',
          items: <String>[
            'Rebalance open-bin overflow into bulk storage.',
            'Audit zone handoff for two partial dispatches.',
            'Review manual relocation requests with admin trail.',
          ],
        ),
      ),
    };

    return ModuleWorkspaceView(content: content);
  }
}
