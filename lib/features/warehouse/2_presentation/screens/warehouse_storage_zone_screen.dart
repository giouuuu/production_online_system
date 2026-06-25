import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_colors.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/app/widgets/branded_loading_indicator.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/inventory/0_data/models/inventory_product_variant_lookup.dart';
import 'package:production_inventory_system/features/inventory/1_domain/services/inventory_enrollment_service.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_storage_zone.dart';
import 'package:production_inventory_system/features/warehouse/1_domain/services/warehouse_storage_service.dart';
import 'package:production_inventory_system/features/warehouse/1_domain/warehouse_manual_add_rules.dart';

class WarehouseStorageZoneScreenProvider extends StatelessWidget {
  const WarehouseStorageZoneScreenProvider({required this.zoneType, super.key});

  final WarehouseZoneType zoneType;

  @override
  Widget build(BuildContext context) {
    return WarehouseStorageZoneScreen(zoneType: zoneType);
  }
}

class WarehouseStorageGroupPreviewDialog extends StatelessWidget {
  const WarehouseStorageGroupPreviewDialog({
    required this.zoneType,
    required this.group,
    super.key,
  });

  final WarehouseZoneType zoneType;
  final WarehouseStorageZoneGroupRecord group;

  @override
  Widget build(BuildContext context) {
    return _StorageGroupModal(
      zoneType: zoneType,
      resolveGroup: () => group,
      isSavingResolver: () => false,
      onOpenActions: (WarehouseStorageBinRecord bin) async {},
      showManualAddAction: false,
      onMenuAction:
          (WarehouseStorageBinRecord bin, _ZoneAction action) async {},
    );
  }
}

class WarehouseStorageZoneScreen extends StatefulWidget {
  const WarehouseStorageZoneScreen({required this.zoneType, super.key});

  final WarehouseZoneType zoneType;

  @override
  State<WarehouseStorageZoneScreen> createState() =>
      _WarehouseStorageZoneScreenState();
}

