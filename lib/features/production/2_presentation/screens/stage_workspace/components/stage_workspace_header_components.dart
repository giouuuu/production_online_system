part of 'package:production_inventory_system/features/production/2_presentation/screens/production_stage_workspace_screen.dart';

class _StageSectionCard extends StatelessWidget {
  const _StageSectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
    this.headerTrailing,
    this.keepHeaderTrailingInline = false,
    this.expandChild = true,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final Widget? headerTrailing;
  final bool keepHeaderTrailingInline;
  final bool expandChild;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bool useStackedHeader =
                    headerTrailing != null &&
                    !keepHeaderTrailingInline &&
                    constraints.maxWidth < 960;
                final bool hasTitle = title.trim().isNotEmpty;
                final bool hasSubtitle = subtitle.trim().isNotEmpty;

                if (useStackedHeader) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      // if (hasTitle)
                      //   Text(
                      //     title,
                      //     style: context.theme.textTheme.titleLarge?.copyWith(
                      //       color: context.shellPrimaryTextColor,
                      //     ),
                      //   ),
                      if (hasSubtitle) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                      ],
                      if (hasTitle || hasSubtitle) const SizedBox(height: 14),
                      headerTrailing!,
                    ],
                  );
                }

                if (!hasTitle && !hasSubtitle && headerTrailing != null) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: headerTrailing!,
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (hasTitle || hasSubtitle)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            if (hasTitle)
                              Text(
                                title,
                                style: context.theme.textTheme.titleLarge
                                    ?.copyWith(
                                      color: context.shellPrimaryTextColor,
                                    ),
                              ),
                            if (hasSubtitle) ...<Widget>[
                              const SizedBox(height: 6),
                              Text(
                                subtitle,
                                style: context.theme.textTheme.bodyMedium
                                    ?.copyWith(
                                      color: context.shellMutedTextColor,
                                    ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    if (headerTrailing != null) ...<Widget>[
                      if (hasTitle || hasSubtitle) const SizedBox(width: 16),
                      Flexible(child: headerTrailing!),
                    ],
                  ],
                );
              },
            ),
          ),
          Divider(height: 1, color: context.shellBorderColor),
          if (expandChild)
            Expanded(
              child: Padding(padding: const EdgeInsets.all(18), child: child),
            )
          else
            Padding(padding: const EdgeInsets.all(18), child: child),
        ],
      ),
    );
  }
}

class _StageQueueSearchBar extends StatelessWidget {
  const _StageQueueSearchBar({
    required this.searchQuery,
    required this.selectedTab,
    required this.queueCount,
    required this.redoCount,
    required this.tempBinItemCount,
    required this.cuttingJobCount,
    required this.showCuttingJobs,
    required this.showTempBinItems,
    required this.isRefreshing,
    required this.useRowLayout,
    required this.poNumbers,
    required this.selectedPoNumber,
    required this.workingLineCount,
    required this.onSelectedTab,
    required this.onPoChanged,
    required this.onSearchChanged,
    required this.onClear,
    required this.onRefresh,
    required this.onShowWorkingLines,
    this.onShowStageScan,
    this.onStartCutting,
    this.canStartCutting = false,
  });

