import 'package:flutter/widgets.dart';
import 'package:production_inventory_system/core/shared/widgets/module_workspace_view.dart';

class AnalyticsDashboardScreenProvider extends StatelessWidget {
  const AnalyticsDashboardScreenProvider({
    required this.viewKey,
    super.key,
  });

  final String viewKey;

  @override
  Widget build(BuildContext context) {
    return AnalyticsDashboardScreen(viewKey: viewKey);
  }
}

class AnalyticsDashboardScreen extends StatelessWidget {
  const AnalyticsDashboardScreen({required this.viewKey, super.key});

  final String viewKey;

  @override
  Widget build(BuildContext context) {
    final ModuleWorkspaceContent content = switch (viewKey) {
      'line-performance' => const ModuleWorkspaceContent(
        badge: 'Line Performance',
        title: 'Throughput by line and shift',
        description:
            'Track where flow is accelerating, where work-in-progress is stacking, and where supervisors should intervene next.',
        metrics: <WorkspaceMetric>[
          WorkspaceMetric(
            label: 'Line A Output',
            value: '3,180 pcs',
            changeLabel: 'Best shift pace today',
          ),
          WorkspaceMetric(
            label: 'Line B Delay',
            value: '14 min',
            changeLabel: 'Embroidery bottleneck',
          ),
          WorkspaceMetric(
            label: 'Operator Utilization',
            value: '93%',
            changeLabel: 'Stable across 3 shifts',
          ),
        ],
        leftCollection: WorkspaceCollection(
          title: 'Pressure points',
          description: 'Where the factory needs fast attention.',
          items: <String>[
            'Sewing line 2 is waiting for 2 upstream batch scans.',
            'QC review time is up 9% on high-mix products.',
            'Packing has spare capacity for 3 more release waves.',
          ],
        ),
        rightCollection: WorkspaceCollection(
          title: 'Suggested actions',
          description: 'A quick operating brief for line leaders.',
          items: <String>[
            'Reassign one operator to embroidery support.',
            'Pull live reject reasons for Line B quality review.',
            'Prepare a controlled release for queued sewing batches.',
          ],
        ),
      ),
      'stock-pulse' => const ModuleWorkspaceContent(
        badge: 'Stock Pulse',
        title: 'Inventory pressure inside the analytics module',
        description:
            'Keep the executive view close to stock accuracy, warehouse availability, and dispatch readiness without leaving analytics.',
        metrics: <WorkspaceMetric>[
          WorkspaceMetric(
            label: 'Ready to Pick',
            value: '412 lines',
            changeLabel: '26 added in the last hour',
          ),
          WorkspaceMetric(
            label: 'Mixed-SKU Violations',
            value: '3',
            changeLabel: 'All under review',
          ),
          WorkspaceMetric(
            label: 'Open Dispatch Holds',
            value: '7',
            changeLabel: '2 cleared after recount',
          ),
        ],
        leftCollection: WorkspaceCollection(
          title: 'Inventory watchlist',
          description: 'Signals worth escalation from the top level.',
          items: <String>[
            'Two warehouse zones are nearing replenishment threshold.',
            'One dispatch lane is blocked by missing packing confirmation.',
            'Cycle count variance is concentrated in one SKU family.',
          ],
        ),
        rightCollection: WorkspaceCollection(
          title: 'Leadership shortcuts',
          description: 'Fast pivots from the analytics layer.',
          items: <String>[
            'Open SKU locations for the affected product family.',
            'Review dispatch gate failures from the last shift.',
            'Audit the latest manual stock movement overrides.',
          ],
        ),
      ),
      _ => const ModuleWorkspaceContent(
        badge: 'Executive Overview',
        title: 'UA Production Operations',
        description:
            'A clean monochrome control surface for factory analytics, stock posture, and fulfillment pressure across the operation.',
        metrics: <WorkspaceMetric>[
          WorkspaceMetric(
            label: 'Production Output',
            value: '12,480 pcs',
            changeLabel: '+8.4% vs yesterday',
          ),
          WorkspaceMetric(
            label: 'Reject Rate',
            value: '1.8%',
            changeLabel: 'Within target band',
          ),
          WorkspaceMetric(
            label: 'Stock Accuracy',
            value: '99.2%',
            changeLabel: '+0.6% this week',
          ),
          WorkspaceMetric(
            label: 'Dispatch Readiness',
            value: '34 orders',
            changeLabel: '7 awaiting final scan',
          ),
        ],
        leftCollection: WorkspaceCollection(
          title: 'Realtime signals',
          description:
              'Keep an eye on the signals that behave like a dense ops console: clear, structured, and always live.',
          items: <String>[
            'Cutting to sewing flow is balanced across 4 active lines.',
            'QC stain queue is trending down after rework staffing adjustment.',
            'Warehouse open-bin capacity is at 72% occupancy.',
            'Offline sync queue is healthy with no stuck mutations.',
          ],
        ),
        rightCollection: WorkspaceCollection(
          title: 'Operator shortcuts',
          description:
              'High-frequency actions surfaced near the dashboard so supervisors can pivot quickly.',
          items: <String>[
            'Review shift summary and line-level throughput.',
            'Open stock exception review for mixed-SKU violations.',
            'Inspect dispatch holds missing validated scan events.',
            'Launch audit trail for manual override requests.',
          ],
        ),
      ),
    };

    return ModuleWorkspaceView(content: content);
  }
}