class _WarehouseStorageZoneScreenState
    extends State<WarehouseStorageZoneScreen> {
  final ValueNotifier<int> _groupModalRefreshTick = ValueNotifier<int>(0);
  List<WarehouseStorageZoneGroupRecord> _allGroups =
      <WarehouseStorageZoneGroupRecord>[];
  List<InventoryProductVariantLookup> _variantOptions =
      <InventoryProductVariantLookup>[];
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;
  String? _lastWarehouseId;
  String? _selectedGroupId;
  String _searchQuery = '';

  @override
  void dispose() {
    _groupModalRefreshTick.dispose();
    super.dispose();
  }

  List<WarehouseStorageZoneGroupRecord> get _displayGroups {
    final String query = _searchQuery.trim().toLowerCase();
    final List<WarehouseStorageZoneGroupRecord> filtered = _allGroups.where((
      WarehouseStorageZoneGroupRecord group,
    ) {
      if (group.zoneType != widget.zoneType) {
        return false;
      }

      if (query.isEmpty) {
        return true;
      }

      final bool matchesGroup = <String>[
        group.name,
        group.labelPrefix,
        '${group.rowsCount} x ${group.columnsCount}',
      ].any((String value) => value.toLowerCase().contains(query));
      final bool matchesBin = group.bins.any((WarehouseStorageBinRecord bin) {
        return <String>[
          bin.cellLabel,
          bin.binCode,
          bin.currentProductVariantLabel ?? '',
          bin.note ?? '',
        ].any((String value) => value.toLowerCase().contains(query));
      });

      return matchesGroup || matchesBin;
    }).toList();

    filtered.sort(
      (
        WarehouseStorageZoneGroupRecord left,
        WarehouseStorageZoneGroupRecord right,
      ) => left.name.compareTo(right.name),
    );

    return filtered;
  }

  WarehouseStorageZoneGroupRecord? get _selectedGroup {
    final List<WarehouseStorageZoneGroupRecord> groups = _displayGroups;
    if (groups.isEmpty) {
      return null;
    }

    for (final WarehouseStorageZoneGroupRecord group in groups) {
      if (group.id == _selectedGroupId) {
        return group;
      }
    }

    return groups.first;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (_lastWarehouseId != warehouseId) {
      _lastWarehouseId = warehouseId;
      _variantOptions = <InventoryProductVariantLookup>[];
      _loadZoneData();
    }
  }

  Future<void> _loadZoneData() async {
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;

    if (warehouseId == null) {
      setState(() {
        _allGroups = <WarehouseStorageZoneGroupRecord>[];
        _isLoading = false;
        _loadError = 'Select a warehouse first to manage storage zones.';
      });
      _notifyGroupModalRefresh();
      return;
    }

    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    _notifyGroupModalRefresh();

    try {
      final List<WarehouseZoneType> requestedZoneTypes = <WarehouseZoneType>{
        widget.zoneType,
        if (widget.zoneType != WarehouseZoneType.bulkZone)
          WarehouseZoneType.bulkZone,
      }.toList();

      final List<dynamic> response =
          await Future.wait<dynamic>(<Future<dynamic>>[
            getIt<WarehouseStorageService>().fetchStorageZoneGroups(
              warehouseId: warehouseId,
              zoneTypes: requestedZoneTypes,
            ),
          ]);

      if (!mounted) {
        return;
      }

      final List<WarehouseStorageZoneGroupRecord> groups =
          response[0] as List<WarehouseStorageZoneGroupRecord>;

      setState(() {
        _allGroups = groups;
        _isLoading = false;
        _selectedGroupId = _resolveNextSelectedGroupId(
          previousGroupId: _selectedGroupId,
          groups: groups,
        );
      });
      _notifyGroupModalRefresh();
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _loadError =
            'Unable to load ${widget.zoneType.label.toLowerCase()} right now.';
      });
      _notifyGroupModalRefresh();
    }
  }

  Future<List<InventoryProductVariantLookup>> _loadVariantOptions({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _variantOptions.isNotEmpty) {
      return _variantOptions;
    }

    final List<InventoryProductVariantLookup> variants =
        await getIt<InventoryEnrollmentService>().fetchGlobalProductVariants();
    if (mounted) {
      setState(() {
        _variantOptions = variants;
      });
    } else {
      _variantOptions = variants;
    }
    return variants;
  }

  Future<void> _openBinActions(
    WarehouseStorageZoneGroupRecord group,
    WarehouseStorageBinRecord bin,
  ) async {
    final List<_BulkBinCandidate> availableBulkBins = _availableBulkBinsFor(
      bin,
    );
    final List<_BulkEntryCandidate> availableBulkEntries =
        _availableBulkEntriesForPickZone(bin);

    final _ZoneAction? action = await showModalBottomSheet<_ZoneAction>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      backgroundColor: context.shellPanelColor,
      builder: (BuildContext context) {
        return _ZoneActionSheet(
          group: group,
          bin: bin,
          zoneType: widget.zoneType,
          canMoveToBulk:
              widget.zoneType == WarehouseZoneType.openBin &&
              bin.packedItemCount > 0 &&
              availableBulkBins.isNotEmpty,
          canAssignVariant: widget.zoneType == WarehouseZoneType.pickZone,
          canReplenish:
              widget.zoneType == WarehouseZoneType.pickZone &&
              bin.currentProductVariantId != null &&
              availableBulkEntries.isNotEmpty,
          showManualAddAction: true,
        );
      },
    );

    if (action == null || !mounted) {
      return;
    }

    if (action == _ZoneAction.edit) {
      await _openEditBinSheet(bin);
      return;
    }

    if (action == _ZoneAction.moveToBulk) {
      await _openMoveToBulkSheet(bin, availableBulkBins);
      return;
    }

    if (action == _ZoneAction.assignVariant) {
      await _openAssignVariantSheet(bin);
      return;
    }

    if (action == _ZoneAction.manualAdd) {
      await _openManualAddSheet(bin);
      return;
    }

    if (action == _ZoneAction.viewEventLog) {
      await _openBinEventLogSheet(bin);
      return;
    }

    if (action == _ZoneAction.viewBulkItems) {
      await _openBulkItemsSheet(bin);
      return;
    }

    await _openReplenishSheet(bin, availableBulkEntries);
  }

  Future<void> _openGroupModal(WarehouseStorageZoneGroupRecord group) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) {
        return _StorageGroupModal(
          zoneType: widget.zoneType,
          refreshTick: _groupModalRefreshTick,
          resolveGroup: () => _findGroupById(group.id),
          isSavingResolver: () => _isSaving,
          showManualAddAction: true,
          onOpenActions: (WarehouseStorageBinRecord bin) async {
            await _openBinActions(group, bin);
          },
          onMenuAction:
              (WarehouseStorageBinRecord bin, _ZoneAction action) async {
                await _handleDropdownAction(group, bin, action);
              },
        );
      },
    );
  }

  WarehouseStorageZoneGroupRecord? _findGroupById(String groupId) {
    for (final WarehouseStorageZoneGroupRecord group in _allGroups) {
      if (group.id == groupId) {
        return group;
      }
    }

    return null;
  }

  void _notifyGroupModalRefresh() {
    _groupModalRefreshTick.value++;
  }

  Future<void> _handleDropdownAction(
    WarehouseStorageZoneGroupRecord group,
    WarehouseStorageBinRecord bin,
    _ZoneAction action,
  ) async {
    final List<_BulkBinCandidate> availableBulkBins = _availableBulkBinsFor(
      bin,
    );
    final List<_BulkEntryCandidate> availableBulkEntries =
        _availableBulkEntriesForPickZone(bin);

    if (action == _ZoneAction.edit) {
      await _openEditBinSheet(bin);
      return;
    }

    if (action == _ZoneAction.moveToBulk) {
      if (availableBulkBins.isEmpty) {
        _showSnackBar('No eligible bulk slot is available right now.');
        return;
      }
      await _openMoveToBulkSheet(bin, availableBulkBins);
      return;
    }

    if (action == _ZoneAction.assignVariant) {
      await _openAssignVariantSheet(bin);
      return;
    }

    if (action == _ZoneAction.manualAdd) {
      await _openManualAddSheet(bin);
      return;
    }

    if (action == _ZoneAction.viewEventLog) {
      await _openBinEventLogSheet(bin);
      return;
    }

    if (availableBulkEntries.isEmpty) {
      _showSnackBar('No matching bulk record is ready for replenishment.');
      return;
    }

    await _openReplenishSheet(bin, availableBulkEntries);
  }

  Future<void> _openEditBinSheet(WarehouseStorageBinRecord bin) async {
    final _EditBinDraft? draft = await showModalBottomSheet<_EditBinDraft>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.shellPanelColor,
      builder: (BuildContext context) => _EditBinSheet(bin: bin),
    );

    if (draft == null || !mounted) {
      return;
    }
    final AppSessionController session = AppSessionScope.of(context);
    final String? warehouseId = session.selectedWarehouse?.id;
    final String? accountId =
        session.activeAccountId ?? session.userProfile?.id;
    if (warehouseId == null || accountId == null) {
      return;
    }

    await _runZoneMutation(
      successMessage: '${bin.binCode} updated.',
      action: () => getIt<WarehouseStorageService>().updateStorageBin(
        accountId: accountId,
        warehouseId: warehouseId,
        binId: bin.id,
        maxItemCount: draft.maxItemCount,
        note: draft.note,
      ),
    );
  }

  Future<void> _openMoveToBulkSheet(
    WarehouseStorageBinRecord bin,
    List<_BulkBinCandidate> candidates,
  ) async {
    final String? targetBinId = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.shellPanelColor,
      builder: (BuildContext context) {
        return _MoveToBulkSheet(bin: bin, candidates: candidates);
      },
    );

    if (targetBinId == null || !mounted) {
      return;
    }
    final AppSessionController session = AppSessionScope.of(context);
    final String? warehouseId = session.selectedWarehouse?.id;
    final String? accountId =
        session.activeAccountId ?? session.userProfile?.id;
    if (warehouseId == null || accountId == null) {
      return;
    }

    await _runZoneMutation(
      successMessage: '${bin.binCode} moved to bulk zone.',
      action: () => getIt<WarehouseStorageService>().moveOpenBinToBulkZone(
        accountId: accountId,
        warehouseId: warehouseId,
        sourceBinId: bin.id,
        targetBinId: targetBinId,
      ),
    );
  }

  Future<void> _openAssignVariantSheet(WarehouseStorageBinRecord bin) async {
    final List<InventoryProductVariantLookup> variantOptions;
    try {
      variantOptions = await _loadVariantOptions();
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showSnackBar('Unable to load variants: $error');
      return;
    }

    if (!mounted) {
      return;
    }
    if (variantOptions.isEmpty) {
      _showSnackBar('No variant is available to assign.');
      return;
    }

    final String? variantId = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.shellPanelColor,
      builder: (BuildContext context) {
        return _AssignVariantSheet(bin: bin, variantOptions: variantOptions);
      },
    );

    if (variantId == null || !mounted) {
      return;
    }
    final AppSessionController session = AppSessionScope.of(context);
    final String? warehouseId = session.selectedWarehouse?.id;
    final String? accountId =
        session.activeAccountId ?? session.userProfile?.id;
    if (warehouseId == null || accountId == null) {
      return;
    }

    await _runZoneMutation(
      successMessage: 'Pick-zone variant assigned.',
      action: () => getIt<WarehouseStorageService>().assignPickZoneVariant(
        accountId: accountId,
        warehouseId: warehouseId,
        binId: bin.id,
        productVariantId: variantId,
      ),
    );
  }

  Future<void> _openManualAddSheet(WarehouseStorageBinRecord bin) async {
    final String? message = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.shellPanelColor,
      builder: (BuildContext context) {
        if (widget.zoneType == WarehouseZoneType.bulkZone) {
          return _ManualAddBulkZoneSheet(
            bin: bin,
            loadVariantOptions: _loadVariantOptions,
            onSubmit:
                ({
                  required String productVariantId,
                  required List<WarehouseManualAddBulkEntryDraft> entries,
                }) async {
                  final AppSessionController session = AppSessionScope.of(
                    context,
                  );
                  final String? warehouseId = session.selectedWarehouse?.id;
                  final String? accountId =
                      session.activeAccountId ?? session.userProfile?.id;
                  if (warehouseId == null || accountId == null) {
                    throw StateError('No active warehouse is selected.');
                  }
                  final String message = await getIt<WarehouseStorageService>()
                      .manualAddBulkEntries(
                        accountId: accountId,
                        warehouseId: warehouseId,
                        binId: bin.id,
                        entries: mapWarehouseManualAddBulkEntriesPayload(
                          productVariantId: productVariantId,
                          entries: entries,
                        ),
                      );
                  await _refreshAfterManualAdd();
                  return message;
                },
          );
        }

        return _ManualAddSlotSheet(
          zoneType: widget.zoneType,
          bin: bin,
          loadVariantOptions: _loadVariantOptions,
          onSubmit:
              ({
                required String productVariantId,
                required int quantity,
                required String note,
              }) async {
                final AppSessionController session = AppSessionScope.of(
                  context,
                );
                final String? warehouseId = session.selectedWarehouse?.id;
                final String? accountId =
                    session.activeAccountId ?? session.userProfile?.id;
                if (warehouseId == null || accountId == null) {
                  throw StateError('No active warehouse is selected.');
                }
                final String message = await getIt<WarehouseStorageService>()
                    .manualAddProductionItems(
                      accountId: accountId,
                      warehouseId: warehouseId,
                      binId: bin.id,
                      productVariantId: productVariantId,
                      quantity: quantity,
                      note: note,
                    );
                await _refreshAfterManualAdd();
                return message;
              },
        );
      },
    );

    if (message != null && mounted) {
      _showSnackBar(message);
    }
  }

  Future<void> _refreshAfterManualAdd() async {
    await _loadZoneData();
    if (!mounted) {
      return;
    }
    AppSessionScope.of(context).notifyInventoryDataChanged();
  }

  Future<void> _openReplenishSheet(
    WarehouseStorageBinRecord bin,
    List<_BulkEntryCandidate> candidates,
  ) async {
    final String? bulkEntryId = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.shellPanelColor,
      builder: (BuildContext context) {
        return _ReplenishPickZoneSheet(bin: bin, candidates: candidates);
      },
    );

    if (bulkEntryId == null || !mounted) {
      return;
    }
    final AppSessionController session = AppSessionScope.of(context);
    final String? warehouseId = session.selectedWarehouse?.id;
    final String? accountId =
        session.activeAccountId ?? session.userProfile?.id;
    if (warehouseId == null || accountId == null) {
      return;
    }

    await _runZoneMutation(
      successMessage: '${bin.binCode} replenished from bulk.',
      action: () => getIt<WarehouseStorageService>().replenishPickZoneFromBulk(
        accountId: accountId,
        warehouseId: warehouseId,
        pickBinId: bin.id,
        bulkEntryId: bulkEntryId,
      ),
    );
  }

  Future<void> _openBinEventLogSheet(WarehouseStorageBinRecord bin) async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.shellPanelColor,
      builder: (BuildContext context) {
        return _BinEventLogSheet(bin: bin);
      },
    );
  }

  Future<void> _openBulkItemsSheet(WarehouseStorageBinRecord bin) async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.shellPanelColor,
      builder: (BuildContext context) {
        return _BulkItemsSheet(bin: bin);
      },
    );
  }

  Future<void> _runZoneMutation({
    required String successMessage,
    required Future<void> Function() action,
  }) async {
    setState(() {
      _isSaving = true;
    });
    _notifyGroupModalRefresh();

    try {
      await action();
      await _loadZoneData();
      if (!mounted) {
        return;
      }
      _showSnackBar(successMessage);
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showSnackBar('$error');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
        _notifyGroupModalRefresh();
      }
    }
  }

  List<_BulkBinCandidate> _availableBulkBinsFor(WarehouseStorageBinRecord bin) {
    final List<_BulkBinCandidate> candidates = <_BulkBinCandidate>[];

    for (final WarehouseStorageZoneGroupRecord group in _allGroups) {
      if (group.zoneType != WarehouseZoneType.bulkZone ||
          group.warehouseId != bin.warehouseId) {
        continue;
      }

      for (final WarehouseStorageBinRecord targetBin in group.bins) {
        final bool fitsVariant =
            targetBin.currentProductVariantId == null ||
            targetBin.currentProductVariantId == bin.currentProductVariantId;
        final bool fitsCapacity =
            targetBin.maxItemCount - targetBin.packedItemCount >=
            bin.packedItemCount;
        if (!targetBin.isActive || !fitsVariant || !fitsCapacity) {
          continue;
        }

        candidates.add(_BulkBinCandidate(group: group, bin: targetBin));
      }
    }

    candidates.sort((_BulkBinCandidate left, _BulkBinCandidate right) {
      final int leftRank =
          left.bin.currentProductVariantId == bin.currentProductVariantId
          ? 0
          : 1;
      final int rightRank =
          right.bin.currentProductVariantId == bin.currentProductVariantId
          ? 0
          : 1;
      if (leftRank != rightRank) {
        return leftRank.compareTo(rightRank);
      }
      final int byGroup = left.group.name.compareTo(right.group.name);
      if (byGroup != 0) {
        return byGroup;
      }
      final int byRow = left.bin.rowIndex.compareTo(right.bin.rowIndex);
      if (byRow != 0) {
        return byRow;
      }
      return left.bin.columnIndex.compareTo(right.bin.columnIndex);
    });

    return candidates;
  }

  List<_BulkEntryCandidate> _availableBulkEntriesForPickZone(
    WarehouseStorageBinRecord bin,
  ) {
    final List<_BulkEntryCandidate> candidates = <_BulkEntryCandidate>[];

    for (final WarehouseStorageZoneGroupRecord group in _allGroups) {
      if (group.zoneType != WarehouseZoneType.bulkZone ||
          group.warehouseId != bin.warehouseId) {
        continue;
      }

      for (final WarehouseStorageBinRecord sourceBin in group.bins) {
        for (final WarehouseBulkEntryRecord entry in sourceBin.bulkEntries) {
          final bool variantMatch =
              bin.currentProductVariantId == null ||
              entry.productVariantId == bin.currentProductVariantId;
          final bool fitsCapacity =
              bin.maxItemCount - bin.packedItemCount >= entry.quantity;
          if (!variantMatch || !fitsCapacity || entry.status != 'active') {
            continue;
          }

          candidates.add(
            _BulkEntryCandidate(group: group, bin: sourceBin, entry: entry),
          );
        }
      }
    }

    candidates.sort((_BulkEntryCandidate left, _BulkEntryCandidate right) {
      final int byGroup = left.group.name.compareTo(right.group.name);
      if (byGroup != 0) {
        return byGroup;
      }
      return left.entry.entryCode.compareTo(right.entry.entryCode);
    });

    return candidates;
  }

  String? _resolveNextSelectedGroupId({
    required String? previousGroupId,
    required List<WarehouseStorageZoneGroupRecord> groups,
  }) {
    final List<WarehouseStorageZoneGroupRecord> visible = groups.where((
      WarehouseStorageZoneGroupRecord group,
    ) {
      return group.zoneType == widget.zoneType;
    }).toList();

    for (final WarehouseStorageZoneGroupRecord group in visible) {
      if (group.id == previousGroupId) {
        return previousGroupId;
      }
    }

    return visible.isEmpty ? null : visible.first.id;
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message.replaceFirst('Bad state: ', ''))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<WarehouseStorageZoneGroupRecord> displayGroups = _displayGroups;

    if (_isLoading) {
      return const Center(child: BrandedLoadingIndicator());
    }

    if (_loadError != null) {
      return _InlineStorageState(
        title: '${widget.zoneType.label} Unavailable',
        message: _loadError!,
        actionLabel: 'Retry',
        onAction: _loadZoneData,
      );
    }

    return Padding(
      padding: EdgeInsets.all(context.tokens.pagePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _StorageZoneHeroCard(
            zoneType: widget.zoneType,
            groups: displayGroups,
            searchQuery: _searchQuery,
            isSaving: _isSaving,
            onSearchChanged: (String value) {
              setState(() {
                _searchQuery = value;
                _selectedGroupId = _resolveNextSelectedGroupId(
                  previousGroupId: _selectedGroupId,
                  groups: _allGroups,
                );
              });
            },
            onRefresh: _loadZoneData,
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _StorageGroupListCard(
              zoneType: widget.zoneType,
              groups: displayGroups,
              selectedGroupId: _selectedGroup?.id,
              onSelect: (WarehouseStorageZoneGroupRecord group) async {
                setState(() {
                  _selectedGroupId = group.id;
                });
                await _openGroupModal(group);
              },
            ),
          ),
        ],
      ),
    );
  }
}