  final String searchQuery;
  final _QueueTableTab selectedTab;
  final int queueCount;
  final int redoCount;
  final int tempBinItemCount;
  final int cuttingJobCount;
  final bool showCuttingJobs;
  final bool showTempBinItems;
  final bool isRefreshing;
  final bool useRowLayout;
  final List<String> poNumbers;
  final String? selectedPoNumber;
  final int workingLineCount;
  final ValueChanged<_QueueTableTab> onSelectedTab;
  final ValueChanged<String?> onPoChanged;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClear;
  final VoidCallback onRefresh;
  final VoidCallback onShowWorkingLines;
  final VoidCallback? onShowStageScan;
  final VoidCallback? onStartCutting;
  final bool canStartCutting;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Widget tabs = _QueueTableTabs(
          selectedTab: selectedTab,
          queueCount: queueCount,
          redoCount: redoCount,
          tempBinItemCount: tempBinItemCount,
          cuttingJobCount: cuttingJobCount,
          showCuttingJobs: showCuttingJobs,
          showTempBinItems: showTempBinItems,
          onSelected: onSelectedTab,
        );
        final Widget searchField = TextField(
          onChanged: onSearchChanged,
          controller: TextEditingController(text: searchQuery)
            ..selection = TextSelection.collapsed(offset: searchQuery.length),
          decoration: InputDecoration(
            hintText: 'Search PO, customer, product, stage, or status...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: searchQuery.trim().isEmpty
                ? null
                : IconButton(
                    onPressed: onClear,
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Clear search',
                  ),
          ),
        );
        final Widget poFilter = _StagePoFilterField(
          poNumbers: poNumbers,
          selectedPoNumber: selectedPoNumber,
          onChanged: onPoChanged,
        );
        final Widget refreshButton = IconButton.filledTonal(
          onPressed: isRefreshing ? null : onRefresh,
          icon: isRefreshing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded),
          tooltip: 'Refresh stage',
        );
        final Widget workingLinesButton = IconButton.filledTonal(
          onPressed:
              onStartCutting != null && canStartCutting && workingLineCount == 0
              ? onStartCutting
              : onShowWorkingLines,
          icon: Badge(
            isLabelVisible: workingLineCount > 0,
            label: Text('$workingLineCount'),
            child: Icon(
              onStartCutting != null && canStartCutting && workingLineCount == 0
                  ? Icons.play_arrow_rounded
                  : Icons.precision_manufacturing_outlined,
            ),
          ),
          tooltip:
              onStartCutting != null && canStartCutting && workingLineCount == 0
              ? 'Start cutting'
              : 'Working lines',
        );
        final Widget? stageScanButton = onShowStageScan == null
            ? null
            : IconButton.filledTonal(
                onPressed: onShowStageScan,
                icon: const Icon(Icons.qr_code_scanner_rounded),
                tooltip: 'Scan item in stage',
              );

        if (!useRowLayout) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(child: tabs),
                  const SizedBox(width: 12),
                  workingLinesButton,
                  if (stageScanButton != null) ...<Widget>[
                    const SizedBox(width: 8),
                    stageScanButton,
                  ],
                  const SizedBox(width: 8),
                  refreshButton,
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Flexible(flex: 4, child: poFilter),
                  const SizedBox(width: 12),
                  Flexible(flex: 6, child: searchField),
                ],
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: tabs),
                const SizedBox(width: 12),
                workingLinesButton,
                if (stageScanButton != null) ...<Widget>[
                  const SizedBox(width: 8),
                  stageScanButton,
                ],
                const SizedBox(width: 8),
                refreshButton,
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                SizedBox(width: 240, child: poFilter),
                const SizedBox(width: 12),
                Expanded(child: searchField),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _StagePoFilterField extends StatefulWidget {
  const _StagePoFilterField({
    required this.poNumbers,
    required this.selectedPoNumber,
    required this.onChanged,
  });

  final List<String> poNumbers;
  final String? selectedPoNumber;
  final ValueChanged<String?> onChanged;

  @override
  State<_StagePoFilterField> createState() => _StagePoFilterFieldState();
}

