part of 'package:production_inventory_system/features/production/2_presentation/screens/production_stage_workspace_screen.dart';

class _CuttingJobsTable extends StatefulWidget {
  const _CuttingJobsTable({
    required this.jobs,
    required this.isLoading,
    required this.errorMessage,
    required this.onActionSelected,
    required this.onMultiplePartialDone,
    this.expandBody = true,
  });

  final List<ProductionCuttingJob> jobs;
  final bool isLoading;
  final String? errorMessage;
  final Future<void> Function(ProductionCuttingJob, _CuttingJobAction)
  onActionSelected;
  final Future<void> Function(List<ProductionCuttingJob>) onMultiplePartialDone;
  final bool expandBody;

  @override
  State<_CuttingJobsTable> createState() => _CuttingJobsTableState();
}

class _CuttingJobsTableState extends State<_CuttingJobsTable> {
  final Set<String> _selectedJobIds = <String>{};

  @override
  void didUpdateWidget(covariant _CuttingJobsTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    final Set<String> availableIds = widget.jobs
        .where(
          (ProductionCuttingJob job) => job.isActive && job.remainingCount > 0,
        )
        .map((ProductionCuttingJob job) => job.id)
        .toSet();
    _selectedJobIds.removeWhere((String id) => !availableIds.contains(id));
  }

  List<ProductionCuttingJob> get _selectableJobs => widget.jobs
      .where(
        (ProductionCuttingJob job) => job.isActive && job.remainingCount > 0,
      )
      .toList(growable: false);

  List<ProductionCuttingJob> get _selectedJobs => widget.jobs
      .where((ProductionCuttingJob job) => _selectedJobIds.contains(job.id))
      .toList(growable: false);

