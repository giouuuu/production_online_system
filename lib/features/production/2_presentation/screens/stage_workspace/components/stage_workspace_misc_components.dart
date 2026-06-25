part of 'package:production_inventory_system/features/production/2_presentation/screens/production_stage_workspace_screen.dart';

enum _IssueItemActionKind { proceedToNextStage, rejectItem }

class _IssueItemAction {
  const _IssueItemAction.proceedToNextStage()
    : kind = _IssueItemActionKind.proceedToNextStage;

  const _IssueItemAction.rejectItem() : kind = _IssueItemActionKind.rejectItem;

  final _IssueItemActionKind kind;
}

extension on _QueueTableTab {
  String get label => switch (this) {
    _QueueTableTab.queue => 'Stage Queue',
    _QueueTableTab.redo => 'Redo',
    _QueueTableTab.tempBinItems => 'Temp Bin Items',
    _QueueTableTab.cuttingJobs => 'Cutting Jobs',
  };
}

extension on _ItemFilter {
  String get label => switch (this) {
    _ItemFilter.all => 'All',
    _ItemFilter.queue => 'Queue',
    _ItemFilter.redo => 'Redo',
  };
}

class _AssignmentOrderCard extends StatelessWidget {
  const _AssignmentOrderCard({
    required this.order,
    required this.stageLabel,
    required this.canAssignWhole,
    required this.onAssignWhole,
    required this.onAssignLines,
  });

  final ProductionOrderDetail order;
  final String stageLabel;
  final bool canAssignWhole;
  final VoidCallback onAssignWhole;
  final VoidCallback onAssignLines;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            order.poNumber,
            style: context.theme.textTheme.titleMedium?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            order.customerName,
            style: context.theme.textTheme.bodyMedium?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${order.lines.length} line(s) • ${order.totalQuantity} pcs',
            style: context.theme.textTheme.bodyMedium?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: canAssignWhole ? onAssignWhole : null,
                  child: Text('Start Whole PO In $stageLabel'),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: onAssignLines,
                child: const Text('Select PO Lines'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StageEmptyState extends StatelessWidget {
  const _StageEmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        message,
        style: context.theme.textTheme.bodyMedium?.copyWith(
          color: context.shellMutedTextColor,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _InlineStageState extends StatelessWidget {
  const _InlineStageState({
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String message;
  final String actionLabel;
  final Future<void> Function() onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 520,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: context.shellPanelMutedColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.shellBorderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              title,
              style: context.theme.textTheme.titleMedium?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.shellMutedTextColor,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}

enum _StageAssignmentKind { wholeOrder, orderLines }

class _StageAssignmentAction {
  const _StageAssignmentAction._({
    required this.kind,
    required this.orderId,
    this.lineIds = const <String>[],
  });

  factory _StageAssignmentAction.wholeOrder({required String orderId}) {
    return _StageAssignmentAction._(
      kind: _StageAssignmentKind.wholeOrder,
      orderId: orderId,
    );
  }

  factory _StageAssignmentAction.orderLines({
    required String orderId,
    required List<String> lineIds,
  }) {
    return _StageAssignmentAction._(
      kind: _StageAssignmentKind.orderLines,
      orderId: orderId,
      lineIds: lineIds,
    );
  }

  final _StageAssignmentKind kind;
  final String orderId;
  final List<String> lineIds;
}

String _routeLocationForStageLabel(String stageLabel) {
  return switch (stageLabel) {
    'Cutting' => '/production/cutting',
    'Embroidery' => '/production/embroidery',
    'Sewing' => '/production/sewing',
    'Printing' => '/production/printing',
    'QC' => '/production/qc-alerts',
    'Packing' => '/production/packing',
    _ => '/production/cutting',
  };
}

String _formatShortDate(DateTime value) {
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

  return '${months[value.month - 1]} ${value.day}, ${value.year}';
}

String _formatShortDateTime(DateTime? value) {
  if (value == null) {
    return '-';
  }

  final int hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
  final String minute = value.minute.toString().padLeft(2, '0');
  final String period = value.hour >= 12 ? 'PM' : 'AM';
  return '${_formatShortDate(value)} $hour:$minute $period';
}

String _formatStageStatus(String? status) {
  return switch (status) {
    null => 'Not started',
    'cutting' => 'Cutting',
    'cutted' => 'Cutted',
    'embroidering' => 'Embroidering',
    'embroidered' => 'Embroidered',
    'sewing' => 'Sewing',
    'sewed' => 'Sewed',
    'printing' => 'Printing',
    'printed' => 'Printed',
    'qc' => 'QC',
    'qc_done' => 'QC Done',
    'packing' => 'Packing',
    'packed' => 'Packed',
    _ => status,
  };
}

String _stageCodeForLabel(String stageLabel) {
  return switch (_normalizeStageValue(stageLabel)) {
    'Cutting' => 'cutting',
    'cutting' => 'cutting',
    'Embroidery' => 'embroidery',
    'embroidery' => 'embroidery',
    'Sewing' => 'sewing',
    'sewing' => 'sewing',
    'Printing' => 'printing',
    'printing' => 'printing',
    'QC' => 'qc',
    'qc' => 'qc',
    'Packing' => 'packing',
    'packing' => 'packing',
    _ => stageLabel.trim().toLowerCase(),
  };
}

String _activeStageStatusForStageLabel(String stageLabel) {
  return switch (_normalizeStageValue(stageLabel)) {
    'Cutting' => 'cutting',
    'cutting' => 'cutting',
    'Embroidery' => 'embroidering',
    'embroidery' => 'embroidering',
    'Sewing' => 'sewing',
    'sewing' => 'sewing',
    'Printing' => 'printing',
    'printing' => 'printing',
    'QC' => 'qc',
    'qc' => 'qc',
    'Packing' => 'packing',
    'packing' => 'packing',
    _ => stageLabel.trim().toLowerCase(),
  };
}

String _queueTypeForTab(_QueueTableTab tab) {
  return switch (tab) {
    _QueueTableTab.redo => 'redo',
    _QueueTableTab.cuttingJobs => 'normal',
    _ => 'normal',
  };
}

bool _isRedoItem(ProductionUnitItem item) {
  return item.isRedo || item.status.trim().toLowerCase() == 'redo';
}

String _normalizeStageValue(String? value) {
  final String normalized =
      value?.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_') ?? '';
  switch (normalized) {
    case 'qc alerts':
    case 'quality_control':
    case 'quality_check':
    case 'quality':
    case 'qc':
    case 'qc_done':
      return 'qc';
    case 'embroidery':
    case 'embro':
    case 'embroidering':
    case 'embroidered':
      return 'embroidery';
    case 'cutting':
    case 'cut':
    case 'cutted':
      return 'cutting';
    case 'sewing':
    case 'sewed':
      return 'sewing';
    case 'printing':
    case 'print':
    case 'printed':
      return 'printing';
    case 'packing':
    case 'pack':
    case 'packed':
      return 'packing';
    default:
      return normalized;
  }
}