class _StagePoFilterFieldState extends State<_StagePoFilterField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.selectedPoNumber ?? '');
    _focusNode = FocusNode();
  }

  @override
  void didUpdateWidget(covariant _StagePoFilterField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String nextValue = widget.selectedPoNumber ?? '';
    if (_controller.text != nextValue) {
      _controller.text = nextValue;
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Autocomplete<String>(
      textEditingController: _controller,
      focusNode: _focusNode,
      optionsBuilder: (TextEditingValue textEditingValue) {
        final String query = textEditingValue.text.trim().toLowerCase();
        if (query.isEmpty) {
          return widget.poNumbers;
        }
        return widget.poNumbers.where(
          (String poNumber) => poNumber.toLowerCase().contains(query),
        );
      },
      onSelected: widget.onChanged,
      fieldViewBuilder:
          (
            BuildContext context,
            TextEditingController textEditingController,
            FocusNode focusNode,
            VoidCallback onFieldSubmitted,
          ) {
            return TextField(
              controller: textEditingController,
              focusNode: focusNode,
              onTapOutside: (_) => focusNode.unfocus(),
              decoration: InputDecoration(
                hintText: 'Filter PO',
                labelText: 'Production Order',
                filled: true,
                fillColor: context.shellPanelMutedColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: context.shellBorderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: context.shellBorderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: context.shellAccentColor),
                ),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: textEditingController.text.trim().isEmpty
                    ? const Icon(Icons.arrow_drop_down_rounded)
                    : IconButton(
                        onPressed: () {
                          textEditingController.clear();
                          widget.onChanged(null);
                        },
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Clear PO filter',
                      ),
              ),
              onChanged: (String value) {
                if (value.trim().isEmpty && widget.selectedPoNumber != null) {
                  widget.onChanged(null);
                }
              },
              onSubmitted: (_) => onFieldSubmitted(),
            );
          },
      optionsViewBuilder:
          (
            BuildContext context,
            AutocompleteOnSelected<String> onSelected,
            Iterable<String> options,
          ) {
            final List<String> matches = options.toList(growable: false);
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(18),
                color: context.shellPanelColor,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 320,
                    maxHeight: 280,
                  ),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: matches.length,
                    itemBuilder: (BuildContext context, int index) {
                      final String poNumber = matches[index];
                      return InkWell(
                        onTap: () => onSelected(poNumber),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Text(
                            poNumber,
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellPrimaryTextColor,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            );
          },
    );
  }
}

class _QueueTableTabs extends StatelessWidget {
  const _QueueTableTabs({
    required this.selectedTab,
    required this.queueCount,
    required this.redoCount,
    required this.tempBinItemCount,
    required this.cuttingJobCount,
    required this.showCuttingJobs,
    required this.showTempBinItems,
    required this.onSelected,
  });

  final _QueueTableTab selectedTab;
  final int queueCount;
  final int redoCount;
  final int tempBinItemCount;
  final int cuttingJobCount;
  final bool showCuttingJobs;
  final bool showTempBinItems;
  final ValueChanged<_QueueTableTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final List<_QueueTableTab> availableTabs = _QueueTableTab.values
        .where((_QueueTableTab tab) {
          if (tab == _QueueTableTab.cuttingJobs) {
            return showCuttingJobs;
          }
          if (tab == _QueueTableTab.tempBinItems) {
            return showTempBinItems;
          }
          return true;
        })
        .toList(growable: false);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool useDropdown = constraints.maxWidth < 420;
        if (useDropdown) {
          return DropdownButtonFormField<_QueueTableTab>(
            initialValue: selectedTab,
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              filled: true,
              fillColor: context.shellPanelMutedColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: context.shellBorderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: context.shellBorderColor),
              ),
            ),
            items: availableTabs
                .map((_QueueTableTab tab) {
                  final int count = switch (tab) {
                    _QueueTableTab.queue => queueCount,
                    _QueueTableTab.redo => redoCount,
                    _QueueTableTab.tempBinItems => tempBinItemCount,
                    _QueueTableTab.cuttingJobs => cuttingJobCount,
                  };
                  return DropdownMenuItem<_QueueTableTab>(
                    value: tab,
                    child: Text('${tab.label}  $count'),
                  );
                })
                .toList(growable: false),
            onChanged: (_QueueTableTab? value) {
              if (value != null) {
                onSelected(value);
              }
            },
          );
        }

        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: context.shellPanelMutedColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.shellBorderColor),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: availableTabs.map((_QueueTableTab tab) {
                final bool selected = tab == selectedTab;
                final int count = switch (tab) {
                  _QueueTableTab.queue => queueCount,
                  _QueueTableTab.redo => redoCount,
                  _QueueTableTab.tempBinItems => tempBinItemCount,
                  _QueueTableTab.cuttingJobs => cuttingJobCount,
                };
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: TextButton(
                    onPressed: () => onSelected(tab),
                    style: TextButton.styleFrom(
                      backgroundColor: selected
                          ? context.shellPanelColor
                          : Colors.transparent,
                      foregroundColor: selected
                          ? context.shellPrimaryTextColor
                          : context.shellMutedTextColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text('${tab.label}  $count'),
                  ),
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }
}
