import 'package:flutter/widgets.dart';
import 'package:production_inventory_system/core/shared/widgets/module_workspace_view.dart';

class FulfillmentWorkspaceScreenProvider extends StatelessWidget {
  const FulfillmentWorkspaceScreenProvider({
    required this.viewKey,
    super.key,
  });

  final String viewKey;

  @override
  Widget build(BuildContext context) {
    return FulfillmentWorkspaceScreen(viewKey: viewKey);
  }
}

class FulfillmentWorkspaceScreen extends StatelessWidget {
  const FulfillmentWorkspaceScreen({required this.viewKey, super.key});

  final String viewKey;

  @override
  Widget build(BuildContext context) {
    final ModuleWorkspaceContent content = switch (viewKey) {
      'pick-waves' => const ModuleWorkspaceContent(
        badge: 'Pick Waves',
        title: 'Wave execution and pick completion',
        description:
            'Track wave readiness, active pick pressure, and the locations creating friction before packing starts.',
        metrics: <WorkspaceMetric>[
          WorkspaceMetric(
            label: 'Active Waves',
            value: '9',
            changeLabel: '2 close to cutoff',
          ),
          WorkspaceMetric(
            label: 'Pick Completion',
            value: '91%',
            changeLabel: 'Strong last-hour pace',
          ),
          WorkspaceMetric(
            label: 'Short Picks',
            value: '4',
            changeLabel: 'Need location review',
          ),
        ],
        leftCollection: WorkspaceCollection(
          title: 'Wave state',
          description: 'What the picking team is facing right now.',
          items: <String>[
            'Wave 04 is waiting on one replenishment.',
            'Wave 06 is clear to move into packing.',
            'Wave 09 has a short-pick exception on one SKU.',
          ],
        ),
        rightCollection: WorkspaceCollection(
          title: 'Supervisor actions',
          description: 'Fast decisions for outbound teams.',
          items: <String>[
            'Escalate short-pick review to inventory control.',
            'Release the completed wave to packing.',
            'Prioritize scans on time-sensitive retailer orders.',
          ],
        ),
      ),
      'dispatch-gates' => const ModuleWorkspaceContent(
        badge: 'Dispatch Gates',
        title: 'Hard-gate validation before release',
        description:
            'Keep the dispatch rule explicit so no order leaves without validated scans, packing confirmation, and clean audit data.',
        metrics: <WorkspaceMetric>[
          WorkspaceMetric(
            label: 'Gate Holds',
            value: '7',
            changeLabel: 'All blocked correctly',
          ),
          WorkspaceMetric(
            label: 'Validated Scans',
            value: '96%',
            changeLabel: '3 orders still pending',
          ),
          WorkspaceMetric(
            label: 'Manual Overrides',
            value: '1',
            changeLabel: 'Supervisor review required',
          ),
        ],
        leftCollection: WorkspaceCollection(
          title: 'Gate checklist',
          description: 'Conditions that must pass before release.',
          items: <String>[
            'Validated item scan is mandatory.',
            'Packing confirmation must be present.',
            'Any exception must be actor- and reason-logged.',
          ],
        ),
        rightCollection: WorkspaceCollection(
          title: 'Blocked orders',
          description: 'Orders waiting on gate completion.',
          items: <String>[
            'Order W04-118 is missing final item scan.',
            'Order W06-231 needs carton confirmation.',
            'Order W09-044 is awaiting supervisor exception approval.',
          ],
        ),
      ),
      _ => const ModuleWorkspaceContent(
        badge: 'Fulfillment Gate',
        title: 'Pick, pack, and dispatch validation',
        description:
            'Make the dispatch gate explicit so no outbound order leaves without scan confirmation and packing validation.',
        metrics: <WorkspaceMetric>[
          WorkspaceMetric(
            label: 'Open Waves',
            value: '9',
            changeLabel: '2 nearing cutoff',
          ),
          WorkspaceMetric(
            label: 'Packed Orders',
            value: '214',
            changeLabel: '+18 from last shift',
          ),
          WorkspaceMetric(
            label: 'Dispatch Holds',
            value: '7',
            changeLabel: 'All missing a hard gate',
          ),
        ],
        leftCollection: WorkspaceCollection(
          title: 'Gate rules',
          description: 'Dispatch must always clear these validations.',
          items: <String>[
            'Validated item scan is mandatory before dispatch.',
            'Packing confirmation must exist on the order.',
            'Manual override requires actor and reason audit log.',
          ],
        ),
        rightCollection: WorkspaceCollection(
          title: 'Wave readiness',
          description: 'Current friction points in outbound execution.',
          items: <String>[
            'Wave 04 missing 3 final scan confirmations.',
            'Wave 06 needs one supervisor approval for exception handling.',
            'Wave 09 can be released after carton seal verification.',
          ],
        ),
      ),
    };

    return ModuleWorkspaceView(content: content);
  }
}