  @override
  Widget build(BuildContext context) {
    final List<ProductionCuttingJob> selectableJobs = _selectableJobs;
    final List<ProductionCuttingJob> selectedJobs = _selectedJobs;
    final bool allSelectableSelected =
        selectableJobs.isNotEmpty &&
        selectableJobs.every(
          (ProductionCuttingJob job) => _selectedJobIds.contains(job.id),
        );

    return Container(
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Stack(
        children: <Widget>[
          Column(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: context.shellPanelMutedColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  border: Border(
                    bottom: BorderSide(color: context.shellBorderColor),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    SizedBox(
                      width: 44,
                      child: Checkbox(
                        value: allSelectableSelected,
                        onChanged: selectableJobs.isEmpty
                            ? null
                            : (bool? value) {
                                setState(() {
                                  if (value ?? false) {
                                    _selectedJobIds
                                      ..clear()
                                      ..addAll(
                                        selectableJobs.map(
                                          (ProductionCuttingJob job) => job.id,
                                        ),
                                      );
                                  } else {
                                    _selectedJobIds.clear();
                                  }
                                });
                              },
                      ),
                    ),
                    const _StageTableHeaderCell(flex: 24, label: 'PO Detail'),
                    const _StageTableHeaderCell(flex: 24, label: 'Product'),
                    const _StageTableHeaderCell(flex: 18, label: 'Qty'),
                    const _StageTableHeaderCell(flex: 16, label: 'CPI'),
                    const _StageTableHeaderCell(flex: 18, label: 'Started'),
                    const _StageTableHeaderCell(flex: 16, label: 'Actions'),
                  ],
                ),
              ),
              if (widget.expandBody)
                Expanded(
                  child: widget.isLoading
                      ? const Center(child: BrandedLoadingIndicator())
                      : widget.errorMessage != null
                      ? _StageEmptyState(message: widget.errorMessage!)
                      : widget.jobs.isEmpty
                      ? const _StageEmptyState(
                          message: 'No active cutting jobs are available.',
                        )
                      : ListView.separated(
                          itemCount: widget.jobs.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: context.shellBorderColor,
                          ),
                          itemBuilder: (BuildContext context, int index) {
                            final ProductionCuttingJob job = widget.jobs[index];
                            final bool canSelect =
                                job.isActive && job.remainingCount > 0;
                            final bool isSelected = _selectedJobIds.contains(
                              job.id,
                            );
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 16,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  SizedBox(
                                    width: 44,
                                    child: Checkbox(
                                      value: isSelected,
                                      onChanged: canSelect
                                          ? (bool? value) {
                                              setState(() {
                                                if (value ?? false) {
                                                  _selectedJobIds.add(job.id);
                                                } else {
                                                  _selectedJobIds.remove(
                                                    job.id,
                                                  );
                                                }
                                              });
                                            }
                                          : null,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 24,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          job.poNumber.isEmpty
                                              ? 'PO'
                                              : job.poNumber,
                                          style: context
                                              .theme
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                color: context
                                                    .shellPrimaryTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Line ${job.lineNumber ?? '-'} / ${job.customerName}',
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Due ${job.dueDate == null ? '-' : _formatShortDate(job.dueDate!)}',
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 24,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          job.productName,
                                          style: context
                                              .theme
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                color: context
                                                    .shellPrimaryTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _cuttingJobItemSubtitle(job),
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 18,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          '${job.generatedItemCount} / ${job.quantity}',
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color: context
                                                    .shellPrimaryTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${job.remainingCount} remaining',
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 16,
                                    child: Text(
                                      job.cpiNumber == null
                                          ? '-'
                                          : '${job.cpiNumber} (${job.rollCount})',
                                      style: context.theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color:
                                                context.shellPrimaryTextColor,
                                          ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 18,
                                    child: Text(
                                      _formatShortDateTime(job.startedAt),
                                      style: context.theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color:
                                                context.shellPrimaryTextColor,
                                          ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 16,
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: PopupMenuButton<_CuttingJobAction>(
                                        enabled: job.isActive,
                                        onSelected:
                                            (_CuttingJobAction action) async {
                                              await widget.onActionSelected(
                                                job,
                                                action,
                                              );
                                              if (mounted &&
                                                  action ==
                                                      _CuttingJobAction
                                                          .closeShort) {
                                                setState(() {
                                                  _selectedJobIds.remove(job.id);
                                                });
                                              }
                                            },
                                        itemBuilder: (BuildContext context) {
                                          return <
                                            PopupMenuEntry<_CuttingJobAction>
                                          >[
                                            const PopupMenuItem<
                                              _CuttingJobAction
                                            >(
                                              value: _CuttingJobAction.done,
                                              child: Text('Done'),
                                            ),
                                            const PopupMenuItem<
                                              _CuttingJobAction
                                            >(
                                              value:
                                                  _CuttingJobAction.partialDone,
                                              child: Text('Partial done'),
                                            ),
                                            const PopupMenuItem<
                                              _CuttingJobAction
                                            >(
                                              value:
                                                  _CuttingJobAction.closeShort,
                                              child: Text('Close short'),
                                            ),
                                          ];
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: context.shellPanelColor,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: context.shellBorderColor,
                                              width: 0.8,
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.more_horiz_rounded,
                                            size: 18,
                                            color:
                                                context.shellPrimaryTextColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                )
              else
                widget.isLoading
                    ? const Center(child: BrandedLoadingIndicator())
                    : widget.errorMessage != null
                    ? _StageEmptyState(message: widget.errorMessage!)
                    : widget.jobs.isEmpty
                    ? const _StageEmptyState(
                        message: 'No active cutting jobs are available.',
                      )
                    : ListView.separated(
                        itemCount: widget.jobs.length,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        separatorBuilder: (_, _) =>
                            Divider(height: 1, color: context.shellBorderColor),
                        itemBuilder: (BuildContext context, int index) {
                          final ProductionCuttingJob job = widget.jobs[index];
                          final bool canSelect =
                              job.isActive && job.remainingCount > 0;
                          final bool isSelected = _selectedJobIds.contains(
                            job.id,
                          );
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 16,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                SizedBox(
                                  width: 44,
                                  child: Checkbox(
                                    value: isSelected,
                                    onChanged: canSelect
                                        ? (bool? value) {
                                            setState(() {
                                              if (value ?? false) {
                                                _selectedJobIds.add(job.id);
                                              } else {
                                                _selectedJobIds.remove(job.id);
                                              }
                                            });
                                          }
                                        : null,
                                  ),
                                ),
                                Expanded(
                                  flex: 24,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        job.poNumber.isEmpty
                                            ? 'PO'
                                            : job.poNumber,
                                        style: context
                                            .theme
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellPrimaryTextColor,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Line ${job.lineNumber ?? '-'} / ${job.customerName}',
                                        style: context
                                            .theme
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellMutedTextColor,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Due ${job.dueDate == null ? '-' : _formatShortDate(job.dueDate!)}',
                                        style: context.theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color:
                                                  context.shellMutedTextColor,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 24,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        job.productName,
                                        style: context
                                            .theme
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellPrimaryTextColor,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _cuttingJobItemSubtitle(job),
                                        style: context.theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color:
                                                  context.shellMutedTextColor,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 18,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        '${job.generatedItemCount} / ${job.quantity}',
                                        style: context
                                            .theme
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellPrimaryTextColor,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${job.remainingCount} remaining',
                                        style: context.theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color:
                                                  context.shellMutedTextColor,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Text(
                                    job.cpiNumber == null
                                        ? '-'
                                        : '${job.cpiNumber} (${job.rollCount})',
                                    style: context.theme.textTheme.bodyMedium
                                        ?.copyWith(
                                          color: context.shellPrimaryTextColor,
                                        ),
                                  ),
                                ),
                                Expanded(
                                  flex: 18,
                                  child: Text(
                                    _formatShortDateTime(job.startedAt),
                                    style: context.theme.textTheme.bodyMedium
                                        ?.copyWith(
                                          color: context.shellPrimaryTextColor,
                                        ),
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: PopupMenuButton<_CuttingJobAction>(
                                      enabled: job.isActive,
                                      onSelected:
                                          (_CuttingJobAction action) async {
                                            await widget.onActionSelected(
                                              job,
                                              action,
                                            );
                                            if (mounted &&
                                                action ==
                                                    _CuttingJobAction
                                                        .closeShort) {
                                              setState(() {
                                                _selectedJobIds.remove(job.id);
                                              });
                                            }
                                          },
                                      itemBuilder: (BuildContext context) {
                                        return <
                                          PopupMenuEntry<_CuttingJobAction>
                                        >[
                                          const PopupMenuItem<
                                            _CuttingJobAction
                                          >(
                                            value: _CuttingJobAction.done,
                                            child: Text('Done'),
                                          ),
                                          const PopupMenuItem<
                                            _CuttingJobAction
                                          >(
                                            value: _CuttingJobAction.partialDone,
                                            child: Text('Partial Done'),
                                          ),
                                          if (job.canCloseShort)
                                            const PopupMenuItem<
                                              _CuttingJobAction
                                            >(
                                              value:
                                                  _CuttingJobAction.closeShort,
                                              child: Text('Close Short'),
                                            ),
                                        ];
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: context.shellPanelColor,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          border: Border.all(
                                            color: context.shellBorderColor,
                                            width: 0.8,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.more_horiz_rounded,
                                          size: 18,
                                          color: job.isActive
                                              ? context.shellPrimaryTextColor
                                              : context.shellMutedTextColor,
                                        ),
                                      ),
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
          if (selectedJobs.isNotEmpty)
            Positioned(
              right: 18,
              bottom: 18,
              child: FloatingActionButton.extended(
                onPressed: () async {
                  await widget.onMultiplePartialDone(selectedJobs);
                  if (mounted) {
                    setState(() {
                      _selectedJobIds.clear();
                    });
                  }
                },
                icon: const Icon(Icons.playlist_add_check_rounded),
                label: Text('Partial Done ${selectedJobs.length}'),
              ),
            ),
        ],
      ),
    );
  }
}

String _cuttingJobItemSubtitle(ProductionCuttingJob job) {
  final List<String> parts = <String>[
    job.sku.trim(),
    job.variantLabel.trim(),
  ].where((String value) => value.isNotEmpty).toList(growable: false);

  if (parts.isEmpty) {
    final String fallback = job.productCode.trim();
    return fallback.isEmpty ? 'No variant details' : fallback;
  }

  return parts.join(' • ');
}

class _StageIssueItemTable extends StatelessWidget {
  const _StageIssueItemTable({
    required this.tab,
    required this.entries,
    required this.emptyMessage,
    required this.selectedIssueItemId,
    required this.warehouseName,
    required this.onSelect,
    required this.onHighlightEntry,
    required this.onActionSelected,
    this.expandBody = true,
  });

  final _QueueTableTab tab;
  final List<_StageIssueItemEntry> entries;
  final String emptyMessage;
  final String? selectedIssueItemId;
  final String warehouseName;
  final ValueChanged<_StageIssueItemEntry> onSelect;
  final ValueChanged<_StageIssueItemEntry> onHighlightEntry;
  final Future<void> Function(_StageIssueItemEntry, _IssueItemAction)
  onActionSelected;
  final bool expandBody;

  @override
  Widget build(BuildContext context) {
    const String firstHeader = 'Redo Item';
    const String stageHeader = 'Redo At';

    return Container(
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            decoration: BoxDecoration(
              color: context.shellPanelMutedColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border(
                bottom: BorderSide(color: context.shellBorderColor),
              ),
            ),
            child: Row(
              children: <Widget>[
                _StageTableHeaderCell(flex: 16, label: firstHeader),
                const _StageTableHeaderCell(flex: 28, label: 'PO Detail'),
                const _StageTableHeaderCell(flex: 24, label: 'Item'),
                _StageTableHeaderCell(flex: 16, label: stageHeader),
                const _StageTableHeaderCell(flex: 22, label: 'Reason'),
                const _StageTableHeaderCell(flex: 12, label: 'Status'),
                const _StageTableHeaderCell(flex: 16, label: 'Action'),
              ],
            ),
          ),
          if (expandBody)
            Expanded(
              child: entries.isEmpty
                  ? _StageEmptyState(message: emptyMessage)
                  : ListView.separated(
                      itemCount: entries.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: context.shellBorderColor),
                      itemBuilder: (BuildContext context, int index) {
                        final _StageIssueItemEntry entry = entries[index];
                        final bool isSelected =
                            selectedIssueItemId == entry.item.id;

                        return Material(
                          color: isSelected
                              ? context.shellPanelMutedColor
                              : Colors.transparent,
                          child: InkWell(
                            onTap: () => onSelect(entry),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 16,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Expanded(
                                    flex: 16,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        _StageStatusPill(
                                          label:
                                              'Unit #${entry.item.unitNumber}',
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          entry.item.shortId,
                                          style: context
                                              .theme
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                color: context
                                                    .shellPrimaryTextColor,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 28,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          entry.order.poNumber,
                                          style: context
                                              .theme
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                color: context
                                                    .shellPrimaryTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Line ${entry.line.lineNumber} / ${entry.order.customerName}',
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          warehouseName,
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Due ${_formatShortDate(entry.order.dueDate)}',
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 24,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          entry.line.productName,
                                          style: context
                                              .theme
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                color: context
                                                    .shellPrimaryTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          '${entry.line.productCode} / ${entry.line.sku}',
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${entry.line.color} / ${entry.line.size} / ${entry.line.unit}',
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 16,
                                    child: Text(
                                      entry.item.currentStageName ??
                                          entry.item.currentStageCode ??
                                          'No stage recorded',
                                      style: context.theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color:
                                                context.shellPrimaryTextColor,
                                          ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 22,
                                    child: Text(
                                      entry.item.holdReason
                                                  ?.trim()
                                                  .isNotEmpty ??
                                              false
                                          ? entry.item.holdReason!
                                          : 'No redo reason provided.',
                                      style: context.theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: context.shellMutedTextColor,
                                          ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 12,
                                    child: _StageStatusPill(label: 'Redo'),
                                  ),
                                  Expanded(
                                    flex: 16,
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: PopupMenuButton<_IssueItemAction>(
                                        onOpened: () => onHighlightEntry(entry),
                                        onSelected: (_IssueItemAction action) {
                                          onHighlightEntry(entry);
                                          onActionSelected(entry, action);
                                        },
                                        itemBuilder: (BuildContext context) =>
                                            const <
                                              PopupMenuEntry<_IssueItemAction>
                                            >[
                                              PopupMenuItem<_IssueItemAction>(
                                                value:
                                                    _IssueItemAction.proceedToNextStage(),
                                                child: Text(
                                                  'Proceed to next stage',
                                                ),
                                              ),
                                              PopupMenuItem<_IssueItemAction>(
                                                value:
                                                    _IssueItemAction.rejectItem(),
                                                child: Text('Reject item'),
                                              ),
                                            ],
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: context.shellPanelColor,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: context.shellBorderColor,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: <Widget>[
                                              Icon(
                                                Icons.more_horiz_rounded,
                                                size: 18,
                                                color: context
                                                    .shellPrimaryTextColor,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            )
          else
            entries.isEmpty
                ? _StageEmptyState(message: emptyMessage)
                : ListView.separated(
                    itemCount: entries.length,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: context.shellBorderColor),
                    itemBuilder: (BuildContext context, int index) {
                      final _StageIssueItemEntry entry = entries[index];
                      final bool isSelected =
                          selectedIssueItemId == entry.item.id;

                      return Material(
                        color: isSelected
                            ? context.shellPanelMutedColor
                            : Colors.transparent,
                        child: InkWell(
                          onTap: () => onSelect(entry),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 16,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(
                                  flex: 16,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      _StageStatusPill(
                                        label: 'Unit #${entry.item.unitNumber}',
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        entry.item.shortId,
                                        style: context
                                            .theme
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellPrimaryTextColor,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 28,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        entry.order.poNumber,
                                        style: context
                                            .theme
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellPrimaryTextColor,
                                            ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Line ${entry.line.lineNumber} / ${entry.order.customerName}',
                                        style: context
                                            .theme
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellMutedTextColor,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        warehouseName,
                                        style: context
                                            .theme
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellMutedTextColor,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Due ${_formatShortDate(entry.order.dueDate)}',
                                        style: context
                                            .theme
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellMutedTextColor,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 24,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        entry.line.productName,
                                        style: context
                                            .theme
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellPrimaryTextColor,
                                            ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${entry.line.productCode} / ${entry.line.sku}',
                                        style: context
                                            .theme
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellMutedTextColor,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${entry.line.color} / ${entry.line.size} / ${entry.line.unit}',
                                        style: context
                                            .theme
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color:
                                                  context.shellMutedTextColor,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Text(
                                    entry.item.currentStageName ??
                                        entry.item.currentStageCode ??
                                        'No stage recorded',
                                    style: context.theme.textTheme.bodyMedium
                                        ?.copyWith(
                                          color: context.shellPrimaryTextColor,
                                        ),
                                  ),
                                ),
                                Expanded(
                                  flex: 22,
                                  child: Text(
                                    entry.item.holdReason?.trim().isNotEmpty ??
                                            false
                                        ? entry.item.holdReason!
                                        : 'No redo reason provided.',
                                    style: context.theme.textTheme.bodyMedium
                                        ?.copyWith(
                                          color: context.shellMutedTextColor,
                                        ),
                                  ),
                                ),
                                Expanded(
                                  flex: 12,
                                  child: _StageStatusPill(label: 'Redo'),
                                ),
                                Expanded(
                                  flex: 16,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: PopupMenuButton<_IssueItemAction>(
                                      onOpened: () => onHighlightEntry(entry),
                                      onSelected: (_IssueItemAction action) {
                                        onHighlightEntry(entry);
                                        onActionSelected(entry, action);
                                      },
                                      itemBuilder: (BuildContext context) =>
                                          const <
                                            PopupMenuEntry<_IssueItemAction>
                                          >[
                                            PopupMenuItem<_IssueItemAction>(
                                              value:
                                                  _IssueItemAction.proceedToNextStage(),
                                              child: Text(
                                                'Proceed to next stage',
                                              ),
                                            ),
                                            PopupMenuItem<_IssueItemAction>(
                                              value:
                                                  _IssueItemAction.rejectItem(),
                                              child: Text('Reject item'),
                                            ),
                                          ],
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: context.shellPanelColor,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: context.shellBorderColor,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            Icon(
                                              Icons.more_horiz_rounded,
                                              size: 18,
                                              color:
                                                  context.shellPrimaryTextColor,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
        ],
      ),
    );
  }
}
