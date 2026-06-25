import 'package:flutter/material.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/app/widgets/branded_loading_indicator.dart';
import 'package:production_inventory_system/core/shared/widgets/module_workspace_view.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_sku_location_snapshot.dart';
import 'package:production_inventory_system/features/inventory/1_domain/services/inventory_enrollment_service.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_storage_zone.dart';

class InventoryWorkspaceScreenProvider extends StatelessWidget {
  const InventoryWorkspaceScreenProvider({required this.viewKey, super.key});

  final String viewKey;

  @override
  Widget build(BuildContext context) {
    return InventoryWorkspaceScreen(viewKey: viewKey);
  }
}

class InventoryWorkspaceScreen extends StatelessWidget {
  const InventoryWorkspaceScreen({required this.viewKey, super.key});

  final String viewKey;

  @override
  Widget build(BuildContext context) {
    if (viewKey == 'sku-locations') {
      return const _InventorySkuLocationsScreen();
    }

    final ModuleWorkspaceContent content = switch (viewKey) {
      'movements' => const ModuleWorkspaceContent(
        badge: 'Movements',
        title: 'Scan-led stock movement control',
        description:
            'Watch inbound receipts, internal transfers, and outbound moves through a single movement-focused lens.',
        metrics: <WorkspaceMetric>[
          WorkspaceMetric(
            label: 'Transfers Today',
            value: '214',
            changeLabel: 'Mostly open-bin replenishment',
          ),
          WorkspaceMetric(
            label: 'Blocked Moves',
            value: '5',
            changeLabel: 'Validation prevented bad placement',
          ),
          WorkspaceMetric(
            label: 'Pending Sync',
            value: '2',
            changeLabel: 'Offline queue is nearly clear',
          ),
        ],
        leftCollection: WorkspaceCollection(
          title: 'Movement health',
          description: 'How stock is behaving across the day.',
          items: <String>[
            'Inbound receipts are landing without backlog.',
            'Transfer volume is highest in open-bin lanes.',
            'Outbound moves slowed briefly during recount review.',
          ],
        ),
        rightCollection: WorkspaceCollection(
          title: 'Next checks',
          description: 'Useful pivots for inventory control leads.',
          items: <String>[
            'Audit blocked moves by operator and location.',
            'Review the oldest unsynced stock mutation.',
            'Compare transfer velocity against production release.',
          ],
        ),
      ),
      _ => const ModuleWorkspaceContent(
        badge: 'Inventory Integrity',
        title: 'Stock movement and location confidence',
        description:
            'Track stock health with SKU discipline, movement scans, and storage posture aligned to warehouse rules.',
        metrics: <WorkspaceMetric>[
          WorkspaceMetric(
            label: 'SKUs Tracked',
            value: '1,284',
            changeLabel: '34 updated today',
          ),
          WorkspaceMetric(
            label: 'Open Bin Items',
            value: '18,920',
            changeLabel: 'Auto-assigned by quantity rule',
          ),
          WorkspaceMetric(
            label: 'Cycle Count Drift',
            value: '0.8%',
            changeLabel: 'Below risk threshold',
          ),
        ],
        leftCollection: WorkspaceCollection(
          title: 'Storage rules',
          description: 'The warehouse logic encoded into the UI language.',
          items: <String>[
            'Locations cannot mix more than one SKU.',
            'Less than 60 pcs routes to open bin.',
            '60 pcs or more routes to bulk storage.',
          ],
        ),
        rightCollection: WorkspaceCollection(
          title: 'Attention list',
          description: 'Inventory events that deserve a closer look.',
          items: <String>[
            '5 locations require recount after variance scan.',
            '2 bulk zones nearing replenishment threshold.',
            '1 dispatch zone blocked by packing confirmation mismatch.',
          ],
        ),
      ),
    };

    return ModuleWorkspaceView(content: content);
  }
}

class _InventorySkuLocationsScreen extends StatefulWidget {
  const _InventorySkuLocationsScreen();

  @override
  State<_InventorySkuLocationsScreen> createState() =>
      _InventorySkuLocationsScreenState();
}

