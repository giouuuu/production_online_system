part of 'package:production_inventory_system/features/production/2_presentation/screens/production_stage_workspace_screen.dart';

class _StageItemPanel extends StatefulWidget {
  const _StageItemPanel({
    required this.items,
    required this.queueItems,
    required this.redoItems,
    required this.completedStageLabel,
    required this.onMarkWholeDone,
    this.initialFilter = _ItemFilter.all,
  });

  final List<ProductionUnitItem> items;
  final List<ProductionUnitItem> queueItems;
  final List<ProductionUnitItem> redoItems;
  final String completedStageLabel;
  final VoidCallback onMarkWholeDone;
  final _ItemFilter initialFilter;

  @override
  State<_StageItemPanel> createState() => _StageItemPanelState();
}

class _StageItemPanelState extends State<_StageItemPanel> {
  late _ItemFilter _itemFilter;

  @override
  void initState() {
    super.initState();
    _itemFilter = widget.initialFilter;
  }

  @override
  Widget build(BuildContext context) {
    final List<ProductionUnitItem> visibleItems = switch (_itemFilter) {
      _ItemFilter.all => widget.items,
      _ItemFilter.queue => widget.queueItems,
      _ItemFilter.redo => widget.redoItems,
    };

    return Column(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: context.shellPanelMutedColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.shellBorderColor),
          ),
          child: Row(
            children: _ItemFilter.values.map((_ItemFilter filter) {
              final bool selected = _itemFilter == filter;
              final int count = switch (filter) {
                _ItemFilter.all => widget.items.length,
                _ItemFilter.queue => widget.queueItems.length,
                _ItemFilter.redo => widget.redoItems.length,
              };

              return Expanded(
                child: TextButton(
                  onPressed: () {
                    setState(() {
                      _itemFilter = filter;
                    });
                  },
                  style: TextButton.styleFrom(
                    backgroundColor: selected
                        ? context.shellPanelColor
                        : Colors.transparent,
                    foregroundColor: selected
                        ? context.shellPrimaryTextColor
                        : context.shellMutedTextColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text('${filter.label} $count'),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: visibleItems.isEmpty
              ? const _StageEmptyState(
                  message: 'No tracked items match this filter.',
                )
              : ListView.separated(
                  itemCount: visibleItems.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (BuildContext context, int index) {
                    final ProductionUnitItem item = visibleItems[index];
                    return _ProductionUnitItemCard(item: item);
                  },
                ),
        ),
      ],
    );
  }
}

class _ProductionUnitItemCard extends StatelessWidget {
  const _ProductionUnitItemCard({required this.item});

  final ProductionUnitItem item;

  List<_ItemTimelineEntry> _timelineEntries() {
    final List<_ItemTimelineEntry> entries = <_ItemTimelineEntry>[
      _ItemTimelineEntry(
        title: 'Current stage',
        value: item.currentStageName?.trim().isNotEmpty == true
            ? item.currentStageName!
            : item.currentStageCode?.trim().isNotEmpty == true
            ? item.currentStageCode!
            : 'No stage recorded',
        icon: Icons.factory_rounded,
      ),
      _ItemTimelineEntry(
        title: 'Current status',
        value: item.status.trim().isNotEmpty ? item.status : 'Unknown',
        icon: Icons.flag_rounded,
      ),
      _ItemTimelineEntry(
        title: 'Warehouse line',
        value: item.warehouseLineId?.trim().isNotEmpty == true
            ? item.warehouseLineId!
            : 'Not assigned',
        icon: Icons.alt_route_rounded,
      ),
    ];

    if (item.isHold) {
      entries.add(
        _ItemTimelineEntry(
          title: 'Hold',
          value: item.holdReason?.trim().isNotEmpty == true
              ? item.holdReason!
              : 'Item is currently on hold.',
          icon: Icons.pause_circle_rounded,
          isAlert: true,
        ),
      );
    }

    if (item.isStain) {
      entries.add(
        const _ItemTimelineEntry(
          title: 'Stain review',
          value: 'Item was flagged for stain handling.',
          icon: Icons.opacity_rounded,
          isAlert: true,
        ),
      );
    }

    if (item.isRedo) {
      entries.add(
        const _ItemTimelineEntry(
          title: 'Redo flow',
          value: 'Item is currently tracked as a redo item.',
          icon: Icons.refresh_rounded,
          isAlert: true,
        ),
      );
    }

    entries.add(
      _ItemTimelineEntry(
        title: 'Item IDs',
        value:
            'Unit #${item.unitNumber}\n'
            'Item ID: ${item.id}\n'
            'PO detail: ${item.productionOrderDetailId}',
        icon: Icons.badge_rounded,
      ),
    );

    return entries;
  }

  Future<void> _showTimelineDialog(BuildContext context) {
    final List<_ItemTimelineEntry> entries = _timelineEntries();
    return showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          scrollable: true,
          title: Text('Item Timeline • Unit #${item.unitNumber}'),
          content: SizedBox(
            width: 540,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  item.serialCode?.trim().isNotEmpty == true
                      ? item.serialCode!
                      : item.shortId,
                  style: context.theme.textTheme.titleSmall?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'This is a lightweight timeline built from the item state currently loaded in Flutter.',
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
                const SizedBox(height: 16),
                ...entries.asMap().entries.map((
                  MapEntry<int, _ItemTimelineEntry> entry,
                ) {
                  final bool isLast = entry.key == entries.length - 1;
                  return _ItemTimelineTile(entry: entry.value, isLast: isLast);
                }),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final String badgeLabel = item.isHold
        ? 'Hold'
        : _isRedoItem(item)
        ? 'Redo'
        : item.status.trim().toLowerCase() == 'rejected'
        ? 'Rejected'
        : 'Okay';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _showTimelineDialog(context),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.shellPanelMutedColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.shellBorderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: context.shellPanelColor,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: context.shellBorderColor),
                    ),
                    child: Text(
                      '#${item.unitNumber}',
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        color: context.shellPrimaryTextColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.shortId,
                      style: context.theme.textTheme.titleMedium?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: context.shellPanelColor,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: context.shellBorderColor),
                    ),
                    child: Text(
                      badgeLabel,
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        color: context.shellPrimaryTextColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                item.currentStageName ??
                    item.currentStageCode ??
                    'No stage recorded',
                style: context.theme.textTheme.bodyLarge?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                item.holdReason?.trim().isNotEmpty ?? false
                    ? item.holdReason!
                    : 'Tap to open this item timeline.',
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellMutedTextColor,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.timeline_rounded,
                    size: 16,
                    color: context.shellAccentColor,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'View timeline',
                    style: context.theme.textTheme.labelMedium?.copyWith(
                      color: context.shellAccentColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemTimelineEntry {
  const _ItemTimelineEntry({
    required this.title,
    required this.value,
    required this.icon,
    this.isAlert = false,
  });

  final String title;
  final String value;
  final IconData icon;
  final bool isAlert;
}

class _ItemTimelineTile extends StatelessWidget {
  const _ItemTimelineTile({required this.entry, required this.isLast});

  final _ItemTimelineEntry entry;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final Color accentColor = entry.isAlert
        ? context.theme.colorScheme.error
        : context.shellAccentColor;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 28,
            child: Column(
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Icon(entry.icon, size: 16, color: accentColor),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      color: context.shellBorderColor,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    entry.title,
                    style: context.theme.textTheme.labelLarge?.copyWith(
                      color: context.shellPrimaryTextColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry.value,
                    style: context.theme.textTheme.bodyMedium?.copyWith(
                      color: context.shellMutedTextColor,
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

enum _ItemFilter { all, queue, redo }

enum _QueueTableTab { queue, redo, tempBinItems, cuttingJobs }

enum _CuttingJobAction { done, partialDone, closeShort }

class _CuttingPartialDialogResult {
  const _CuttingPartialDialogResult(this.request);

  final _CuttingPartialRequest request;
}

class _CuttingPartialRequest {
  const _CuttingPartialRequest({
    required this.completedQuantity,
    required this.closeShort,
  });

  final int completedQuantity;
  final bool closeShort;
}

class _StageDoneRequest {
  const _StageDoneRequest({
    required this.completedQuantity,
    required this.productionItemIds,
    required this.nextWarehouseLineId,
  });

  final int? completedQuantity;
  final List<String>? productionItemIds;
  final String? nextWarehouseLineId;
}

enum _StageRowActionKind {
  assignWarehouseLine,
  releaseWarehouseLine,
  startCutting,
  prioritizeLine,
  markDone,
  inspect,
  passRemaining,
  packItem,
  holdItem,
  rejectItem,
  sendToStain,
}

class _StageRowAction {
  const _StageRowAction.assignWarehouseLine(this.warehouseLineId, this.label)
    : kind = _StageRowActionKind.assignWarehouseLine,
      icon = Icons.assignment_ind_rounded;

  const _StageRowAction.releaseWarehouseLine(this.warehouseLineId, this.label)
    : kind = _StageRowActionKind.releaseWarehouseLine,
      icon = Icons.link_off_rounded;

  const _StageRowAction.markDone()
    : kind = _StageRowActionKind.markDone,
      label = 'Done',
      warehouseLineId = null,
      icon = Icons.check_circle_rounded;

  const _StageRowAction.startCutting()
    : kind = _StageRowActionKind.startCutting,
      label = 'Start Cutting',
      warehouseLineId = null,
      icon = Icons.content_cut_rounded;

  const _StageRowAction.prioritizeLine()
    : kind = _StageRowActionKind.prioritizeLine,
      label = 'Prioritize Line',
      warehouseLineId = null,
      icon = Icons.priority_high_rounded;

  const _StageRowAction.inspect()
    : kind = _StageRowActionKind.inspect,
      label = 'Inspect',
      warehouseLineId = null,
      icon = Icons.fact_check_rounded;

  const _StageRowAction.passRemaining()
    : kind = _StageRowActionKind.passRemaining,
      label = 'Pass remaining',
      warehouseLineId = null,
      icon = Icons.playlist_add_check_circle_rounded;

  const _StageRowAction.packItem()
    : kind = _StageRowActionKind.packItem,
      label = 'Packed item',
      warehouseLineId = null,
      icon = Icons.inventory_2_rounded;

  const _StageRowAction.holdItem()
    : kind = _StageRowActionKind.holdItem,
      label = 'Hold item',
      warehouseLineId = null,
      icon = Icons.pause_circle_rounded;

  const _StageRowAction.rejectItem()
    : kind = _StageRowActionKind.rejectItem,
      label = 'Reject item',
      warehouseLineId = null,
      icon = Icons.cancel_outlined;

  const _StageRowAction.sendToStain()
    : kind = _StageRowActionKind.sendToStain,
      label = 'Send to stain',
      warehouseLineId = null,
      icon = Icons.colorize_rounded;

  final _StageRowActionKind kind;
  final String label;
  final String? warehouseLineId;
  final IconData icon;
}

class _ItemActionRequest {
  const _ItemActionRequest({required this.items, required this.reason});

  final List<ProductionUnitItem> items;
  final String reason;
}

class _QcInspectRequest {
  const _QcInspectRequest({
    required this.item,
    required this.resolution,
    this.returnStageId,
  });

  final ProductionUnitItem item;
  final String resolution;
  final String? returnStageId;
}

class _PackOpenBinRequest {
  const _PackOpenBinRequest({
    required this.itemIdentifier,
    required this.itemLabel,
    required this.selectedPackingGroupId,
    required this.openBinId,
    required this.openBinLabel,
  });

  final String itemIdentifier;
  final String itemLabel;
  final String selectedPackingGroupId;
  final String openBinId;
  final String openBinLabel;
}

class _PackModalBadge extends StatelessWidget {
  const _PackModalBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(context.tokens.pillRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Text(
        label,
        style: context.theme.textTheme.labelMedium?.copyWith(
          color: context.shellPrimaryTextColor,
        ),
      ),
    );
  }
}

class _PackOpenBinGridPanel extends StatelessWidget {
  const _PackOpenBinGridPanel({
    required this.group,
    required this.selectedBinId,
    required this.isSelectable,
    required this.restrictToExistingVariantBin,
    required this.onSelectBin,
  });

  final WarehouseStorageZoneGroupRecord? group;
  final String? selectedBinId;
  final bool Function(WarehouseStorageBinRecord bin) isSelectable;
  final bool restrictToExistingVariantBin;
  final ValueChanged<WarehouseStorageBinRecord> onSelectBin;

  @override
  Widget build(BuildContext context) {
    final WarehouseStorageZoneGroupRecord? activeGroup = group;

    return Container(
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(context.tokens.cardRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: activeGroup == null
            ? Center(
                child: Text(
                  'Select an open-bin section to inspect its slots.',
                  style: context.theme.textTheme.bodyMedium?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                  textAlign: TextAlign.center,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    activeGroup.name,
                    style: context.theme.textTheme.titleLarge?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Full layout for ${activeGroup.labelPrefix} with live slot status and packing selection.',
                    style: context.theme.textTheme.bodySmall?.copyWith(
                      color: context.shellMutedTextColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: activeGroup.bins.isEmpty
                        ? Center(
                            child: Text(
                              'No slots were generated for this section yet.',
                              style: context.theme.textTheme.bodyMedium
                                  ?.copyWith(
                                    color: context.shellMutedTextColor,
                                  ),
                              textAlign: TextAlign.center,
                            ),
                          )
                        : LayoutBuilder(
                            builder:
                                (
                                  BuildContext context,
                                  BoxConstraints constraints,
                                ) {
                                  final int layoutColumns =
                                      activeGroup.columnsCount < 1
                                      ? 1
                                      : activeGroup.columnsCount;
                                  final int maxColumnsThatFit =
                                      (constraints.maxWidth / 190)
                                          .floor()
                                          .clamp(1, layoutColumns);
                                  final int crossAxisCount =
                                      maxColumnsThatFit > 0
                                      ? maxColumnsThatFit
                                      : 1;

                                  return GridView.builder(
                                    itemCount: activeGroup.bins.length,
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: crossAxisCount,
                                          mainAxisSpacing: 10,
                                          crossAxisSpacing: 10,
                                          childAspectRatio: 1.42,
                                        ),
                                    itemBuilder:
                                        (BuildContext context, int index) {
                                          final WarehouseStorageBinRecord bin =
                                              activeGroup.bins[index];
                                          return _PackOpenBinCard(
                                            bin: bin,
                                            isSelected: selectedBinId == bin.id,
                                            isSelectable: isSelectable(bin),
                                            restrictToExistingVariantBin:
                                                restrictToExistingVariantBin,
                                            onTap: () => onSelectBin(bin),
                                          );
                                        },
                                  );
                                },
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _PackOpenBinCard extends StatelessWidget {
  const _PackOpenBinCard({
    required this.bin,
    required this.isSelected,
    required this.isSelectable,
    required this.restrictToExistingVariantBin,
    required this.onTap,
  });

  final WarehouseStorageBinRecord bin;
  final bool isSelected;
  final bool isSelectable;
  final bool restrictToExistingVariantBin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String? helperText = !bin.isActive
        ? 'Slot is inactive.'
        : bin.isFull
        ? 'Slot is full.'
        : restrictToExistingVariantBin && !isSelectable
        ? 'This variant is already assigned to another open bin.'
        : !isSelectable
        ? 'Variant does not match this PO detail.'
        : isSelected
        ? 'Selected for packing.'
        : null;

    final Color backgroundColor = !bin.isActive
        ? context.shellPanelMutedColor
        : isSelected
        ? context.shellAccentColor.withValues(alpha: 0.18)
        : bin.isOccupied
        ? context.shellPanelColor
        : context.shellCanvasColor;
    final Color borderColor = isSelected
        ? context.shellAccentColor
        : !bin.isActive
        ? context.shellBorderColor
        : bin.isFull
        ? context.theme.colorScheme.error
        : isSelectable
        ? context.shellBorderColor
        : context.shellMutedTextColor;

    return Material(
      color: backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: isSelectable ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          bin.cellLabel,
                          style: context.theme.textTheme.titleSmall?.copyWith(
                            color: context.shellPrimaryTextColor,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          bin.binCode,
                          style: context.theme.textTheme.bodySmall?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isSelected
                        ? context.shellAccentColor
                        : context.shellMutedTextColor,
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              _PackOpenBinStatusChip(
                bin: bin,
                isSelectable: isSelectable,
                restrictToExistingVariantBin: restrictToExistingVariantBin,
              ),
              const SizedBox(height: 6),
              Text(
                '${bin.packedItemCount} / ${bin.maxItemCount} items',
                style: context.theme.textTheme.labelMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
              if (bin.currentProductVariantLabel != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  bin.currentProductVariantLabel!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
              ],
              const Spacer(),
              if (helperText != null)
                Text(
                  helperText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PackOpenBinStatusChip extends StatelessWidget {
  const _PackOpenBinStatusChip({
    required this.bin,
    required this.isSelectable,
    required this.restrictToExistingVariantBin,
  });

  final WarehouseStorageBinRecord bin;
  final bool isSelectable;
  final bool restrictToExistingVariantBin;

  @override
  Widget build(BuildContext context) {
    final String label = !bin.isActive
        ? 'Inactive'
        : bin.isFull
        ? 'Full'
        : restrictToExistingVariantBin && !isSelectable
        ? 'Locked'
        : !isSelectable
        ? 'Mismatch'
        : bin.isOccupied
        ? 'Occupied'
        : 'Open';

    final Color backgroundColor = !bin.isActive
        ? context.shellPanelMutedColor
        : bin.isFull
        ? context.theme.colorScheme.error
        : restrictToExistingVariantBin && !isSelectable
        ? context.shellMutedTextColor
        : !isSelectable
        ? context.shellMutedTextColor
        : bin.isOccupied
        ? context.shellAccentColor
        : context.shellPanelMutedColor;
    final Color textColor = !bin.isActive
        ? context.shellPrimaryTextColor
        : bin.isFull
        ? context.theme.colorScheme.onError
        : restrictToExistingVariantBin && !isSelectable
        ? context.shellPanelColor
        : !isSelectable
        ? context.shellPanelColor
        : bin.isOccupied
        ? context.shellPanelColor
        : context.shellPrimaryTextColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: context.theme.textTheme.bodySmall?.copyWith(
          color: textColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