enum _ZoneAction {
  edit,
  moveToBulk,
  assignVariant,
  manualAdd,
  replenish,
  viewEventLog,
  viewBulkItems,
}

class _StorageZoneHeroCard extends StatelessWidget {
  const _StorageZoneHeroCard({
    required this.zoneType,
    required this.groups,
    required this.searchQuery,
    required this.isSaving,
    required this.onSearchChanged,
    required this.onRefresh,
  });

  final WarehouseZoneType zoneType;
  final List<WarehouseStorageZoneGroupRecord> groups;
  final String searchQuery;
  final bool isSaving;
  final ValueChanged<String> onSearchChanged;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final int totalBins = groups.fold<int>(
      0,
      (int sum, WarehouseStorageZoneGroupRecord group) => sum + group.totalBins,
    );
    final int occupiedBins = groups.fold<int>(
      0,
      (int sum, WarehouseStorageZoneGroupRecord group) =>
          sum + group.occupiedBins,
    );
    final int availableBins = groups.fold<int>(
      0,
      (int sum, WarehouseStorageZoneGroupRecord group) =>
          sum + group.availableBins,
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: context.tokens.heroGradient,
        borderRadius: BorderRadius.circular(context.tokens.cardRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: context.shellPanelColor,
                  borderRadius: BorderRadius.circular(
                    context.tokens.pillRadius,
                  ),
                  border: Border.all(color: context.shellBorderColor),
                ),
                child: Text(
                  zoneType.singularLabel,
                  style: context.theme.textTheme.labelLarge?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
              ),
              Text(
                _zoneDescription(zoneType),
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellMutedTextColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            '${zoneType.label} workspace',
            style: context.theme.textTheme.headlineMedium?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              _MetricPill(label: 'Sections', value: '${groups.length}'),
              _MetricPill(label: 'Slots', value: '$totalBins'),
              _MetricPill(label: 'Occupied', value: '$occupiedBins'),
              _MetricPill(label: 'Available', value: '$availableBins'),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  onChanged: onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Search section, bin, variant, or note',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: searchQuery.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () => onSearchChanged(''),
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              IconButton.filledTonal(
                onPressed: isSaving ? null : onRefresh,
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _zoneDescription(WarehouseZoneType zoneType) {
    return switch (zoneType) {
      WarehouseZoneType.openBin =>
        'Manage packed-item slots that stay closest to production and fast access.',
      WarehouseZoneType.pickZone =>
        'Control pick-face variant assignments and replenish directly from bulk.',
      WarehouseZoneType.bulkZone =>
        'Track overflow stock, entry records, and capacity for dense storage.',
    };
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 92),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            style: context.theme.textTheme.titleLarge?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: context.theme.textTheme.bodySmall?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _StorageGroupListCard extends StatelessWidget {
  const _StorageGroupListCard({
    required this.zoneType,
    required this.groups,
    required this.selectedGroupId,
    required this.onSelect,
  });

  final WarehouseZoneType zoneType;
  final List<WarehouseStorageZoneGroupRecord> groups;
  final String? selectedGroupId;
  final ValueChanged<WarehouseStorageZoneGroupRecord> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(context.tokens.cardRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${zoneType.singularLabel} sections',
              style: context.theme.textTheme.titleLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Choose a section to open its full layout in a modal and run warehouse actions.',
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: groups.isEmpty
                  ? const _StorageEmptyState(
                      message: 'No sections match the current search.',
                    )
                  : _StorageGroupTable(
                      zoneType: zoneType,
                      groups: groups,
                      selectedGroupId: selectedGroupId,
                      onSelect: onSelect,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StorageGroupTable extends StatelessWidget {
  const _StorageGroupTable({
    required this.zoneType,
    required this.groups,
    required this.selectedGroupId,
    required this.onSelect,
  });

  final WarehouseZoneType zoneType;
  final List<WarehouseStorageZoneGroupRecord> groups;
  final String? selectedGroupId;
  final ValueChanged<WarehouseStorageZoneGroupRecord> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: context.shellPanelMutedColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              border: Border(
                bottom: BorderSide(color: context.shellBorderColor),
              ),
            ),
            child: const Row(
              children: <Widget>[
                _TableHeaderCell(flex: 30, label: 'Section'),
                _TableHeaderCell(flex: 18, label: 'Type'),
                _TableHeaderCell(flex: 20, label: 'Layout'),
                _TableHeaderCell(flex: 10, label: 'Total'),
                _TableHeaderCell(flex: 10, label: 'Occupied'),
                _TableHeaderCell(flex: 12, label: 'Available'),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: groups.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, color: context.shellBorderColor),
              itemBuilder: (BuildContext context, int index) {
                final WarehouseStorageZoneGroupRecord group = groups[index];
                final bool isSelected = group.id == selectedGroupId;

                return Material(
                  color: isSelected
                      ? context.shellPanelMutedColor
                      : Colors.transparent,
                  child: InkWell(
                    onTap: () => onSelect(group),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            flex: 30,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  group.name,
                                  style: context.theme.textTheme.titleMedium
                                      ?.copyWith(
                                        color: context.shellPrimaryTextColor,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Prefix ${group.labelPrefix}',
                                  style: context.theme.textTheme.bodySmall
                                      ?.copyWith(
                                        color: context.shellMutedTextColor,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 18,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: context.shellPanelColor,
                                  borderRadius: BorderRadius.circular(
                                    context.tokens.pillRadius,
                                  ),
                                  border: Border.all(
                                    color: context.shellBorderColor,
                                  ),
                                ),
                                child: Text(
                                  zoneType.label,
                                  style: context.theme.textTheme.labelSmall
                                      ?.copyWith(
                                        color: context.shellPrimaryTextColor,
                                      ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 20,
                            child: Text(
                              '${group.rowsCount} x ${group.columnsCount}',
                              style: context.theme.textTheme.bodyMedium
                                  ?.copyWith(
                                    color: context.shellPrimaryTextColor,
                                  ),
                            ),
                          ),
                          Expanded(
                            flex: 10,
                            child: Text(
                              '${group.totalBins}',
                              style: context.theme.textTheme.bodyMedium
                                  ?.copyWith(
                                    color: context.shellPrimaryTextColor,
                                  ),
                            ),
                          ),
                          Expanded(
                            flex: 10,
                            child: Text(
                              '${group.occupiedBins}',
                              style: context.theme.textTheme.bodyMedium
                                  ?.copyWith(
                                    color: context.shellPrimaryTextColor,
                                  ),
                            ),
                          ),
                          Expanded(
                            flex: 12,
                            child: Text(
                              '${group.availableBins}',
                              style: context.theme.textTheme.bodyMedium
                                  ?.copyWith(
                                    color: context.shellPrimaryTextColor,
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
          ),
        ],
      ),
    );
  }
}

class _TableHeaderCell extends StatelessWidget {
  const _TableHeaderCell({required this.flex, required this.label});

  final int flex;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Text(
        label.toUpperCase(),
        style: context.theme.textTheme.labelSmall?.copyWith(
          color: context.shellMutedTextColor,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

List<WarehouseStorageBinRecord> _sortedStorageBins(
  List<WarehouseStorageBinRecord> bins,
) {
  final List<WarehouseStorageBinRecord> sortedBins =
      List<WarehouseStorageBinRecord>.from(bins);
  sortedBins.sort((
    WarehouseStorageBinRecord left,
    WarehouseStorageBinRecord right,
  ) {
    final ({String rowKey, int columnIndex}) leftLabel =
        _storageCellLabelSortKey(left.cellLabel);
    final ({String rowKey, int columnIndex}) rightLabel =
        _storageCellLabelSortKey(right.cellLabel);

    final int rowComparison = leftLabel.rowKey.compareTo(rightLabel.rowKey);
    if (rowComparison != 0) {
      return rowComparison;
    }

    final int columnComparison = leftLabel.columnIndex.compareTo(
      rightLabel.columnIndex,
    );
    if (columnComparison != 0) {
      return columnComparison;
    }

    return left.cellLabel.toLowerCase().compareTo(
      right.cellLabel.toLowerCase(),
    );
  });
  return sortedBins;
}

({String rowKey, int columnIndex}) _storageCellLabelSortKey(String cellLabel) {
  final RegExpMatch? match = RegExp(
    r'^([A-Za-z]+)\s*(\d+)$',
  ).firstMatch(cellLabel.trim());
  if (match == null) {
    return (rowKey: cellLabel.trim().toLowerCase(), columnIndex: 0);
  }

  return (
    rowKey: match.group(1)!.toLowerCase(),
    columnIndex: int.tryParse(match.group(2)!) ?? 0,
  );
}

class _StorageBinPanel extends StatelessWidget {
  const _StorageBinPanel({
    required this.zoneType,
    required this.group,
    required this.isSaving,
    required this.showManualAddAction,
    required this.onOpenActions,
    this.onMenuAction,
  });

  final WarehouseZoneType zoneType;
  final WarehouseStorageZoneGroupRecord? group;
  final bool isSaving;
  final bool showManualAddAction;
  final Future<void> Function(
    WarehouseStorageZoneGroupRecord group,
    WarehouseStorageBinRecord bin,
  )
  onOpenActions;
  final Future<void> Function(
    WarehouseStorageZoneGroupRecord group,
    WarehouseStorageBinRecord bin,
    _ZoneAction action,
  )?
  onMenuAction;

  @override
  Widget build(BuildContext context) {
    final WarehouseStorageZoneGroupRecord? activeGroup = group;
    final List<WarehouseStorageBinRecord> visibleBins = activeGroup == null
        ? const <WarehouseStorageBinRecord>[]
        : _sortedStorageBins(activeGroup.bins);

    return Container(
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(context.tokens.cardRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: activeGroup == null
            ? const _StorageEmptyState(
                message: 'Select a section to inspect its slots.',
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
                    'Full layout for ${activeGroup.labelPrefix} with live slot status and actions.',
                    style: context.theme.textTheme.bodySmall?.copyWith(
                      color: context.shellMutedTextColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: visibleBins.isEmpty
                        ? const _StorageEmptyState(
                            message:
                                'No slots were generated for this section yet.',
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
                                  final double minTileWidth =
                                      zoneType == WarehouseZoneType.bulkZone
                                      ? 170
                                      : 190;
                                  final int maxColumnsThatFit =
                                      (constraints.maxWidth / minTileWidth)
                                          .floor()
                                          .clamp(1, layoutColumns);
                                  final int crossAxisCount =
                                      maxColumnsThatFit > 0
                                      ? maxColumnsThatFit
                                      : 1;
                                  final bool isLandscape =
                                      MediaQuery.orientationOf(context) ==
                                      Orientation.landscape;
                                  final double childAspectRatio = isLandscape
                                      ? 1.34
                                      : 1.42;

                                  return GridView.builder(
                                    itemCount: visibleBins.length,
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: crossAxisCount,
                                          mainAxisSpacing: 10,
                                          crossAxisSpacing: 10,
                                          childAspectRatio: childAspectRatio,
                                        ),
                                    itemBuilder:
                                        (BuildContext context, int index) {
                                          final WarehouseStorageBinRecord bin =
                                              visibleBins[index];
                                          return _StorageBinCard(
                                            zoneType: zoneType,
                                            bin: bin,
                                            isSaving: isSaving,
                                            showManualAddAction:
                                                showManualAddAction,
                                            onOpenActions: () =>
                                                onOpenActions(activeGroup, bin),
                                            onMenuAction: onMenuAction == null
                                                ? null
                                                : (_ZoneAction action) =>
                                                      onMenuAction!(
                                                        activeGroup,
                                                        bin,
                                                        action,
                                                      ),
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

class _StorageGroupModal extends StatelessWidget {
  const _StorageGroupModal({
    required this.zoneType,
    required this.resolveGroup,
    required this.isSavingResolver,
    required this.showManualAddAction,
    required this.onOpenActions,
    required this.onMenuAction,
    this.refreshTick,
  });

  final WarehouseZoneType zoneType;
  final WarehouseStorageZoneGroupRecord? Function() resolveGroup;
  final bool Function() isSavingResolver;
  final bool showManualAddAction;
  final ValueListenable<int>? refreshTick;
  final Future<void> Function(WarehouseStorageBinRecord bin) onOpenActions;
  final Future<void> Function(WarehouseStorageBinRecord bin, _ZoneAction action)
  onMenuAction;

  @override
  Widget build(BuildContext context) {
    final Widget modalBody = refreshTick == null
        ? _buildDialogBody(context)
        : ValueListenableBuilder<int>(
            valueListenable: refreshTick!,
            builder: (BuildContext context, int _, Widget? child) {
              return _buildDialogBody(context);
            },
          );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: modalBody,
    );
  }

  Widget _buildDialogBody(BuildContext context) {
    final WarehouseStorageZoneGroupRecord? group = resolveGroup();
    final bool isSaving = isSavingResolver();

    return Container(
      constraints: const BoxConstraints(maxWidth: 1180, maxHeight: 860),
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
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            group?.name ?? 'Storage Section',
                            style: context.theme.textTheme.headlineSmall
                                ?.copyWith(
                                  color: context.shellPrimaryTextColor,
                                ),
                          ),
                          _ModalBadge(label: zoneType.label),
                          if (group != null) ...<Widget>[
                            _ModalBadge(label: group.labelPrefix),
                            _ModalBadge(
                              label:
                                  '${group.rowsCount} x ${group.columnsCount}',
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        group == null
                            ? 'This section was updated and is no longer available in the current view.'
                            : 'Full layout view for this ${zoneType.singularLabel.toLowerCase()} section. Use this modal to inspect the grid and open slot actions.',
                        style: context.theme.textTheme.bodyMedium?.copyWith(
                          color: context.shellMutedTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close',
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                Expanded(
                  child: _ModalStatCard(
                    label: 'Total',
                    value: '${group?.totalBins ?? 0}',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ModalStatCard(
                    label: 'Occupied',
                    value: '${group?.occupiedBins ?? 0}',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ModalStatCard(
                    label: 'Available',
                    value: '${group?.availableBins ?? 0}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Expanded(
              child: _StorageBinPanel(
                zoneType: zoneType,
                group: group,
                isSaving: isSaving,
                showManualAddAction: showManualAddAction,
                onOpenActions:
                    (
                      WarehouseStorageZoneGroupRecord group,
                      WarehouseStorageBinRecord bin,
                    ) async {
                      await onOpenActions(bin);
                    },
                onMenuAction:
                    (
                      WarehouseStorageZoneGroupRecord group,
                      WarehouseStorageBinRecord bin,
                      _ZoneAction action,
                    ) async {
                      await onMenuAction(bin, action);
                    },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModalBadge extends StatelessWidget {
  const _ModalBadge({required this.label});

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

class _ModalStatCard extends StatelessWidget {
  const _ModalStatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.toUpperCase(),
            style: context.theme.textTheme.labelSmall?.copyWith(
              color: context.shellMutedTextColor,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: context.theme.textTheme.headlineSmall?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _StorageBinCard extends StatelessWidget {
  const _StorageBinCard({
    required this.zoneType,
    required this.bin,
    required this.isSaving,
    required this.showManualAddAction,
    required this.onOpenActions,
    this.onMenuAction,
  });

  final WarehouseZoneType zoneType;
  final WarehouseStorageBinRecord bin;
  final bool isSaving;
  final bool showManualAddAction;
  final VoidCallback onOpenActions;
  final Future<void> Function(_ZoneAction action)? onMenuAction;

  @override
  Widget build(BuildContext context) {
    final Color backgroundColor = !bin.isActive
        ? context.shellPanelMutedColor
        : bin.isOccupied
        ? context.shellPanelColor
        : context.shellCanvasColor;
    final Color borderColor = !bin.isActive
        ? context.shellBorderColor
        : bin.isFull
        ? context.theme.colorScheme.error
        : bin.isOccupied
        ? context.shellAccentColor
        : context.shellBorderColor;

    return Material(
      color: backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: isSaving ? null : onOpenActions,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                  if (onMenuAction == null)
                    IconButton(
                      onPressed: isSaving ? null : onOpenActions,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.more_horiz_rounded),
                    )
                  else
                    PopupMenuButton<_ZoneAction>(
                      enabled: !isSaving,
                      tooltip: 'More actions',
                      padding: EdgeInsets.zero,
                      onSelected: (_ZoneAction action) async {
                        await onMenuAction!(action);
                      },
                      itemBuilder: (BuildContext context) {
                        final List<PopupMenuEntry<_ZoneAction>> items =
                            <PopupMenuEntry<_ZoneAction>>[
                              const PopupMenuItem<_ZoneAction>(
                                value: _ZoneAction.edit,
                                child: Text('Edit slot settings'),
                              ),
                            ];

                        if (zoneType == WarehouseZoneType.openBin) {
                          items.add(
                            const PopupMenuItem<_ZoneAction>(
                              value: _ZoneAction.moveToBulk,
                              child: Text('Move to bulk zone'),
                            ),
                          );
                        }

                        if (zoneType == WarehouseZoneType.pickZone) {
                          items.add(
                            const PopupMenuItem<_ZoneAction>(
                              value: _ZoneAction.assignVariant,
                              child: Text('Assign pick-zone variant'),
                            ),
                          );
                          items.add(
                            const PopupMenuItem<_ZoneAction>(
                              value: _ZoneAction.replenish,
                              child: Text('Replenish from bulk'),
                            ),
                          );
                        }

                        if (zoneType == WarehouseZoneType.bulkZone) {
                          items.add(
                            const PopupMenuItem<_ZoneAction>(
                              value: _ZoneAction.viewBulkItems,
                              child: Text('View bulk items'),
                            ),
                          );
                        }

                        items.add(
                          const PopupMenuItem<_ZoneAction>(
                            value: _ZoneAction.viewEventLog,
                            child: Text('View event log'),
                          ),
                        );

                        if (showManualAddAction) {
                          items.add(
                            const PopupMenuItem<_ZoneAction>(
                              value: _ZoneAction.manualAdd,
                              child: Text('Manual add stock'),
                            ),
                          );
                        }

                        return items;
                      },
                      icon: const Icon(Icons.more_vert_rounded),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              _StatusChip(bin: bin),
              const SizedBox(height: 6),
              Text(
                zoneType == WarehouseZoneType.bulkZone
                    ? '${bin.bulkEntryCount} bulk record${bin.bulkEntryCount == 1 ? '' : 's'}'
                    : '${bin.packedItemCount} / ${bin.maxItemCount} items',
                style: context.theme.textTheme.labelMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
              if (bin.currentProductVariantLabel != null) ...<Widget>[
                const SizedBox(height: 4),
                Flexible(
                  child: Text(
                    bin.currentProductVariantLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.theme.textTheme.bodySmall?.copyWith(
                      color: context.shellMutedTextColor,
                    ),
                  ),
                ),
              ],
              if (zoneType == WarehouseZoneType.bulkZone &&
                  bin.bulkEntries.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                ...bin.bulkEntries.take(2).map((
                  WarehouseBulkEntryRecord entry,
                ) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      '${entry.entryCode} • ${entry.quantity} items',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                  );
                }),
              ],
              if (bin.note?.trim().isNotEmpty ?? false) ...<Widget>[
                const SizedBox(height: 4),
                Flexible(
                  child: Text(
                    bin.note!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.theme.textTheme.bodySmall?.copyWith(
                      color: context.shellMutedTextColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.bin});

  final WarehouseStorageBinRecord bin;

  @override
  Widget build(BuildContext context) {
    final String label = !bin.isActive
        ? 'Inactive'
        : bin.isFull
        ? 'Full'
        : bin.isOccupied
        ? 'Occupied'
        : 'Open';

    final Color backgroundColor = !bin.isActive
        ? context.shellPanelMutedColor
        : bin.isFull
        ? context.theme.colorScheme.error
        : bin.isOccupied
        ? context.shellAccentColor
        : context.shellPanelMutedColor;
    final Color textColor = !bin.isActive
        ? context.shellPrimaryTextColor
        : bin.isFull
        ? context.theme.colorScheme.onError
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

class _ZoneActionSheet extends StatelessWidget {
  const _ZoneActionSheet({
    required this.group,
    required this.bin,
    required this.zoneType,
    required this.canMoveToBulk,
    required this.canAssignVariant,
    required this.canReplenish,
    required this.showManualAddAction,
  });

  final WarehouseStorageZoneGroupRecord group;
  final WarehouseStorageBinRecord bin;
  final WarehouseZoneType zoneType;
  final bool canMoveToBulk;
  final bool canAssignVariant;
  final bool canReplenish;
  final bool showManualAddAction;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${group.name} • ${bin.cellLabel}',
                style: context.theme.textTheme.titleLarge?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                bin.binCode,
                style: context.theme.textTheme.bodySmall?.copyWith(
                  color: context.shellMutedTextColor,
                ),
              ),
              const SizedBox(height: 16),
              _ActionTile(
                icon: Icons.edit_note_rounded,
                title: 'Edit slot settings',
                subtitle: 'Update capacity and note.',
                onTap: () => Navigator.of(context).pop(_ZoneAction.edit),
              ),
              _ActionTile(
                icon: Icons.move_down_rounded,
                title: 'Move to bulk zone',
                subtitle: canMoveToBulk
                    ? 'Transfer packed stock into a bulk slot.'
                    : 'No eligible bulk slot is available right now.',
                enabled: canMoveToBulk,
                onTap: () => Navigator.of(context).pop(_ZoneAction.moveToBulk),
              ),
              _ActionTile(
                icon: Icons.sell_rounded,
                title: 'Assign pick-zone variant',
                subtitle: canAssignVariant
                    ? 'Pin which variant this pick face should hold.'
                    : 'Load the pick-zone variant selection flow.',
                enabled: canAssignVariant,
                onTap: () =>
                    Navigator.of(context).pop(_ZoneAction.assignVariant),
              ),
              if (showManualAddAction)
                _ActionTile(
                  icon: Icons.add_box_rounded,
                  title: 'Manual add stock',
                  subtitle:
                      'Register legacy or existing stock directly into this slot.',
                  onTap: () => Navigator.of(context).pop(_ZoneAction.manualAdd),
                ),
              _ActionTile(
                icon: Icons.inventory_rounded,
                title: 'Replenish from bulk',
                subtitle: canReplenish
                    ? 'Bring one active bulk record into this pick slot.'
                    : 'No matching bulk record is ready for replenishment.',
                enabled: canReplenish,
                onTap: () => Navigator.of(context).pop(_ZoneAction.replenish),
              ),
              if (zoneType == WarehouseZoneType.bulkZone)
                _ActionTile(
                  icon: Icons.list_alt_rounded,
                  title: 'View bulk items',
                  subtitle:
                      'Load every bulk record currently inside this slot.',
                  onTap: () =>
                      Navigator.of(context).pop(_ZoneAction.viewBulkItems),
                ),
              _ActionTile(
                icon: Icons.history_rounded,
                title: 'View event log',
                subtitle: 'Load the recent inventory activity for this slot.',
                onTap: () =>
                    Navigator.of(context).pop(_ZoneAction.viewEventLog),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BinEventLogSheet extends StatelessWidget {
  const _BinEventLogSheet({required this.bin});

  final WarehouseStorageBinRecord bin;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${bin.cellLabel} event log',
              style: context.theme.textTheme.titleLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              bin.binCode,
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.65,
              ),
              child: FutureBuilder<List<WarehouseBinEventLogRecord>>(
                future: getIt<WarehouseStorageService>().fetchBinEventLog(
                  binId: bin.id,
                ),
                builder:
                    (
                      BuildContext context,
                      AsyncSnapshot<List<WarehouseBinEventLogRecord>> snapshot,
                    ) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: BrandedLoadingIndicator(),
                          ),
                        );
                      }

                      if (snapshot.hasError) {
                        return _WarehouseStorageInlineState(
                          icon: Icons.history_toggle_off_rounded,
                          title: 'Unable to load slot history',
                          message: '${snapshot.error}',
                        );
                      }

                      final List<WarehouseBinEventLogRecord> events =
                          snapshot.data ?? const <WarehouseBinEventLogRecord>[];
                      if (events.isEmpty) {
                        return const _WarehouseStorageInlineState(
                          icon: Icons.event_note_rounded,
                          title: 'No event history yet',
                          message:
                              'This slot does not have any recorded inventory activity yet.',
                        );
                      }

                      return ListView.separated(
                        shrinkWrap: true,
                        itemCount: events.length,
                        separatorBuilder: (BuildContext context, int index) =>
                            const SizedBox(height: 10),
                        itemBuilder: (BuildContext context, int index) {
                          final WarehouseBinEventLogRecord event =
                              events[index];
                          return _BinEventLogTile(event: event);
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

class _BulkItemsSheet extends StatelessWidget {
  const _BulkItemsSheet({required this.bin});

  final WarehouseStorageBinRecord bin;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${bin.cellLabel} bulk items',
              style: context.theme.textTheme.titleLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              bin.binCode,
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.65,
              ),
              child: FutureBuilder<List<WarehouseBulkEntryRecord>>(
                future: getIt<WarehouseStorageService>().fetchBulkEntriesForBin(
                  binId: bin.id,
                ),
                builder:
                    (
                      BuildContext context,
                      AsyncSnapshot<List<WarehouseBulkEntryRecord>> snapshot,
                    ) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: BrandedLoadingIndicator(),
                          ),
                        );
                      }

                      if (snapshot.hasError) {
                        return _WarehouseStorageInlineState(
                          icon: Icons.inventory_2_outlined,
                          title: 'Unable to load bulk items',
                          message: '${snapshot.error}',
                        );
                      }

                      final List<WarehouseBulkEntryRecord> entries =
                          snapshot.data ?? const <WarehouseBulkEntryRecord>[];
                      if (entries.isEmpty) {
                        return const _WarehouseStorageInlineState(
                          icon: Icons.inventory_2_outlined,
                          title: 'No bulk items yet',
                          message:
                              'This bulk slot does not have any stored bulk records yet.',
                        );
                      }

                      return ListView.separated(
                        shrinkWrap: true,
                        itemCount: entries.length,
                        separatorBuilder: (BuildContext context, int index) =>
                            const SizedBox(height: 10),
                        itemBuilder: (BuildContext context, int index) {
                          final WarehouseBulkEntryRecord entry = entries[index];
                          return _BulkEntryLogTile(entry: entry);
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

class _BulkEntryLogTile extends StatelessWidget {
  const _BulkEntryLogTile({required this.entry});

  final WarehouseBulkEntryRecord entry;
  static const MethodChannel _qrSaveChannel = MethodChannel('ua/warehouse_qr');

  String get _displaySku {
    final String sku = entry.productVariantSku?.trim() ?? '';
    return sku.isEmpty ? 'Not available' : sku;
  }

  String get _quantityLabel =>
      '${entry.quantity} item${entry.quantity == 1 ? '' : 's'}';

  Future<void> _downloadQrImage(BuildContext context) async {
    try {
      debugPrint(
        '[WarehouseBulkQR] Starting download entryId=${entry.id} entryCode=${entry.entryCode}',
      );
      final Uint8List imageBytes = await _buildQrPngBytes();
      debugPrint(
        '[WarehouseBulkQR] PNG generated bytes=${imageBytes.length}',
      );
      final String safeCode = entry.entryCode.replaceAll(
        RegExp(r'[^A-Za-z0-9_-]+'),
        '_',
      );
      final String fileName =
          'bulk_qr_${safeCode.isEmpty ? entry.id : safeCode}';
      try {
        final String? galleryResult = await _qrSaveChannel.invokeMethod<String>(
          'saveQrImageToGallery',
          <String, dynamic>{
            'bytes': imageBytes,
            'fileName': fileName,
          },
        );
        debugPrint(
          '[WarehouseBulkQR] Gallery save result=$galleryResult',
        );
        if (galleryResult != null && galleryResult.trim().isNotEmpty) {
          debugPrint('[WarehouseBulkQR] Saved to gallery successfully');
          if (!context.mounted) {
            return;
          }
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('QR image saved to Photos/Gallery')),
          );
          return;
        }
        debugPrint(
          '[WarehouseBulkQR] Gallery save did not succeed, using file fallback',
        );
      } catch (error, stackTrace) {
        debugPrint('[WarehouseBulkQR] Gallery save failed error=$error');
        debugPrintStack(
          label: '[WarehouseBulkQR] Gallery save failed stack',
          stackTrace: stackTrace,
        );
      }

      final Directory directory = await _resolveQrDownloadDirectory();
      debugPrint(
        '[WarehouseBulkQR] Falling back to file save directory=${directory.path}',
      );
      await directory.create(recursive: true);
      final File file = File('${directory.path}/$fileName.png');
      await file.writeAsBytes(imageBytes, flush: true);
      debugPrint(
        '[WarehouseBulkQR] Fallback file saved path=${file.path}',
      );
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('QR image saved to ${file.path}')),
      );
    } catch (error) {
      debugPrint('[WarehouseBulkQR] Download failed error=$error');
      debugPrintStack(label: '[WarehouseBulkQR] Download failed stack');
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to save QR image: ${'$error'.replaceFirst('Bad state: ', '')}'),
        ),
      );
    }
  }

  Future<Uint8List> _buildQrPngBytes() async {
    const double canvasWidth = 720;
    const double canvasHeight = 940;
    const double qrSize = 420;
    const double qrLeft = (canvasWidth - qrSize) / 2;
    const double qrTop = 110;

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    final Paint backgroundPaint = Paint()..color = Colors.white;
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, canvasWidth, canvasHeight),
      backgroundPaint,
    );

    final QrPainter qrPainter = QrPainter(
      data: entry.id,
      version: QrVersions.auto,
      gapless: true,
      eyeStyle: const QrEyeStyle(
        eyeShape: QrEyeShape.square,
        color: Colors.black,
      ),
      dataModuleStyle: const QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: Colors.black,
      ),
    );
    canvas.save();
    canvas.translate(qrLeft, qrTop);
    qrPainter.paint(canvas, const Size(qrSize, qrSize));
    canvas.restore();

    _paintCenteredText(
      canvas: canvas,
      text: entry.entryCode,
      top: 36,
      width: canvasWidth,
      fontSize: 34,
      fontWeight: FontWeight.w700,
      color: Colors.black,
    );
    _paintCenteredText(
      canvas: canvas,
      text: 'SKU: $_displaySku',
      top: qrTop + qrSize + 44,
      width: canvasWidth,
      fontSize: 30,
      fontWeight: FontWeight.w600,
      color: Colors.black,
    );
    _paintCenteredText(
      canvas: canvas,
      text: 'Quantity: $_quantityLabel',
      top: qrTop + qrSize + 96,
      width: canvasWidth,
      fontSize: 30,
      fontWeight: FontWeight.w600,
      color: Colors.black,
    );

    final ui.Image image = await recorder
        .endRecording()
        .toImage(canvasWidth.toInt(), canvasHeight.toInt());
    final ByteData? byteData = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (byteData == null) {
      throw StateError('Unable to generate the QR image.');
    }
    return byteData.buffer.asUint8List();
  }

  void _paintCenteredText({
    required Canvas canvas,
    required String text,
    required double top,
    required double width,
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: fontWeight,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 2,
    )..layout(maxWidth: width - 64);

    painter.paint(
      canvas,
      Offset((width - painter.width) / 2, top),
    );
  }

  Future<Directory> _resolveQrDownloadDirectory() async {
    if (!kIsWeb && Platform.isAndroid) {
      final Directory? externalDirectory = await getExternalStorageDirectory();
      debugPrint(
        '[WarehouseBulkQR] Android external directory=${externalDirectory?.path}',
      );
      if (externalDirectory != null) {
        final Directory picturesDirectory = Directory(
          '${externalDirectory.path}/bulk_qr_exports',
        );
        return picturesDirectory;
      }
    }

    final Directory? downloadsDirectory = await getDownloadsDirectory();
    debugPrint(
      '[WarehouseBulkQR] Downloads directory=${downloadsDirectory?.path}',
    );
    if (downloadsDirectory != null) {
      return downloadsDirectory;
    }

    final Directory documentsDirectory =
        await getApplicationDocumentsDirectory();
    debugPrint(
      '[WarehouseBulkQR] Documents directory fallback=${documentsDirectory.path}',
    );
    return documentsDirectory;
  }

  Future<void> _showQrPreview(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: context.shellPanelColor,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 32,
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  entry.entryCode,
                  style: context.theme.textTheme.titleMedium?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Bulk entry QR',
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: QrImageView(
                          data: entry.id,
                          version: QrVersions.auto,
                          size: 220,
                          backgroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'SKU: $_displaySku',
                        style: context.theme.textTheme.bodyMedium?.copyWith(
                          color: context.shellPrimaryTextColor,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Quantity: $_quantityLabel',
                        style: context.theme.textTheme.bodyMedium?.copyWith(
                          color: context.shellPrimaryTextColor,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => _downloadQrImage(dialogContext),
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Download Photo'),
                  ),
                ),
                const SizedBox(height: 8),
                _BulkEntryQrMetaRow(
                  label: 'Entry ID',
                  value: entry.id,
                  selectable: true,
                ),
                _BulkEntryQrMetaRow(label: 'SKU', value: _displaySku),
                _BulkEntryQrMetaRow(label: 'Quantity', value: _quantityLabel),
                if (entry.productVariantLabel?.trim().isNotEmpty ??
                    false) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    entry.productVariantLabel!,
                    style: context.theme.textTheme.bodySmall?.copyWith(
                      color: context.shellMutedTextColor,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  entry.entryCode,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.theme.textTheme.titleSmall?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Show QR',
                onPressed: () => _showQrPreview(context),
                icon: const Icon(Icons.qr_code_rounded),
              ),
              Text(
                '${entry.quantity} item${entry.quantity == 1 ? '' : 's'}',
                style: context.theme.textTheme.labelMedium?.copyWith(
                  color: context.shellMutedTextColor,
                ),
              ),
            ],
          ),
          if (entry.productVariantLabel?.trim().isNotEmpty ??
              false) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              entry.productVariantLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            'Status: ${entry.status}',
            style: context.theme.textTheme.bodySmall?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          if (entry.createdAt != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              _formatEventTimestamp(entry.createdAt!),
              style: context.theme.textTheme.labelSmall?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BulkEntryQrMetaRow extends StatelessWidget {
  const _BulkEntryQrMetaRow({
    required this.label,
    required this.value,
    this.selectable = false,
  });

  final String label;
  final String value;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final TextStyle? labelStyle = context.theme.textTheme.labelSmall?.copyWith(
      color: context.shellMutedTextColor,
    );
    final TextStyle? valueStyle = context.theme.textTheme.bodyMedium?.copyWith(
      color: context.shellPrimaryTextColor,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: labelStyle),
          const SizedBox(height: 2),
          if (selectable)
            SelectableText(value, style: valueStyle)
          else
            Text(value, style: valueStyle),
        ],
      ),
    );
  }
}

class _BinEventLogTile extends StatelessWidget {
  const _BinEventLogTile({required this.event});

  final WarehouseBinEventLogRecord event;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _eventTypeLabel(event.eventType),
                  style: context.theme.textTheme.titleSmall?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
              ),
              Text(
                '${event.quantity} item${event.quantity == 1 ? '' : 's'}',
                style: context.theme.textTheme.labelMedium?.copyWith(
                  color: context.shellMutedTextColor,
                ),
              ),
            ],
          ),
          if (event.productVariantLabel?.trim().isNotEmpty ??
              false) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              event.productVariantLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            _eventPathLabel(event),
            style: context.theme.textTheme.bodySmall?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          if (event.note?.trim().isNotEmpty ?? false) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              event.note!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
          ],
          if (event.createdAt != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              _formatEventTimestamp(event.createdAt!),
              style: context.theme.textTheme.labelSmall?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WarehouseStorageInlineState extends StatelessWidget {
  const _WarehouseStorageInlineState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 28, color: context.shellMutedTextColor),
          const SizedBox(height: 12),
          Text(
            title,
            style: context.theme.textTheme.titleMedium?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: context.theme.textTheme.bodySmall?.copyWith(
              color: context.shellMutedTextColor,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

String _eventTypeLabel(String eventType) {
  return switch (eventType.trim().toLowerCase()) {
    'manual_add' => 'Manual Add',
    'open_bin_to_bulk' => 'Open Bin to Bulk',
    'bulk_to_pick' => 'Bulk to Pick',
    'packing_temp_bin_to_open_bin' => 'Temp Bin to Open Bin',
    'packing_temp_bin_to_bulk' => 'Temp Bin to Bulk',
    'open_bin_to_open_bin' => 'Open Bin to Open Bin',
    'transfer_out' => 'Transfer Out',
    'transfer_in' => 'Transfer In',
    'adjustment' => 'Adjustment',
    _ => eventType,
  };
}

String _eventPathLabel(WarehouseBinEventLogRecord event) {
  final String from = _zoneLabel(event.fromZoneType, event.fromLabel);
  final String to = _zoneLabel(event.toZoneType, event.toLabel);
  if (from.isNotEmpty && to.isNotEmpty) {
    return '$from -> $to';
  }
  if (to.isNotEmpty) {
    return 'To $to';
  }
  if (from.isNotEmpty) {
    return 'From $from';
  }
  return 'Inventory activity';
}

String _zoneLabel(String? zoneType, String? label) {
  final String normalizedLabel = label?.trim() ?? '';
  final String normalizedZone = switch (zoneType?.trim().toLowerCase()) {
    'open_bin' => 'Open Bin',
    'pick_zone' => 'Pick Zone',
    'bulk_zone' => 'Bulk Zone',
    _ => '',
  };
  if (normalizedZone.isEmpty) {
    return normalizedLabel;
  }
  if (normalizedLabel.isEmpty) {
    return normalizedZone;
  }
  return '$normalizedZone $normalizedLabel';
}

String _formatEventTimestamp(DateTime value) {
  final DateTime local = value.toLocal();
  String twoDigits(int input) => input.toString().padLeft(2, '0');
  final String month = twoDigits(local.month);
  final String day = twoDigits(local.day);
  final String hour = twoDigits(local.hour);
  final String minute = twoDigits(local.minute);
  return '${local.year}-$month-$day $hour:$minute';
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.enabled = true,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      enabled: enabled,
      onTap: enabled ? onTap : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      leading: CircleAvatar(
        backgroundColor: context.shellPanelMutedColor,
        child: Icon(icon, color: context.shellPrimaryTextColor),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      minVerticalPadding: 8,
    );
  }
}

class _SelectionTile extends StatelessWidget {
  const _SelectionTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.black : context.shellPanelMutedColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppColors.white : context.shellMutedTextColor,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: context.theme.textTheme.titleMedium?.copyWith(
                        color: selected
                            ? AppColors.white
                            : context.shellPrimaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        color: selected
                            ? AppColors.ash
                            : context.shellMutedTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditBinSheet extends StatefulWidget {
  const _EditBinSheet({required this.bin});

  final WarehouseStorageBinRecord bin;

  @override
  State<_EditBinSheet> createState() => _EditBinSheetState();
}

class _EditBinSheetState extends State<_EditBinSheet> {
  late final TextEditingController _capacityController;
  late final TextEditingController _noteController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _capacityController = TextEditingController(
      text: widget.bin.maxItemCount.toString(),
    );
    _noteController = TextEditingController(text: widget.bin.note ?? '');
  }

  @override
  void dispose() {
    _capacityController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 8,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Edit ${widget.bin.binCode}',
            style: context.theme.textTheme.titleLarge?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _capacityController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Max item count',
              hintText: 'Enter slot capacity',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _noteController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Note',
              hintText: 'Optional slot note',
            ),
          ),
          if (_errorText != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              _errorText!,
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    final int? maxItemCount = int.tryParse(
                      _capacityController.text.trim(),
                    );
                    if (maxItemCount == null || maxItemCount < 1) {
                      setState(() {
                        _errorText = 'Max item count must be at least 1.';
                      });
                      return;
                    }
                    if (maxItemCount < widget.bin.packedItemCount) {
                      setState(() {
                        _errorText =
                            'Max item count cannot be lower than the current packed items (${widget.bin.packedItemCount}).';
                      });
                      return;
                    }

                    Navigator.of(context).pop(
                      _EditBinDraft(
                        maxItemCount: maxItemCount,
                        note: _noteController.text.trim(),
                      ),
                    );
                  },
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MoveToBulkSheet extends StatefulWidget {
  const _MoveToBulkSheet({required this.bin, required this.candidates});

  final WarehouseStorageBinRecord bin;
  final List<_BulkBinCandidate> candidates;

  @override
  State<_MoveToBulkSheet> createState() => _MoveToBulkSheetState();
}

class _MoveToBulkSheetState extends State<_MoveToBulkSheet> {
  late String? _selectedBinId = widget.candidates.isEmpty
      ? null
      : widget.candidates.first.bin.id;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Move ${widget.bin.binCode} to bulk',
            style: context.theme.textTheme.titleLarge?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Only bulk slots with enough space and either the same variant or no variant are shown.',
            style: context.theme.textTheme.bodySmall?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: widget.candidates.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (BuildContext context, int index) {
                final _BulkBinCandidate candidate = widget.candidates[index];
                final bool isSelected = _selectedBinId == candidate.bin.id;
                return _SelectionTile(
                  selected: isSelected,
                  title: '${candidate.group.name} • ${candidate.bin.cellLabel}',
                  subtitle:
                      '${candidate.bin.packedItemCount} of ${candidate.bin.maxItemCount}'
                      '${candidate.bin.currentProductVariantId == widget.bin.currentProductVariantId ? ' • Same variant' : ' • Empty'}',
                  onTap: () {
                    setState(() {
                      _selectedBinId = candidate.bin.id;
                    });
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _selectedBinId == null
                      ? null
                      : () => Navigator.of(context).pop(_selectedBinId),
                  child: const Text('Move'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ManualAddSlotSheet extends StatefulWidget {
  const _ManualAddSlotSheet({
    required this.zoneType,
    required this.bin,
    required this.loadVariantOptions,
    required this.onSubmit,
  });

  final WarehouseZoneType zoneType;
  final WarehouseStorageBinRecord bin;
  final Future<List<InventoryProductVariantLookup>> Function({
    bool forceRefresh,
  })
  loadVariantOptions;
  final Future<String> Function({
    required String productVariantId,
    required int quantity,
    required String note,
  })
  onSubmit;

  @override
  State<_ManualAddSlotSheet> createState() => _ManualAddSlotSheetState();
}

class _ManualAddSlotSheetState extends State<_ManualAddSlotSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _quantityController;
  late final TextEditingController _noteController;
  List<InventoryProductVariantLookup> _variantOptions =
      const <InventoryProductVariantLookup>[];
  String? _selectedVariantId;
  bool _isLoadingVariants = true;
  bool _isSubmitting = false;
  String? _variantLoadError;

  @override
  void initState() {
    super.initState();
    _quantityController = TextEditingController(text: '1');
    _noteController = TextEditingController();
    _loadVariants();
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadVariants({bool forceRefresh = false}) async {
    setState(() {
      _isLoadingVariants = true;
      _variantLoadError = null;
    });

    try {
      final List<InventoryProductVariantLookup> variants = await widget
          .loadVariantOptions(forceRefresh: forceRefresh);
      if (!mounted) {
        return;
      }

      setState(() {
        _variantOptions = variants;
        _selectedVariantId = _resolveSelectedVariantId(variants);
        _isLoadingVariants = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _variantLoadError = '$error'.replaceFirst('Bad state: ', '');
        _isLoadingVariants = false;
      });
    }
  }

  String? _resolveSelectedVariantId(List<InventoryProductVariantLookup> items) {
    if (_selectedVariantId != null &&
        items.any((InventoryProductVariantLookup item) {
          return item.id == _selectedVariantId;
        })) {
      return _selectedVariantId;
    }

    return items.isEmpty ? null : items.first.id;
  }

  int get _quantity => int.tryParse(_quantityController.text.trim()) ?? 0;

  String? get _capacityError => validateWarehouseManualAddCapacity(
    remainingCapacity: widget.bin.remainingCapacity,
    requestedQuantity: _quantity,
  );

  bool get _canSubmit {
    return !_isLoadingVariants &&
        !_isSubmitting &&
        _variantLoadError == null &&
        _selectedVariantId != null &&
        validateWarehouseManualAddQuantity(_quantity) == null &&
        _capacityError == null;
  }

  Future<void> _submit() async {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate() || _capacityError != null) {
      setState(() {});
      return;
    }

    final String? productVariantId = _selectedVariantId;
    if (productVariantId == null) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final String message = await widget.onSubmit(
        productVariantId: productVariantId,
        quantity: _quantity,
        note: _noteController.text,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(message);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error'.replaceFirst('Bad state: ', ''))),
      );
      setState(() {
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final int afterAddCount = calculateWarehouseManualAddAfterCount(
      currentLoad: widget.bin.packedItemCount,
      quantityToAdd: _quantity,
    );

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 8,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Manual add stock to ${widget.bin.binCode}',
              style: context.theme.textTheme.titleLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Add legacy or existing stock into this ${widget.zoneType.singularLabel.toLowerCase()} slot.',
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
            const SizedBox(height: 16),
            if (_isLoadingVariants)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: BrandedLoadingIndicator()),
              )
            else if (_variantLoadError != null)
              _InlineStorageState(
                title: 'Variants Unavailable',
                message: _variantLoadError!,
                actionLabel: 'Retry',
                onAction: () => _loadVariants(forceRefresh: true),
              )
            else
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _VariantSelectMenu(
                      variantOptions: _variantOptions,
                      selectedVariantId: _selectedVariantId,
                      enabled: !_isSubmitting,
                      labelText: 'Product Variant / SKU',
                      hintText: 'Select a product variant',
                      onSelected: (String? value) {
                        setState(() {
                          _selectedVariantId = value;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _quantityController,
                      keyboardType: TextInputType.number,
                      enabled: !_isSubmitting,
                      decoration: const InputDecoration(labelText: 'Quantity'),
                      validator: (String? value) {
                        return validateWarehouseManualAddQuantity(
                          int.tryParse((value ?? '').trim()),
                        );
                      },
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _noteController,
                      enabled: !_isSubmitting,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Reason / note',
                        hintText: 'Optional note for this manual stock add',
                      ),
                    ),
                    const SizedBox(height: 16),
                    _ManualAddPreviewCard(
                      rows: <String>[
                        'Current load: ${widget.bin.packedItemCount}',
                        'Max capacity: ${widget.bin.maxItemCount}',
                        'After-add count: $afterAddCount',
                        'Slot label/code: ${widget.bin.cellLabel} • ${widget.bin.binCode}',
                      ],
                      errorText: _capacityError,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _canSubmit ? _submit : null,
                    child: Text(_isSubmitting ? 'Saving...' : 'Manual add'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ManualAddBulkZoneSheet extends StatefulWidget {
  const _ManualAddBulkZoneSheet({
    required this.bin,
    required this.loadVariantOptions,
    required this.onSubmit,
  });

  final WarehouseStorageBinRecord bin;
  final Future<List<InventoryProductVariantLookup>> Function({
    bool forceRefresh,
  })
  loadVariantOptions;
  final Future<String> Function({
    required String productVariantId,
    required List<WarehouseManualAddBulkEntryDraft> entries,
  })
  onSubmit;

  @override
  State<_ManualAddBulkZoneSheet> createState() =>
      _ManualAddBulkZoneSheetState();
}

class _ManualAddBulkZoneSheetState extends State<_ManualAddBulkZoneSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  List<InventoryProductVariantLookup> _variantOptions =
      const <InventoryProductVariantLookup>[];
  final List<_ManualAddBulkEntryController> _rows =
      <_ManualAddBulkEntryController>[];
  String? _selectedVariantId;
  bool _isLoadingVariants = true;
  bool _isSubmitting = false;
  String? _variantLoadError;

  @override
  void initState() {
    super.initState();
    _rows.add(_ManualAddBulkEntryController());
    _loadVariants();
  }

  @override
  void dispose() {
    for (final _ManualAddBulkEntryController row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _loadVariants({bool forceRefresh = false}) async {
    setState(() {
      _isLoadingVariants = true;
      _variantLoadError = null;
    });

    try {
      final List<InventoryProductVariantLookup> variants = await widget
          .loadVariantOptions(forceRefresh: forceRefresh);
      if (!mounted) {
        return;
      }

      setState(() {
        _variantOptions = variants;
        _selectedVariantId = _resolveSelectedVariantId(variants);
        _isLoadingVariants = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _variantLoadError = '$error'.replaceFirst('Bad state: ', '');
        _isLoadingVariants = false;
      });
    }
  }

  String? _resolveSelectedVariantId(List<InventoryProductVariantLookup> items) {
    if (_selectedVariantId != null &&
        items.any((InventoryProductVariantLookup item) {
          return item.id == _selectedVariantId;
        })) {
      return _selectedVariantId;
    }

    return items.isEmpty ? null : items.first.id;
  }

  List<WarehouseManualAddBulkEntryDraft> get _draftEntries {
    return _rows
        .map((_ManualAddBulkEntryController row) {
          return WarehouseManualAddBulkEntryDraft(
            quantity: int.tryParse(row.quantityController.text.trim()) ?? 0,
            note: row.noteController.text,
          );
        })
        .toList(growable: false);
  }

  int get _totalQuantity => calculateWarehouseManualAddBulkTotal(_draftEntries);

  String? get _capacityError => validateWarehouseManualAddCapacity(
    remainingCapacity: widget.bin.remainingCapacity,
    requestedQuantity: _totalQuantity,
  );

  bool get _canSubmit {
    final bool hasValidRows = _draftEntries.every((
      WarehouseManualAddBulkEntryDraft entry,
    ) {
      return validateWarehouseManualAddQuantity(entry.quantity) == null;
    });

    return !_isLoadingVariants &&
        !_isSubmitting &&
        _variantLoadError == null &&
        _selectedVariantId != null &&
        hasValidRows &&
        _capacityError == null;
  }

  void _addRow() {
    setState(() {
      _rows.add(_ManualAddBulkEntryController());
    });
  }

  void _removeRow(int index) {
    if (_rows.length == 1) {
      return;
    }

    setState(() {
      final _ManualAddBulkEntryController row = _rows.removeAt(index);
      row.dispose();
    });
  }

  Future<void> _submit() async {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate() || _capacityError != null) {
      setState(() {});
      return;
    }

    final String? productVariantId = _selectedVariantId;
    if (productVariantId == null) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final String message = await widget.onSubmit(
        productVariantId: productVariantId,
        entries: _draftEntries,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(message);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error'.replaceFirst('Bad state: ', ''))),
      );
      setState(() {
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final int afterAddCount = calculateWarehouseManualAddAfterCount(
      currentLoad: widget.bin.packedItemCount,
      quantityToAdd: _totalQuantity,
    );

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 8,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Manual add stock to ${widget.bin.binCode}',
              style: context.theme.textTheme.titleLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Create one or more bulk records for legacy or existing stock.',
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
            const SizedBox(height: 16),
            if (_isLoadingVariants)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: BrandedLoadingIndicator()),
              )
            else if (_variantLoadError != null)
              _InlineStorageState(
                title: 'Variants Unavailable',
                message: _variantLoadError!,
                actionLabel: 'Retry',
                onAction: () => _loadVariants(forceRefresh: true),
              )
            else
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _VariantSelectMenu(
                      variantOptions: _variantOptions,
                      selectedVariantId: _selectedVariantId,
                      enabled: !_isSubmitting,
                      labelText: 'Product Variant / SKU',
                      hintText: 'Select a product variant',
                      onSelected: (String? value) {
                        setState(() {
                          _selectedVariantId = value;
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    for (
                      int index = 0;
                      index < _rows.length;
                      index++
                    ) ...<Widget>[
                      _ManualAddBulkEntryCard(
                        index: index,
                        controller: _rows[index],
                        canRemove: _rows.length > 1,
                        enabled: !_isSubmitting,
                        onChanged: () => setState(() {}),
                        onRemove: () => _removeRow(index),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: _isSubmitting ? null : _addRow,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Add bulk row'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ManualAddPreviewCard(
                      rows: <String>[
                        'Current load: ${widget.bin.packedItemCount}',
                        'Total quantity being added: $_totalQuantity',
                        'After-add count: $afterAddCount',
                        'Bulk records being created: ${_rows.length}',
                      ],
                      errorText: _capacityError,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _canSubmit ? _submit : null,
                    child: Text(_isSubmitting ? 'Saving...' : 'Manual add'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ManualAddBulkEntryCard extends StatelessWidget {
  const _ManualAddBulkEntryCard({
    required this.index,
    required this.controller,
    required this.canRemove,
    required this.enabled,
    required this.onChanged,
    required this.onRemove,
  });

  final int index;
  final _ManualAddBulkEntryController controller;
  final bool canRemove;
  final bool enabled;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Bulk row ${index + 1}',
                  style: context.theme.textTheme.titleSmall?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
              ),
              if (canRemove)
                IconButton(
                  onPressed: enabled ? onRemove : null,
                  tooltip: 'Remove bulk row',
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                ),
            ],
          ),
          TextFormField(
            controller: controller.quantityController,
            keyboardType: TextInputType.number,
            enabled: enabled,
            decoration: const InputDecoration(labelText: 'Quantity'),
            validator: (String? value) {
              return validateWarehouseManualAddQuantity(
                int.tryParse((value ?? '').trim()),
              );
            },
            onChanged: (_) => onChanged(),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: controller.noteController,
            enabled: enabled,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Note',
              hintText: 'Optional note for this bulk record',
            ),
            onChanged: (_) => onChanged(),
          ),
        ],
      ),
    );
  }
}

class _ManualAddPreviewCard extends StatelessWidget {
  const _ManualAddPreviewCard({required this.rows, this.errorText});

  final List<String> rows;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Preview',
            style: context.theme.textTheme.titleSmall?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 8),
          for (final String row in rows) ...<Widget>[
            Text(
              row,
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 4),
          ],
          if (errorText != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              errorText!,
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.theme.colorScheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ManualAddBulkEntryController {
  _ManualAddBulkEntryController()
    : quantityController = TextEditingController(text: '1'),
      noteController = TextEditingController();

  final TextEditingController quantityController;
  final TextEditingController noteController;

  void dispose() {
    quantityController.dispose();
    noteController.dispose();
  }
}

class _AssignVariantSheet extends StatefulWidget {
  const _AssignVariantSheet({required this.bin, required this.variantOptions});

  final WarehouseStorageBinRecord bin;
  final List<InventoryProductVariantLookup> variantOptions;

  @override
  State<_AssignVariantSheet> createState() => _AssignVariantSheetState();
}

class _AssignVariantSheetState extends State<_AssignVariantSheet> {
  late String? _selectedVariantId =
      widget.bin.currentProductVariantId ??
      (widget.variantOptions.isEmpty ? null : widget.variantOptions.first.id);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Assign variant to ${widget.bin.binCode}',
            style: context.theme.textTheme.titleLarge?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 12),
          _VariantSelectMenu(
            variantOptions: widget.variantOptions,
            selectedVariantId: _selectedVariantId,
            labelText: 'Variant',
            hintText: 'Select a variant',
            onSelected: (String? value) {
              setState(() {
                _selectedVariantId = value;
              });
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _selectedVariantId == null
                      ? null
                      : () => Navigator.of(context).pop(_selectedVariantId),
                  child: const Text('Assign'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VariantSelectMenu extends StatefulWidget {
  const _VariantSelectMenu({
    required this.variantOptions,
    required this.selectedVariantId,
    required this.labelText,
    required this.onSelected,
    this.hintText,
    this.enabled = true,
  });

  final List<InventoryProductVariantLookup> variantOptions;
  final String? selectedVariantId;
  final String labelText;
  final String? hintText;
  final bool enabled;
  final ValueChanged<String?> onSelected;

  @override
  State<_VariantSelectMenu> createState() => _VariantSelectMenuState();
}

class _VariantSelectMenuState extends State<_VariantSelectMenu> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: _labelFor(widget.selectedVariantId) ?? '',
    );
  }

  @override
  void didUpdateWidget(covariant _VariantSelectMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String nextText = _labelFor(widget.selectedVariantId) ?? '';
    if (_controller.text != nextText) {
      _controller.text = nextText;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? _labelFor(String? variantId) {
    if (variantId == null) {
      return null;
    }

    for (final InventoryProductVariantLookup variant in widget.variantOptions) {
      if (variant.id == variantId) {
        return variant.displayLabel;
      }
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final InputDecoration decoration = InputDecoration(
      hintText: widget.hintText,
      labelText: widget.labelText,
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
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: context.shellAccentColor),
      ),
      suffixIcon:
          (_controller.text.isEmpty && widget.selectedVariantId == null) ||
              !widget.enabled
          ? null
          : IconButton(
              tooltip: 'Clear variant',
              onPressed: () {
                _controller.clear();
                widget.onSelected(null);
                setState(() {});
              },
              icon: const Icon(Icons.close_rounded),
            ),
    );

    return Autocomplete<InventoryProductVariantLookup>(
      initialValue: TextEditingValue(text: _controller.text),
      displayStringForOption:
          (InventoryProductVariantLookup option) => option.displayLabel,
      optionsBuilder: (TextEditingValue textEditingValue) {
        final String query = textEditingValue.text.trim().toLowerCase();
        if (query.isEmpty) {
          return widget.variantOptions;
        }

        return widget.variantOptions.where((
          InventoryProductVariantLookup variant,
        ) {
          return variant.displayLabel.toLowerCase().contains(query);
        });
      },
      onSelected: (InventoryProductVariantLookup option) {
        _controller.text = option.displayLabel;
        widget.onSelected(option.id);
        setState(() {});
      },
      fieldViewBuilder:
          (
            BuildContext context,
            TextEditingController textEditingController,
            FocusNode focusNode,
            VoidCallback onFieldSubmitted,
          ) {
            if (!identical(_controller, textEditingController)) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) {
                  return;
                }
                _controller
                  ..text = textEditingController.text
                  ..selection = textEditingController.selection;
              });
            }

            return TextFormField(
              controller: textEditingController,
              focusNode: focusNode,
              enabled: widget.enabled,
              decoration: decoration,
              onFieldSubmitted: (_) => onFieldSubmitted(),
              onChanged: (String value) {
                final String selectedLabel =
                    _labelFor(widget.selectedVariantId) ?? '';
                if (widget.selectedVariantId != null &&
                    value.trim() != selectedLabel) {
                  widget.onSelected(null);
                }
                setState(() {});
              },
            );
          },
      optionsViewBuilder:
          (
            BuildContext context,
            AutocompleteOnSelected<InventoryProductVariantLookup> onSelected,
            Iterable<InventoryProductVariantLookup> options,
          ) {
            final List<InventoryProductVariantLookup> matches =
                options.toList(growable: false);
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                color: context.shellPanelColor,
                elevation: 6,
                borderRadius: BorderRadius.circular(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: SizedBox(
                    width: MediaQuery.sizeOf(context).width - 32,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shrinkWrap: true,
                      itemCount: matches.length,
                      separatorBuilder:
                          (BuildContext context, int index) =>
                              Divider(height: 1, color: context.shellBorderColor),
                      itemBuilder: (BuildContext context, int index) {
                        final InventoryProductVariantLookup option =
                            matches[index];
                        return ListTile(
                          dense: true,
                          title: Text(
                            option.displayLabel,
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellPrimaryTextColor,
                            ),
                          ),
                          onTap: () => onSelected(option),
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
    );
  }
}

class _ReplenishPickZoneSheet extends StatefulWidget {
  const _ReplenishPickZoneSheet({required this.bin, required this.candidates});

  final WarehouseStorageBinRecord bin;
  final List<_BulkEntryCandidate> candidates;

  @override
  State<_ReplenishPickZoneSheet> createState() =>
      _ReplenishPickZoneSheetState();
}

class _ReplenishPickZoneSheetState extends State<_ReplenishPickZoneSheet> {
  late String? _selectedBulkEntryId = widget.candidates.isEmpty
      ? null
      : widget.candidates.first.entry.id;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Replenish ${widget.bin.binCode}',
            style: context.theme.textTheme.titleLarge?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Choose one active bulk record that matches this pick-zone variant.',
            style: context.theme.textTheme.bodySmall?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: widget.candidates.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (BuildContext context, int index) {
                final _BulkEntryCandidate candidate = widget.candidates[index];
                final bool isSelected =
                    _selectedBulkEntryId == candidate.entry.id;
                return _SelectionTile(
                  selected: isSelected,
                  title: '${candidate.group.name} • ${candidate.bin.cellLabel}',
                  subtitle:
                      '${candidate.entry.entryCode} • ${candidate.entry.quantity} items',
                  onTap: () {
                    setState(() {
                      _selectedBulkEntryId = candidate.entry.id;
                    });
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _selectedBulkEntryId == null
                      ? null
                      : () => Navigator.of(context).pop(_selectedBulkEntryId),
                  child: const Text('Replenish'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StorageEmptyState extends StatelessWidget {
  const _StorageEmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: context.theme.textTheme.bodyMedium?.copyWith(
          color: context.shellMutedTextColor,
        ),
      ),
    );
  }
}

class _InlineStorageState extends StatelessWidget {
  const _InlineStorageState({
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
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                title,
                style: context.theme.textTheme.headlineMedium?.copyWith(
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
              ElevatedButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditBinDraft {
  const _EditBinDraft({required this.maxItemCount, required this.note});

  final int maxItemCount;
  final String note;
}

class _BulkBinCandidate {
  const _BulkBinCandidate({required this.group, required this.bin});

  final WarehouseStorageZoneGroupRecord group;
  final WarehouseStorageBinRecord bin;
}

class _BulkEntryCandidate {
  const _BulkEntryCandidate({
    required this.group,
    required this.bin,
    required this.entry,
  });

  final WarehouseStorageZoneGroupRecord group;
  final WarehouseStorageBinRecord bin;
  final WarehouseBulkEntryRecord entry;
}