class _InventorySkuLocationsScreenState
    extends State<_InventorySkuLocationsScreen> {
  InventorySkuLocationSnapshot? _snapshot;
  bool _isLoading = true;
  String? _error;
  String _searchQuery = '';
  _SkuZoneFilter _zoneFilter = _SkuZoneFilter.all;
  String? _selectedVariantId;
  String? _lastWarehouseId;
  int? _lastInventoryRefreshToken;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppSessionController session = AppSessionScope.of(context);
    final String? warehouseId = session.selectedWarehouse?.id;
    final int refreshToken = session.inventoryRefreshToken;
    if (_lastWarehouseId != warehouseId) {
      _lastWarehouseId = warehouseId;
      _lastInventoryRefreshToken = refreshToken;
      _loadSnapshot();
      return;
    }

    if (_lastInventoryRefreshToken != refreshToken) {
      _lastInventoryRefreshToken = refreshToken;
      _loadSnapshot();
    }
  }

  Future<void> _loadSnapshot() async {
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null) {
      setState(() {
        _snapshot = null;
        _error = 'Select a warehouse first to inspect SKU locations.';
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final InventorySkuLocationSnapshot snapshot =
          await getIt<InventoryEnrollmentService>().fetchSkuLocationSnapshot(
            warehouseId: warehouseId,
          );
      if (!mounted) {
        return;
      }

      setState(() {
        _snapshot = snapshot;
        _selectedVariantId = _resolveSelectedVariantId(
          previousVariantId: _selectedVariantId,
          variants: snapshot.variants,
        );
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _error = 'Unable to load SKU location inventory right now.';
      });
    }
  }

  String? _resolveSelectedVariantId({
    required String? previousVariantId,
    required List<InventorySkuLocationVariantSummary> variants,
  }) {
    if (previousVariantId == null) {
      return null;
    }

    for (final InventorySkuLocationVariantSummary variant in variants) {
      if (variant.variant.id == previousVariantId) {
        return previousVariantId;
      }
    }
    return null;
  }

  Future<void> _openZoneLocationsModal({
    required InventorySkuLocationVariantSummary summary,
    required WarehouseZoneType zoneType,
  }) async {
    final List<InventorySkuLocationEntry> zoneLocations = summary.locations
        .where((InventorySkuLocationEntry entry) => entry.zoneType == zoneType)
        .toList(growable: false);
    if (zoneLocations.isEmpty) {
      return;
    }

    setState(() {
      _selectedVariantId = summary.variant.id;
    });

    await showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return _SkuZoneLocationsModal(
          summary: summary,
          zoneType: zoneType,
          locations: zoneLocations,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: BrandedLoadingIndicator());
    }

    if (_error != null) {
      return _InventorySkuStateCard(
        title: 'SKU Locations Unavailable',
        message: _error!,
        onRetry: _loadSnapshot,
      );
    }

    final InventorySkuLocationSnapshot snapshot = _snapshot!;
    final List<InventorySkuLocationVariantSummary> filteredVariants = snapshot
        .variants
        .where((InventorySkuLocationVariantSummary summary) {
          final bool matchesSearch =
              _searchQuery.trim().isEmpty ||
              summary.searchIndex.contains(_searchQuery.trim().toLowerCase());
          final bool matchesZone = switch (_zoneFilter) {
            _SkuZoneFilter.all => true,
            _SkuZoneFilter.open => summary.openUnits > 0,
            _SkuZoneFilter.bulk => summary.bulkUnits > 0,
            _SkuZoneFilter.pick => summary.pickUnits > 0,
          };
          return matchesSearch && matchesZone;
        })
        .toList();

    final InventorySkuLocationVariantSummary? selectedVariant = filteredVariants
        .where((InventorySkuLocationVariantSummary summary) {
          return summary.variant.id == _selectedVariantId;
        })
        .cast<InventorySkuLocationVariantSummary?>()
        .firstWhere(
          (InventorySkuLocationVariantSummary? summary) => summary != null,
          orElse: () => null,
        );

    final bool isNarrow = MediaQuery.sizeOf(context).width < 1180;
    final session = AppSessionScope.of(context);

    return SingleChildScrollView(
      padding: EdgeInsets.all(context.tokens.pagePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _SkuLocationToolbar(
            searchQuery: _searchQuery,
            zoneFilter: _zoneFilter,
            warehouseLabel:
                session.selectedWarehouse?.name ?? 'No warehouse selected',
            filteredVariantCount: filteredVariants.length,
            filteredUnitCount: filteredVariants.fold<int>(
              0,
              (int sum, InventorySkuLocationVariantSummary item) =>
                  sum + item.totalUnits,
            ),
            onSearchChanged: (String value) {
              setState(() {
                _searchQuery = value;
              });
            },
            onZoneFilterChanged: (_SkuZoneFilter filter) {
              setState(() {
                _zoneFilter = filter;
              });
            },
            onClear: () {
              setState(() {
                _searchQuery = '';
                _zoneFilter = _SkuZoneFilter.all;
              });
            },
          ),
          const SizedBox(height: 24),
          if (isNarrow)
            Column(
              children: <Widget>[
                _SkuLocationsTableCard(
                  variants: filteredVariants,
                  selectedVariantId: selectedVariant?.variant.id,
                  onOpenZoneLocations: _openZoneLocationsModal,
                  onSelectVariant:
                      (InventorySkuLocationVariantSummary summary) {
                        setState(() {
                          _selectedVariantId = summary.variant.id;
                        });
                      },
                ),
                if (selectedVariant != null) ...<Widget>[
                  const SizedBox(height: 20),
                  _SkuLocationSidebar(
                    snapshot: snapshot,
                    selectedVariant: selectedVariant,
                  ),
                ],
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  flex: selectedVariant == null ? 1 : 10,
                  child: _SkuLocationsTableCard(
                    variants: filteredVariants,
                    selectedVariantId: selectedVariant?.variant.id,
                    onOpenZoneLocations: _openZoneLocationsModal,
                    onSelectVariant:
                        (InventorySkuLocationVariantSummary summary) {
                          setState(() {
                            _selectedVariantId = summary.variant.id;
                          });
                        },
                  ),
                ),
                if (selectedVariant != null) ...<Widget>[
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 4,
                    child: _SkuLocationSidebar(
                      snapshot: snapshot,
                      selectedVariant: selectedVariant,
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

enum _SkuZoneFilter { all, open, bulk, pick }

class _SkuLocationToolbar extends StatelessWidget {
  const _SkuLocationToolbar({
    required this.searchQuery,
    required this.zoneFilter,
    required this.warehouseLabel,
    required this.filteredVariantCount,
    required this.filteredUnitCount,
    required this.onSearchChanged,
    required this.onZoneFilterChanged,
    required this.onClear,
  });

  final String searchQuery;
  final _SkuZoneFilter zoneFilter;
  final String warehouseLabel;
  final int filteredVariantCount;
  final int filteredUnitCount;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<_SkuZoneFilter> onZoneFilterChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          SizedBox(
            width: 640,
            child: TextField(
              onChanged: onSearchChanged,
              controller: TextEditingController(text: searchQuery)
                ..selection = TextSelection.collapsed(
                  offset: searchQuery.length,
                ),
              decoration: const InputDecoration(
                hintText:
                    'Search SKU, product, variant, or storage location...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          _SkuFilterChip(
            label: 'All zones',
            selected: zoneFilter == _SkuZoneFilter.all,
            onTap: () => onZoneFilterChanged(_SkuZoneFilter.all),
          ),
          _SkuFilterChip(
            label: 'Open bins',
            selected: zoneFilter == _SkuZoneFilter.open,
            onTap: () => onZoneFilterChanged(_SkuZoneFilter.open),
          ),
          _SkuFilterChip(
            label: 'Bulk',
            selected: zoneFilter == _SkuZoneFilter.bulk,
            onTap: () => onZoneFilterChanged(_SkuZoneFilter.bulk),
          ),
          _SkuFilterChip(
            label: 'Pick',
            selected: zoneFilter == _SkuZoneFilter.pick,
            onTap: () => onZoneFilterChanged(_SkuZoneFilter.pick),
          ),
          OutlinedButton(onPressed: onClear, child: const Text('Clear')),
          _InfoPill(icon: Icons.warehouse_rounded, label: warehouseLabel),
          _InfoPill(label: '$filteredVariantCount variants'),
          _InfoPill(label: '$filteredUnitCount units'),
        ],
      ),
    );
  }
}

class _SkuFilterChip extends StatelessWidget {
  const _SkuFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: selected
              ? context.shellPanelColor
              : Colors.transparent,
          foregroundColor: context.shellPrimaryTextColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: context.shellBorderColor),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
        child: Text(label),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 16, color: context.shellPrimaryTextColor),
            const SizedBox(width: 8),
          ],
          Text(
            label,
            style: context.theme.textTheme.bodyMedium?.copyWith(
              color: context.shellPrimaryTextColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SkuLocationsTableCard extends StatelessWidget {
  const _SkuLocationsTableCard({
    required this.variants,
    required this.selectedVariantId,
    required this.onOpenZoneLocations,
    required this.onSelectVariant,
  });

  final List<InventorySkuLocationVariantSummary> variants;
  final String? selectedVariantId;
  final Future<void> Function({
    required InventorySkuLocationVariantSummary summary,
    required WarehouseZoneType zoneType,
  })
  onOpenZoneLocations;
  final ValueChanged<InventorySkuLocationVariantSummary> onSelectVariant;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
            decoration: BoxDecoration(
              color: context.shellPanelColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              border: Border(
                bottom: BorderSide(color: context.shellBorderColor),
              ),
            ),
            child: const Row(
              children: <Widget>[
                _SkuTableHeader(flex: 42, label: 'Variant'),
                _SkuTableHeader(flex: 14, label: 'Total'),
                _SkuTableHeader(flex: 14, label: 'Open'),
                _SkuTableHeader(flex: 14, label: 'Bulk'),
                _SkuTableHeader(flex: 16, label: 'Pick'),
              ],
            ),
          ),
          if (variants.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 64),
              child: Center(
                child: Text(
                  'No finished inventory matches the current search.',
                  style: context.theme.textTheme.titleMedium?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: variants.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, color: context.shellBorderColor),
              itemBuilder: (BuildContext context, int index) {
                final InventorySkuLocationVariantSummary summary =
                    variants[index];
                final bool isSelected = summary.variant.id == selectedVariantId;
                return Material(
                  color: isSelected
                      ? context.shellPanelColor
                      : Colors.transparent,
                  child: InkWell(
                    onTap: () => onSelectVariant(summary),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 18,
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            flex: 42,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  summary.variant.productName,
                                  style: context.theme.textTheme.titleMedium
                                      ?.copyWith(
                                        color: context.shellPrimaryTextColor,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${summary.variant.sku} / ${summary.variant.color} / ${summary.variant.size}',
                                  style: context.theme.textTheme.bodyMedium
                                      ?.copyWith(
                                        color: context.shellMutedTextColor,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          _SkuTableValue(
                            flex: 14,
                            value: '${summary.totalUnits}',
                          ),
                          _SkuTableValue(
                            flex: 14,
                            value: '${summary.openUnits}',
                            icon: Icons.grid_view_rounded,
                            enabled: summary.openUnits > 0,
                            onTap: () => onOpenZoneLocations(
                              summary: summary,
                              zoneType: WarehouseZoneType.openBin,
                            ),
                          ),
                          _SkuTableValue(
                            flex: 14,
                            value: '${summary.bulkUnits}',
                            icon: Icons.inventory_2_rounded,
                            enabled: summary.bulkUnits > 0,
                            onTap: () => onOpenZoneLocations(
                              summary: summary,
                              zoneType: WarehouseZoneType.bulkZone,
                            ),
                          ),
                          _SkuTableValue(
                            flex: 16,
                            value: '${summary.pickUnits}',
                            icon: Icons.storefront_rounded,
                            enabled: summary.pickUnits > 0,
                            onTap: () => onOpenZoneLocations(
                              summary: summary,
                              zoneType: WarehouseZoneType.pickZone,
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

class _SkuTableHeader extends StatelessWidget {
  const _SkuTableHeader({required this.flex, required this.label});

  final int flex;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Text(
        label.toUpperCase(),
        style: context.theme.textTheme.labelMedium?.copyWith(
          color: context.shellMutedTextColor,
          letterSpacing: 2.2,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SkuTableValue extends StatelessWidget {
  const _SkuTableValue({
    required this.flex,
    required this.value,
    this.icon,
    this.enabled = false,
    this.onTap,
  });

  final int flex;
  final String value;
  final IconData? icon;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    Icon(
                      icon,
                      size: 16,
                      color: enabled
                          ? context.shellAccentColor
                          : context.shellMutedTextColor,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    value,
                    style: context.theme.textTheme.titleMedium?.copyWith(
                      color: context.shellPrimaryTextColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SkuLocationSidebar extends StatelessWidget {
  const _SkuLocationSidebar({
    required this.snapshot,
    required this.selectedVariant,
  });

  final InventorySkuLocationSnapshot snapshot;
  final InventorySkuLocationVariantSummary? selectedVariant;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        _SidebarCard(
          icon: Icons.inventory_2_outlined,
          title: 'Finished Units',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${snapshot.totalFinishedUnits}',
                style: context.theme.textTheme.displaySmall?.copyWith(
                  color: context.shellPrimaryTextColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Only completed items currently stored in warehouse zones.',
                style: context.theme.textTheme.bodyLarge?.copyWith(
                  color: context.shellMutedTextColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _SidebarCard(
          icon: Icons.hub_outlined,
          title: 'Zone Split',
          child: Text(
            'Open ${snapshot.openUnits} / Bulk ${snapshot.bulkUnits} / Pick ${snapshot.pickUnits}',
            style: context.theme.textTheme.headlineSmall?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
        ),
        const SizedBox(height: 20),
        _SidebarCard(
          minHeight: 420,
          child: selectedVariant == null
              ? _SidebarEmptyState(
                  title: 'Select a variant',
                  message:
                      'Pick a variant from the inventory list to see the exact open-bin, bulk, and pick-zone breakdown.',
                )
              : _VariantLocationDetail(selectedVariant: selectedVariant!),
        ),
      ],
    );
  }
}

class _SidebarCard extends StatelessWidget {
  const _SidebarCard({
    this.icon,
    this.title,
    this.minHeight,
    required this.child,
  });

  final IconData? icon;
  final String? title;
  final double? minHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: minHeight == null
          ? null
          : BoxConstraints(minHeight: minHeight!),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (title != null) ...<Widget>[
            Row(
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, color: context.shellMutedTextColor),
                  const SizedBox(width: 12),
                ],
                Text(
                  title!.toUpperCase(),
                  style: context.theme.textTheme.titleMedium?.copyWith(
                    color: context.shellMutedTextColor,
                    letterSpacing: 2.4,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
          child,
        ],
      ),
    );
  }
}

class _SidebarEmptyState extends StatelessWidget {
  const _SidebarEmptyState({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.theme.textTheme.headlineSmall?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.theme.textTheme.bodyLarge?.copyWith(
                color: context.shellMutedTextColor,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VariantLocationDetail extends StatelessWidget {
  const _VariantLocationDetail({required this.selectedVariant});

  final InventorySkuLocationVariantSummary selectedVariant;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          selectedVariant.variant.productName,
          style: context.theme.textTheme.headlineSmall?.copyWith(
            color: context.shellPrimaryTextColor,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${selectedVariant.variant.sku} / ${selectedVariant.variant.color} / ${selectedVariant.variant.size}',
          style: context.theme.textTheme.bodyLarge?.copyWith(
            color: context.shellMutedTextColor,
          ),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            _InfoPill(label: 'Open ${selectedVariant.openUnits}'),
            _InfoPill(label: 'Bulk ${selectedVariant.bulkUnits}'),
            _InfoPill(label: 'Pick ${selectedVariant.pickUnits}'),
          ],
        ),
        const SizedBox(height: 24),
        ...selectedVariant.locations.map((InventorySkuLocationEntry entry) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.shellPanelColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.shellBorderColor),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          entry.zoneName,
                          style: context.theme.textTheme.titleMedium?.copyWith(
                            color: context.shellPrimaryTextColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            _zoneLabel(entry.zoneType),
                            entry.binCode,
                            entry.cellLabel,
                            if (entry.entryCode?.trim().isNotEmpty ?? false)
                              entry.entryCode!,
                          ].join(' • '),
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${entry.quantity}',
                    style: context.theme.textTheme.headlineSmall?.copyWith(
                      color: context.shellPrimaryTextColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  String _zoneLabel(WarehouseZoneType zoneType) {
    return switch (zoneType) {
      WarehouseZoneType.openBin => 'Open Bin',
      WarehouseZoneType.bulkZone => 'Bulk',
      WarehouseZoneType.pickZone => 'Pick',
    };
  }
}

class _SkuZoneLocationsModal extends StatelessWidget {
  const _SkuZoneLocationsModal({
    required this.summary,
    required this.zoneType,
    required this.locations,
  });

  final InventorySkuLocationVariantSummary summary;
  final WarehouseZoneType zoneType;
  final List<InventorySkuLocationEntry> locations;

  @override
  Widget build(BuildContext context) {
    final String zoneLabel = _zoneLabel(zoneType);
    final IconData zoneIcon = _zoneIcon(zoneType);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 860, maxHeight: 760),
        decoration: BoxDecoration(
          color: context.shellPanelColor,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: context.shellBorderColor),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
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
                        Row(
                          children: <Widget>[
                            Icon(
                              zoneIcon,
                              color: context.shellAccentColor,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '$zoneLabel Locations',
                              style: context.theme.textTheme.headlineSmall
                                  ?.copyWith(
                                    color: context.shellPrimaryTextColor,
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          summary.variant.productName,
                          style: context.theme.textTheme.titleLarge?.copyWith(
                            color: context.shellPrimaryTextColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${summary.variant.sku} / ${summary.variant.color} / ${summary.variant.size}',
                          style: context.theme.textTheme.bodyLarge?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Expanded(
                child: ListView.separated(
                  itemCount: locations.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (BuildContext context, int index) {
                    final InventorySkuLocationEntry entry = locations[index];
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: context.shellPanelMutedColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: context.shellBorderColor),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: context.shellPanelColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: context.shellBorderColor,
                              ),
                            ),
                            child: Icon(
                              zoneIcon,
                              color: context.shellAccentColor,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  entry.zoneName,
                                  style: context.theme.textTheme.titleMedium
                                      ?.copyWith(
                                        color: context.shellPrimaryTextColor,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [
                                    zoneLabel,
                                    entry.binCode,
                                    entry.cellLabel,
                                    if (entry.entryCode?.trim().isNotEmpty ??
                                        false)
                                      entry.entryCode!,
                                  ].join(' • '),
                                  style: context.theme.textTheme.bodyMedium
                                      ?.copyWith(
                                        color: context.shellMutedTextColor,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${entry.quantity}',
                            style: context.theme.textTheme.headlineSmall
                                ?.copyWith(
                                  color: context.shellPrimaryTextColor,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _zoneLabel(WarehouseZoneType zoneType) {
    return switch (zoneType) {
      WarehouseZoneType.openBin => 'Open Bin',
      WarehouseZoneType.bulkZone => 'Bulk',
      WarehouseZoneType.pickZone => 'Pick',
    };
  }

  static IconData _zoneIcon(WarehouseZoneType zoneType) {
    return switch (zoneType) {
      WarehouseZoneType.openBin => Icons.grid_view_rounded,
      WarehouseZoneType.bulkZone => Icons.inventory_2_rounded,
      WarehouseZoneType.pickZone => Icons.storefront_rounded,
    };
  }
}

class _InventorySkuStateCard extends StatelessWidget {
  const _InventorySkuStateCard({
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final String title;
  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: context.shellPanelMutedColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: context.shellBorderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              title,
              style: context.theme.textTheme.titleLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.theme.textTheme.bodyLarge?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
