import 'package:flutter/material.dart';
import 'package:postgrest/postgrest.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/app/widgets/branded_loading_indicator.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_order_detail.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_order_summary.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_order_service.dart';
import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_dashboard_snapshot.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_line_job_record.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_production_stage_option.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_storage_zone.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';
import 'package:production_inventory_system/features/warehouse/1_domain/services/warehouse_dashboard_service.dart';
import 'package:production_inventory_system/features/warehouse/1_domain/services/warehouse_storage_service.dart';
import 'package:production_inventory_system/features/warehouse/2_presentation/screens/warehouse_storage_zone_screen.dart'
    as storage_zone_preview;

class WarehouseDashboardScreenProvider extends StatelessWidget {
  const WarehouseDashboardScreenProvider({super.key});

  @override
  Widget build(BuildContext context) {
    return const WarehouseDashboardScreen();
  }
}

class WarehouseDashboardScreen extends StatefulWidget {
  const WarehouseDashboardScreen({super.key});

  @override
  State<WarehouseDashboardScreen> createState() =>
      _WarehouseDashboardScreenState();
}

class _WarehouseDashboardScreenState extends State<WarehouseDashboardScreen> {
  WarehouseDashboardSnapshot? _snapshot;
  List<WarehouseDashboardLineRecord> _lines =
      const <WarehouseDashboardLineRecord>[];
  List<WarehouseStorageZoneGroupRecord> _zoneGroups =
      const <WarehouseStorageZoneGroupRecord>[];
  List<ProductionOrderSummary> _productionOrders =
      const <ProductionOrderSummary>[];
  List<ProductionOrderDetail> _productionOrderDetails =
      const <ProductionOrderDetail>[];
  List<WarehouseLineJobRecord> _warehouseLineJobs =
      const <WarehouseLineJobRecord>[];
  List<WarehouseProductionStageOption> _productionStages =
      const <WarehouseProductionStageOption>[];
  bool _warehouseLineHistoryAvailable = true;
  bool _isLoading = true;
  bool _isMutating = false;
  String? _error;
  String? _lastWarehouseId;
  _WarehouseDashboardTab _activeTab = _WarehouseDashboardTab.lines;
  _WarehouseLinePanelTab _linePanelTab = _WarehouseLinePanelTab.current;
  String _lineSearch = '';
  String _lineStatus = '';
  String _secondarySearch = '';
  String? _selectedLineId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (_lastWarehouseId != warehouseId) {
      _lastWarehouseId = warehouseId;
      _loadDashboard();
    }
  }

  Future<void> _loadDashboard() async {
    final WarehouseSummary? warehouse = AppSessionScope.of(
      context,
    ).selectedWarehouse;
    final String? warehouseId = warehouse?.id;
    if (warehouse == null || warehouseId == null) {
      setState(() {
        _snapshot = null;
        _lines = const <WarehouseDashboardLineRecord>[];
        _zoneGroups = const <WarehouseStorageZoneGroupRecord>[];
        _productionOrders = const <ProductionOrderSummary>[];
        _productionOrderDetails = const <ProductionOrderDetail>[];
        _warehouseLineJobs = const <WarehouseLineJobRecord>[];
        _productionStages = const <WarehouseProductionStageOption>[];
        _warehouseLineHistoryAvailable = true;
        _isLoading = false;
        _error = 'Select a warehouse first to open the warehouse dashboard.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final WarehouseDashboardService warehouseDashboardService =
          getIt<WarehouseDashboardService>();
      final ProductionOrderService productionOrderService =
          getIt<ProductionOrderService>();

      Future<T> traceStep<T>(String step, Future<T> future) async {
        try {
          return await future;
        } catch (error, stackTrace) {
          debugPrint('[WarehouseDashboardScreen] Step failed: $step');
          if (error is PostgrestException) {
            debugPrint(
              '[WarehouseDashboardScreen] PostgrestException code=${error.code} message=${error.message}',
            );
            debugPrint(
              '[WarehouseDashboardScreen] details=${error.details} hint=${error.hint}',
            );
          } else {
            debugPrint('[WarehouseDashboardScreen] Error: $error');
          }
          debugPrint(
            '[WarehouseDashboardScreen] Step stack trace:\n$stackTrace',
          );
          rethrow;
        }
      }

      final List<dynamic> response =
          await Future.wait<dynamic>(<Future<dynamic>>[
            traceStep<WarehouseDashboardSnapshot>(
              'fetchWarehouseDashboardSnapshot',
              warehouseDashboardService.fetchWarehouseDashboardSnapshot(
                warehouseId: warehouseId,
                selectedWarehouse: warehouse,
              ),
            ),
            traceStep<List<WarehouseDashboardLineRecord>>(
              'fetchWarehouseDashboardLines',
              warehouseDashboardService.fetchWarehouseDashboardLines(
                warehouseId: warehouseId,
              ),
            ),
            traceStep<List<WarehouseStorageZoneGroupRecord>>(
              'fetchStorageZoneGroups',
              getIt<WarehouseStorageService>().fetchStorageZoneGroups(
                warehouseId: warehouseId,
              ),
            ),
            traceStep<List<ProductionOrderSummary>>(
              'fetchProductionOrders',
              productionOrderService.fetchProductionOrders(
                warehouseId: warehouseId,
              ),
            ),
            traceStep<List<ProductionOrderDetail>>(
              'fetchProductionOrdersWithDetails',
              productionOrderService.fetchProductionOrdersWithDetails(
                warehouseId: warehouseId,
              ),
            ),
            traceStep<WarehouseLineJobsResult>(
              'fetchWarehouseLineJobs',
              warehouseDashboardService.fetchWarehouseLineJobs(
                warehouseId: warehouseId,
              ),
            ),
            traceStep<List<WarehouseProductionStageOption>>(
              'fetchActiveProductionStages',
              warehouseDashboardService.fetchActiveProductionStages(),
            ),
          ]);

      if (!mounted) {
        return;
      }

      setState(() {
        _snapshot = response[0] as WarehouseDashboardSnapshot;
        _lines = response[1] as List<WarehouseDashboardLineRecord>;
        _zoneGroups = response[2] as List<WarehouseStorageZoneGroupRecord>;
        _productionOrders = response[3] as List<ProductionOrderSummary>;
        _productionOrderDetails = response[4] as List<ProductionOrderDetail>;
        final WarehouseLineJobsResult lineJobsResult =
            response[5] as WarehouseLineJobsResult;
        _warehouseLineJobs = lineJobsResult.records;
        _warehouseLineHistoryAvailable = lineJobsResult.isAvailable;
        _productionStages = response[6] as List<WarehouseProductionStageOption>;
        _selectedLineId = _validatedSelectedLineId(
          currentSelectedLineId: _selectedLineId,
          lines: _lines,
        );
        _isLoading = false;
        if (_hasNoOfflineDashboardContent()) {
          _error =
              'Cached warehouse dashboard data is not available for this warehouse yet.';
        }
      });
    } catch (error, stackTrace) {
      debugPrint('[WarehouseDashboardScreen] Failed to load dashboard: $error');
      if (error is PostgrestException) {
        debugPrint(
          '[WarehouseDashboardScreen] PostgrestException code=${error.code} message=${error.message}',
        );
        debugPrint(
          '[WarehouseDashboardScreen] details=${error.details} hint=${error.hint}',
        );
      }
      debugPrint('[WarehouseDashboardScreen] Stack trace:\n$stackTrace');
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _error = 'Unable to load the warehouse dashboard right now.';
      });
    }
  }

  String? get _currentWarehouseId =>
      AppSessionScope.of(context).selectedWarehouse?.id;

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message.replaceFirst('Bad state: ', ''))),
    );
  }

  Future<void> _runWarehouseMutation({
    required Future<void> Function() action,
    required String successMessage,
  }) async {
    setState(() {
      _isMutating = true;
    });

    try {
      await action();
      await _loadDashboard();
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
          _isMutating = false;
        });
      }
    }
  }

  bool _blockUnsupportedOfflineWarehouseAdminWrite(String message) {
    if (!AppSessionScope.of(context).isOfflineMode) {
      return false;
    }
    _showSnackBar(message);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: BrandedLoadingIndicator());
    }

    if (_error != null || _snapshot == null) {
      if (_snapshot == null && _error == null) {
        debugPrint(
          '[WarehouseDashboardScreen] Unavailable state triggered with null snapshot and no explicit error.',
        );
      }
      return _WarehouseDashboardEmptyState(
        title: 'Warehouse Dashboard Unavailable',
        message: _error ?? 'Warehouse data is unavailable.',
        onRetry: _loadDashboard,
      );
    }

    final WarehouseDashboardSnapshot snapshot = _snapshot!;
    final List<WarehouseDashboardLineRecord> filteredLines = _filteredLines();
    final List<WarehouseStorageZoneGroupRecord> activeZoneGroups =
        _filteredZoneGroupsForActiveTab();
    final List<ProductionOrderSummary> filteredOrders = _filteredOrders();
    final bool isMobile = MediaQuery.sizeOf(context).width < 720;
    final bool showLinePanel =
        !isMobile && MediaQuery.sizeOf(context).width >= 1280;
    final List<_WarehouseDashboardTab> visibleTabs = <_WarehouseDashboardTab>[
      _WarehouseDashboardTab.lines,
      _WarehouseDashboardTab.openBins,
      _WarehouseDashboardTab.pickZones,
      _WarehouseDashboardTab.bulkZones,
      _WarehouseDashboardTab.productionOrders,
    ];

    final _WarehouseDashboardTab activeTab = visibleTabs.contains(_activeTab)
        ? _activeTab
        : visibleTabs.first;

    final WarehouseDashboardLineRecord? selectedLine = filteredLines
        .where(
          (WarehouseDashboardLineRecord line) => line.id == _selectedLineId,
        )
        .cast<WarehouseDashboardLineRecord?>()
        .firstWhere(
          (WarehouseDashboardLineRecord? line) => line != null,
          orElse: () => null,
        );
    final List<WarehouseLineJobRecord> selectedLineJobs = selectedLine == null
        ? const <WarehouseLineJobRecord>[]
        : _warehouseLineJobs
              .where(
                (WarehouseLineJobRecord job) =>
                    job.warehouseLineId == selectedLine.id,
              )
              .toList();
    final List<WarehouseLineJobRecord> currentLineJobs = selectedLineJobs
        .where(
          (WarehouseLineJobRecord job) =>
              job.status == 'active' || job.completedAt == null,
        )
        .toList();
    final List<_CurrentLineDetailEntry> currentLineDetails =
        selectedLine == null
        ? const <_CurrentLineDetailEntry>[]
        : _currentLineDetailsFor(selectedLine.id);

    return SingleChildScrollView(
      padding: EdgeInsets.all(context.tokens.pagePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _WarehouseHeroCard(snapshot: snapshot),
          const SizedBox(height: 24),
          Text(
            'Warehouse Operations',
            style: context.theme.textTheme.labelLarge?.copyWith(
              color: context.shellMutedTextColor,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 14),
          _WarehouseTabBar(
            activeTab: activeTab,
            tabs: visibleTabs,
            counts: <_WarehouseDashboardTab, int>{
              _WarehouseDashboardTab.lines: _lines.length,
              _WarehouseDashboardTab.openBins: _zoneCount(
                WarehouseZoneType.openBin,
              ),
              _WarehouseDashboardTab.pickZones: _zoneCount(
                WarehouseZoneType.pickZone,
              ),
              _WarehouseDashboardTab.bulkZones: _zoneCount(
                WarehouseZoneType.bulkZone,
              ),
              _WarehouseDashboardTab.productionOrders: _productionOrders.length,
            },
            onSelected: (_WarehouseDashboardTab tab) {
              setState(() {
                _activeTab = tab;
                _secondarySearch = '';
              });
            },
          ),
          const SizedBox(height: 16),
          _WarehouseToolbar(
            activeTab: activeTab,
            isBusy: _isMutating,
            lineSearch: _lineSearch,
            lineStatus: _lineStatus,
            secondarySearch: _secondarySearch,
            onLineSearchChanged: (String value) {
              setState(() {
                _lineSearch = value;
              });
            },
            onLineStatusChanged: (String value) {
              setState(() {
                _lineStatus = value;
              });
            },
            onSecondarySearchChanged: (String value) {
              setState(() {
                _secondarySearch = value;
              });
            },
            onClear: () {
              setState(() {
                _lineSearch = '';
                _lineStatus = '';
                _secondarySearch = '';
              });
            },
            onAddPressed: () {
              _handleAddPressed(activeTab);
            },
          ),
          const SizedBox(height: 16),
          switch (activeTab) {
            _WarehouseDashboardTab.lines => _WarehouseLinesWorkspace(
              lines: filteredLines,
              selectedLineId: selectedLine?.id,
              selectedLine: selectedLine,
              linePanelTab: _linePanelTab,
              currentLineJobs: currentLineJobs,
              selectedLineJobs: selectedLineJobs,
              currentLineDetails: currentLineDetails,
              warehouseLineHistoryAvailable: _warehouseLineHistoryAvailable,
              showLinePanel: showLinePanel,
              onEditLine: _openEditLineDialog,
              onDeleteLine: _confirmDeleteLine,
              onSelectLine: (WarehouseDashboardLineRecord line) {
                setState(() {
                  _selectedLineId = line.id;
                  _linePanelTab = _WarehouseLinePanelTab.current;
                });
              },
              onClosePanel: () {
                setState(() {
                  _selectedLineId = null;
                });
              },
              onSelectPanelTab: (_WarehouseLinePanelTab tab) {
                setState(() {
                  _linePanelTab = tab;
                });
              },
            ),
            _WarehouseDashboardTab.openBins ||
            _WarehouseDashboardTab.pickZones ||
            _WarehouseDashboardTab.bulkZones => _WarehouseZoneGroupsTable(
              groups: activeZoneGroups,
              onEditGroup: _openEditZoneGroupDialog,
              onDeleteGroup: _confirmDeleteZoneGroup,
            ),
            _WarehouseDashboardTab.productionOrders => _WarehouseOrdersTable(
              orders: filteredOrders,
            ),
          },
        ],
      ),
    );
  }

  Future<void> _handleAddPressed(_WarehouseDashboardTab activeTab) async {
    if (activeTab == _WarehouseDashboardTab.lines) {
      await _openCreateLineDialog();
      return;
    }
    if (activeTab == _WarehouseDashboardTab.openBins) {
      await _openCreateZoneGroupDialog(WarehouseZoneType.openBin);
      return;
    }
    if (activeTab == _WarehouseDashboardTab.pickZones) {
      await _openCreateZoneGroupDialog(WarehouseZoneType.pickZone);
      return;
    }
    if (activeTab == _WarehouseDashboardTab.bulkZones) {
      await _openCreateZoneGroupDialog(WarehouseZoneType.bulkZone);
    }
  }

  Future<void> _openCreateLineDialog() async {
    final String? warehouseId = _currentWarehouseId;
    final String? accountId = AppSessionScope.of(context).activeAccountId;
    if (warehouseId == null) {
      _showSnackBar('Select a warehouse first.');
      return;
    }
    if (accountId == null) {
      _showSnackBar('Your account session is not ready yet.');
      return;
    }
    if (_productionStages.isEmpty) {
      _showSnackBar(
        'No active production stage is available for warehouse lines.',
      );
      return;
    }

    final _WarehouseLineDraft? draft = await showDialog<_WarehouseLineDraft>(
      context: context,
      builder: (BuildContext context) {
        return _WarehouseLineEditorDialog(stages: _productionStages);
      },
    );

    if (draft == null) {
      return;
    }

    await _runWarehouseMutation(
      action: () => getIt<WarehouseDashboardService>().createWarehouseLine(
        accountId: accountId,
        warehouseId: warehouseId,
        name: draft.name,
        stageId: draft.stageId,
      ),
      successMessage: 'Warehouse line created successfully.',
    );
  }

  Future<void> _openEditLineDialog(WarehouseDashboardLineRecord line) async {
    final String? warehouseId = _currentWarehouseId;
    final String? accountId = AppSessionScope.of(context).activeAccountId;
    if (warehouseId == null) {
      _showSnackBar('Select a warehouse first.');
      return;
    }
    if (accountId == null) {
      _showSnackBar('Your account session is not ready yet.');
      return;
    }
    if (_productionStages.isEmpty) {
      _showSnackBar(
        'No active production stage is available for warehouse lines.',
      );
      return;
    }

    final WarehouseProductionStageOption? initialStage = _productionStages
        .where((WarehouseProductionStageOption stage) {
          return line.stageCode != null &&
              stage.code.toLowerCase() == line.stageCode!.toLowerCase();
        })
        .cast<WarehouseProductionStageOption?>()
        .firstWhere(
          (WarehouseProductionStageOption? stage) => stage != null,
          orElse: () => _productionStages.first,
        );

    final _WarehouseLineDraft? draft = await showDialog<_WarehouseLineDraft>(
      context: context,
      builder: (BuildContext context) {
        return _WarehouseLineEditorDialog(
          stages: _productionStages,
          initialName: line.name,
          initialStageId: initialStage?.id,
          title: 'Edit line',
          actionLabel: 'Save',
        );
      },
    );

    if (draft == null) {
      return;
    }

    await _runWarehouseMutation(
      action: () => getIt<WarehouseDashboardService>().updateWarehouseLine(
        lineId: line.id,
        accountId: accountId,
        warehouseId: warehouseId,
        name: draft.name,
        stageId: draft.stageId,
      ),
      successMessage: 'Warehouse line updated successfully.',
    );
  }

  Future<void> _confirmDeleteLine(WarehouseDashboardLineRecord line) async {
    if (_blockUnsupportedOfflineWarehouseAdminWrite(
      'Warehouse line changes are unavailable offline. Reconnect to delete lines.',
    )) {
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return _DeleteConfirmationDialog(
          title: 'Delete line?',
          message:
              'This will permanently remove ${line.name} from the warehouse.',
          confirmLabel: 'Delete',
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    await _runWarehouseMutation(
      action: () => getIt<WarehouseRemoteDataSource>().deleteWarehouseLine(
        lineId: line.id,
      ),
      successMessage: 'Warehouse line deleted successfully.',
    );

    if (mounted && _selectedLineId == line.id) {
      setState(() {
        _selectedLineId = null;
      });
    }
  }

  Future<void> _openCreateZoneGroupDialog(WarehouseZoneType zoneType) async {
    final String? warehouseId = _currentWarehouseId;
    final String? accountId = AppSessionScope.of(context).activeAccountId;
    if (warehouseId == null) {
      _showSnackBar('Select a warehouse first.');
      return;
    }
    if (accountId == null) {
      _showSnackBar('Your account session is not ready yet.');
      return;
    }

    final _WarehouseZoneGroupDraft? draft =
        await showDialog<_WarehouseZoneGroupDraft>(
          context: context,
          builder: (BuildContext context) {
            return _WarehouseZoneGroupEditorDialog(zoneType: zoneType);
          },
        );

    if (draft == null) {
      return;
    }

    await _runWarehouseMutation(
      action: () => getIt<WarehouseStorageService>().createStorageZoneGroup(
        accountId: accountId,
        warehouseId: warehouseId,
        zoneType: zoneType,
        name: draft.name,
        rowsCount: draft.rowsCount,
        columnsCount: draft.columnsCount,
        labelPrefix: draft.labelPrefix,
      ),
      successMessage: '${zoneType.singularLabel} section created successfully.',
    );
  }

  Future<void> _openEditZoneGroupDialog(
    WarehouseStorageZoneGroupRecord group,
  ) async {
    final String? warehouseId = _currentWarehouseId;
    final String? accountId = AppSessionScope.of(context).activeAccountId;
    if (warehouseId == null) {
      _showSnackBar('Select a warehouse first.');
      return;
    }
    if (accountId == null) {
      _showSnackBar('Your account session is not ready yet.');
      return;
    }

    final _WarehouseZoneGroupDraft? draft =
        await showDialog<_WarehouseZoneGroupDraft>(
          context: context,
          builder: (BuildContext context) {
            return _WarehouseZoneGroupEditorDialog(
              zoneType: group.zoneType,
              initialName: group.name,
              initialRowsCount: group.rowsCount,
              initialColumnsCount: group.columnsCount,
              initialLabelPrefix: group.labelPrefix,
              title: 'Edit section',
              actionLabel: 'Save',
            );
          },
        );

    if (draft == null) {
      return;
    }

    await _runWarehouseMutation(
      action: () => getIt<WarehouseStorageService>().updateStorageZoneGroup(
        groupId: group.id,
        warehouseId: warehouseId,
        zoneType: group.zoneType,
        name: draft.name,
        rowsCount: draft.rowsCount,
        columnsCount: draft.columnsCount,
        labelPrefix: draft.labelPrefix,
      ),
      successMessage: '${group.name} updated successfully.',
    );
  }

  Future<void> _confirmDeleteZoneGroup(
    WarehouseStorageZoneGroupRecord group,
  ) async {
    if (_blockUnsupportedOfflineWarehouseAdminWrite(
      'Warehouse section changes are unavailable offline. Reconnect to delete sections.',
    )) {
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return _DeleteConfirmationDialog(
          title: 'Delete section?',
          message:
              'This will permanently remove ${group.name} and regenerate no slots for it.',
          confirmLabel: 'Delete',
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    await _runWarehouseMutation(
      action: () => getIt<WarehouseRemoteDataSource>().deleteStorageZoneGroup(
        groupId: group.id,
      ),
      successMessage: '${group.name} deleted successfully.',
    );
  }

  List<WarehouseDashboardLineRecord> _filteredLines() {
    final String query = _lineSearch.trim().toLowerCase();

    return _lines.where((WarehouseDashboardLineRecord line) {
      final bool matchesQuery =
          query.isEmpty ||
          <String>[
            line.name,
            line.reference,
            line.stageName ?? '',
            line.stageCode ?? '',
          ].any((String value) => value.toLowerCase().contains(query));

      final bool matchesStatus =
          _lineStatus.isEmpty ||
          (_lineStatus == 'working' && line.isWorking) ||
          (_lineStatus == 'available' && !line.isWorking);

      return matchesQuery && matchesStatus;
    }).toList();
  }

  List<WarehouseStorageZoneGroupRecord> _filteredZoneGroupsForActiveTab() {
    final WarehouseZoneType? zoneType = switch (_activeTab) {
      _WarehouseDashboardTab.openBins => WarehouseZoneType.openBin,
      _WarehouseDashboardTab.pickZones => WarehouseZoneType.pickZone,
      _WarehouseDashboardTab.bulkZones => WarehouseZoneType.bulkZone,
      _ => null,
    };

    if (zoneType == null) {
      return const <WarehouseStorageZoneGroupRecord>[];
    }

    final String query = _secondarySearch.trim().toLowerCase();
    return _zoneGroups.where((WarehouseStorageZoneGroupRecord group) {
      if (group.zoneType != zoneType) {
        return false;
      }

      return query.isEmpty ||
          <String>[
            group.name,
            group.labelPrefix,
          ].any((String value) => value.toLowerCase().contains(query));
    }).toList();
  }

  List<ProductionOrderSummary> _filteredOrders() {
    final String query = _secondarySearch.trim().toLowerCase();
    return _productionOrders.where((ProductionOrderSummary order) {
      return query.isEmpty ||
          <String>[
            order.poNumber,
            order.customerName,
            order.priority,
            order.status,
          ].any((String value) => value.toLowerCase().contains(query));
    }).toList();
  }

  int _zoneCount(WarehouseZoneType zoneType) {
    return _zoneGroups.where((WarehouseStorageZoneGroupRecord group) {
      return group.zoneType == zoneType;
    }).length;
  }

  bool _hasNoOfflineDashboardContent() {
    return _lines.isEmpty &&
        _zoneGroups.isEmpty &&
        _productionOrders.isEmpty &&
        _productionOrderDetails.isEmpty &&
        _warehouseLineJobs.isEmpty &&
        _productionStages.isEmpty;
  }

  String? _validatedSelectedLineId({
    required String? currentSelectedLineId,
    required List<WarehouseDashboardLineRecord> lines,
  }) {
    if (currentSelectedLineId == null) {
      return null;
    }

    for (final WarehouseDashboardLineRecord line in lines) {
      if (line.id == currentSelectedLineId) {
        return currentSelectedLineId;
      }
    }

    return null;
  }

  List<_CurrentLineDetailEntry> _currentLineDetailsFor(String warehouseLineId) {
    final Set<String> activeStageStatuses = <String>{
      'cutting',
      'embroidering',
      'sewing',
      'qc',
      'printing',
      'packing',
    };
    final List<_CurrentLineDetailEntry> entries = <_CurrentLineDetailEntry>[];

    for (final ProductionOrderDetail order in _productionOrderDetails) {
      for (final ProductionOrderLineDetail line in order.lines) {
        if (line.warehouseLineId != warehouseLineId) {
          continue;
        }
        if (!activeStageStatuses.contains(line.stageStatus)) {
          continue;
        }
        entries.add(_CurrentLineDetailEntry(order: order, line: line));
      }
    }

    return entries;
  }
}

enum _WarehouseDashboardTab {
  lines,
  openBins,
  pickZones,
  bulkZones,
  productionOrders,
}

enum _WarehouseLinePanelTab { current, history }

enum _WarehouseLineTableAction { open, edit, delete }

enum _WarehouseZoneGroupAction { preview, edit, delete }

extension on _WarehouseDashboardTab {
  String get label => switch (this) {
    _WarehouseDashboardTab.lines => 'Lines',
    _WarehouseDashboardTab.openBins => 'Open Bins',
    _WarehouseDashboardTab.pickZones => 'Pick Zones',
    _WarehouseDashboardTab.bulkZones => 'Bulk Zones',
    _WarehouseDashboardTab.productionOrders => 'PO',
  };
}

class _WarehouseHeroCard extends StatelessWidget {
  const _WarehouseHeroCard({required this.snapshot});

  final WarehouseDashboardSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(context.tokens.cardRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: context.shellAccentColor,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(
                    Icons.warehouse_rounded,
                    color: context.isDarkMode ? Colors.black : Colors.white,
                  ),
                ),
                const SizedBox(width: 16),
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
                            snapshot.name,
                            style: context.theme.textTheme.headlineMedium
                                ?.copyWith(
                                  color: context.shellPrimaryTextColor,
                                ),
                          ),
                          _InfoBadge(label: snapshot.code),
                          _InfoBadge(
                            label: snapshot.isActive ? 'Active' : 'Archived',
                            outlined: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Warehouse information, current stock lines, and operational context in one view.',
                        style: context.theme.textTheme.bodyLarge?.copyWith(
                          color: context.shellMutedTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: context.shellBorderColor),
          Padding(
            padding: const EdgeInsets.all(24),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double width = constraints.maxWidth;
                final int columnCount = width >= 1320
                    ? 5
                    : width >= 980
                    ? 4
                    : width >= 720
                    ? 3
                    : 2;
                const double spacing = 16;
                final double tileWidth =
                    (width - (spacing * (columnCount - 1))) / columnCount;

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: <Widget>[
                    SizedBox(
                      width: tileWidth,
                      child: _WarehouseMetricCard(
                        icon: Icons.inventory_2_rounded,
                        label: 'Products',
                        value: '${snapshot.productCount}',
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: _WarehouseMetricCard(
                        icon: Icons.grid_view_rounded,
                        label: 'Warehouse Lines',
                        value: '${snapshot.warehouseLineCount}',
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: _WarehouseMetricCard(
                        icon: Icons.apps_rounded,
                        label: 'Open Bins',
                        value: '${snapshot.openBinCount}',
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: _WarehouseMetricCard(
                        icon: Icons.assignment_rounded,
                        label: 'Production',
                        value: '${snapshot.productionOrderCount}',
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WarehouseMetricCard extends StatelessWidget {
  const _WarehouseMetricCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 124,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: context.shellCanvasColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: context.shellPrimaryTextColor, size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label.toUpperCase(),
                  style: context.theme.textTheme.labelSmall?.copyWith(
                    color: context.shellMutedTextColor,
                    letterSpacing: 1.6,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: context.theme.textTheme.headlineMedium?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WarehouseTabBar extends StatelessWidget {
  const _WarehouseTabBar({
    required this.activeTab,
    required this.tabs,
    required this.counts,
    required this.onSelected,
  });

  final _WarehouseDashboardTab activeTab;
  final List<_WarehouseDashboardTab> tabs;
  final Map<_WarehouseDashboardTab, int> counts;
  final ValueChanged<_WarehouseDashboardTab> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: tabs.map((_WarehouseDashboardTab tab) {
          final bool isSelected = tab == activeTab;
          return TextButton(
            onPressed: () => onSelected(tab),
            style: TextButton.styleFrom(
              backgroundColor: isSelected
                  ? context.shellPanelColor
                  : Colors.transparent,
              foregroundColor: isSelected
                  ? context.shellPrimaryTextColor
                  : context.shellMutedTextColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(tab.label),
                const SizedBox(width: 8),
                _InfoBadge(
                  label: '${counts[tab] ?? 0}',
                  outlined: true,
                  compact: true,
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _WarehouseToolbar extends StatelessWidget {
  const _WarehouseToolbar({
    required this.activeTab,
    required this.isBusy,
    required this.lineSearch,
    required this.lineStatus,
    required this.secondarySearch,
    required this.onLineSearchChanged,
    required this.onLineStatusChanged,
    required this.onSecondarySearchChanged,
    required this.onClear,
    required this.onAddPressed,
  });

  final _WarehouseDashboardTab activeTab;
  final bool isBusy;
  final String lineSearch;
  final String lineStatus;
  final String secondarySearch;
  final ValueChanged<String> onLineSearchChanged;
  final ValueChanged<String> onLineStatusChanged;
  final ValueChanged<String> onSecondarySearchChanged;
  final VoidCallback onClear;
  final VoidCallback onAddPressed;

  @override
  Widget build(BuildContext context) {
    final bool isLinesTab = activeTab == _WarehouseDashboardTab.lines;
    final bool showsAddButton =
        activeTab == _WarehouseDashboardTab.lines ||
        activeTab == _WarehouseDashboardTab.openBins ||
        activeTab == _WarehouseDashboardTab.pickZones ||
        activeTab == _WarehouseDashboardTab.bulkZones;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    onChanged: isLinesTab
                        ? onLineSearchChanged
                        : onSecondarySearchChanged,
                    controller:
                        TextEditingController(
                            text: isLinesTab ? lineSearch : secondarySearch,
                          )
                          ..selection = TextSelection.collapsed(
                            offset: (isLinesTab ? lineSearch : secondarySearch)
                                .length,
                          ),
                    decoration: InputDecoration(
                      hintText: isLinesTab
                          ? 'Search line name or reference...'
                          : activeTab == _WarehouseDashboardTab.productionOrders
                          ? 'Search PO, customer, status, or priority...'
                          : 'Search section, prefix, or label...',
                      prefixIcon: const Icon(Icons.search_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                if (isLinesTab)
                  SizedBox(
                    width: 180,
                    child: DropdownButtonFormField<String>(
                      initialValue: lineStatus.isEmpty ? null : lineStatus,
                      decoration: const InputDecoration(
                        hintText: 'All line statuses',
                      ),
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem<String>(
                          value: 'working',
                          child: Text('Working'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'available',
                          child: Text('Available'),
                        ),
                      ],
                      onChanged: (String? value) {
                        onLineStatusChanged(value ?? '');
                      },
                    ),
                  ),
                const SizedBox(width: 16),
                SizedBox(
                  width: 88,
                  child: OutlinedButton(
                    onPressed: onClear,
                    child: const Text('Clear'),
                  ),
                ),
              ],
            ),
          ),
          if (showsAddButton) ...<Widget>[
            const SizedBox(width: 16),
            SizedBox(
              width: 136,
              child: FilledButton.icon(
                onPressed: isBusy ? null : onAddPressed,
                icon: const Icon(Icons.add_rounded),
                label: Text(
                  activeTab == _WarehouseDashboardTab.lines
                      ? 'Add Line'
                      : 'Add Zone',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WarehouseLinesWorkspace extends StatelessWidget {
  const _WarehouseLinesWorkspace({
    required this.lines,
    required this.selectedLineId,
    required this.selectedLine,
    required this.linePanelTab,
    required this.currentLineJobs,
    required this.selectedLineJobs,
    required this.currentLineDetails,
    required this.warehouseLineHistoryAvailable,
    required this.showLinePanel,
    required this.onEditLine,
    required this.onDeleteLine,
    required this.onSelectLine,
    required this.onClosePanel,
    required this.onSelectPanelTab,
  });

  final List<WarehouseDashboardLineRecord> lines;
  final String? selectedLineId;
  final WarehouseDashboardLineRecord? selectedLine;
  final _WarehouseLinePanelTab linePanelTab;
  final List<WarehouseLineJobRecord> currentLineJobs;
  final List<WarehouseLineJobRecord> selectedLineJobs;
  final List<_CurrentLineDetailEntry> currentLineDetails;
  final bool warehouseLineHistoryAvailable;
  final bool showLinePanel;
  final ValueChanged<WarehouseDashboardLineRecord> onEditLine;
  final ValueChanged<WarehouseDashboardLineRecord> onDeleteLine;
  final ValueChanged<WarehouseDashboardLineRecord> onSelectLine;
  final VoidCallback onClosePanel;
  final ValueChanged<_WarehouseLinePanelTab> onSelectPanelTab;

  @override
  Widget build(BuildContext context) {
    final Widget table = _WarehouseLinesTable(
      lines: lines,
      selectedLineId: selectedLineId,
      onEditLine: onEditLine,
      onDeleteLine: onDeleteLine,
      onSelectLine: onSelectLine,
    );

    if (!showLinePanel || selectedLine == null) {
      return table;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(flex: 10, child: table),
        const SizedBox(width: 20),
        Expanded(
          flex: 4,
          child: SizedBox(
            height: 640,
            child: _WarehouseLineDetailPanel(
              line: selectedLine!,
              linePanelTab: linePanelTab,
              currentLineJobs: currentLineJobs,
              selectedLineJobs: selectedLineJobs,
              currentLineDetails: currentLineDetails,
              warehouseLineHistoryAvailable: warehouseLineHistoryAvailable,
              onClose: onClosePanel,
              onSelectTab: onSelectPanelTab,
            ),
          ),
        ),
      ],
    );
  }
}

class _WarehouseLinesTable extends StatelessWidget {
  const _WarehouseLinesTable({
    required this.lines,
    required this.selectedLineId,
    required this.onEditLine,
    required this.onDeleteLine,
    required this.onSelectLine,
  });

  final List<WarehouseDashboardLineRecord> lines;
  final String? selectedLineId;
  final ValueChanged<WarehouseDashboardLineRecord> onEditLine;
  final ValueChanged<WarehouseDashboardLineRecord> onDeleteLine;
  final ValueChanged<WarehouseDashboardLineRecord> onSelectLine;

  @override
  Widget build(BuildContext context) {
    return _TableFrame(
      headers: const <_TableHeader>[
        _TableHeader('Line', 26),
        _TableHeader('Stage', 20),
        _TableHeader('Created', 16),
        _TableHeader('Updated', 16),
        _TableHeader('Status', 12),
        _TableHeader('Action', 10),
      ],
      emptyMessage: 'No warehouse lines match the current filters.',
      rowCount: lines.length,
      onRowTap: (BuildContext context, int index) => onSelectLine(lines[index]),
      rowBuilder: (BuildContext context, int index) {
        final WarehouseDashboardLineRecord line = lines[index];
        final bool isSelected = selectedLineId == line.id;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              flex: 26,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: context.shellPanelColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: context.shellBorderColor),
                    ),
                    child: Text(
                      line.shortBadge,
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        color: context.shellPrimaryTextColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                line.name,
                                style: context.theme.textTheme.titleMedium
                                    ?.copyWith(
                                      color: context.shellPrimaryTextColor,
                                    ),
                              ),
                            ),
                            if (isSelected)
                              _InfoBadge(label: 'Selected', compact: true),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          line.reference,
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              flex: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    line.stageName ?? 'Unassigned',
                    style: context.theme.textTheme.bodyMedium?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    (line.stageCode ?? 'unassigned').toUpperCase(),
                    style: context.theme.textTheme.labelSmall?.copyWith(
                      color: context.shellMutedTextColor,
                      letterSpacing: 1.6,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 16,
              child: Text(
                _formatDate(line.createdAt),
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ),
            Expanded(
              flex: 16,
              child: Text(
                _formatDate(line.updatedAt),
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ),
            Expanded(
              flex: 12,
              child: _InfoBadge(label: line.statusLabel, outlined: true),
            ),
            Expanded(
              flex: 10,
              child: Align(
                alignment: Alignment.centerLeft,
                child: PopupMenuButton<_WarehouseLineTableAction>(
                  onSelected: (_WarehouseLineTableAction action) {
                    if (action == _WarehouseLineTableAction.open) {
                      onSelectLine(line);
                      return;
                    }
                    if (action == _WarehouseLineTableAction.edit) {
                      onEditLine(line);
                      return;
                    }
                    onDeleteLine(line);
                  },
                  itemBuilder: (BuildContext context) =>
                      const <PopupMenuEntry<_WarehouseLineTableAction>>[
                        PopupMenuItem<_WarehouseLineTableAction>(
                          value: _WarehouseLineTableAction.open,
                          child: Text('Open details'),
                        ),
                        PopupMenuItem<_WarehouseLineTableAction>(
                          value: _WarehouseLineTableAction.edit,
                          child: Text('Edit line'),
                        ),
                        PopupMenuItem<_WarehouseLineTableAction>(
                          value: _WarehouseLineTableAction.delete,
                          child: Text('Delete line'),
                        ),
                      ],
                  icon: const Icon(Icons.more_vert_rounded),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WarehouseLineDetailPanel extends StatelessWidget {
  const _WarehouseLineDetailPanel({
    required this.line,
    required this.linePanelTab,
    required this.currentLineJobs,
    required this.selectedLineJobs,
    required this.currentLineDetails,
    required this.warehouseLineHistoryAvailable,
    required this.onClose,
    required this.onSelectTab,
  });

  final WarehouseDashboardLineRecord line;
  final _WarehouseLinePanelTab linePanelTab;
  final List<WarehouseLineJobRecord> currentLineJobs;
  final List<WarehouseLineJobRecord> selectedLineJobs;
  final List<_CurrentLineDetailEntry> currentLineDetails;
  final bool warehouseLineHistoryAvailable;
  final VoidCallback onClose;
  final ValueChanged<_WarehouseLinePanelTab> onSelectTab;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(20),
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
                            'WAREHOUSE LINE',
                            style: context.theme.textTheme.labelSmall?.copyWith(
                              color: context.shellMutedTextColor,
                              letterSpacing: 1.8,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            line.name,
                            style: context.theme.textTheme.headlineMedium
                                ?.copyWith(
                                  color: context.shellPrimaryTextColor,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            line.stageName != null
                                ? '${line.stageName} stage'
                                : 'No stage assigned yet',
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellMutedTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _InfoBadge(label: line.statusLabel, outlined: true),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: onClose,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _InfoBadge(
                      label: line.stageName ?? 'Unassigned stage',
                      outlined: true,
                    ),
                    if (line.stageCode != null)
                      _InfoBadge(label: line.stageCode!.toUpperCase()),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: context.shellPanelColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: context.shellBorderColor),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: _LinePanelTabButton(
                          label: 'Current',
                          count: currentLineJobs.isNotEmpty
                              ? currentLineJobs.length
                              : currentLineDetails.length,
                          selected:
                              linePanelTab == _WarehouseLinePanelTab.current,
                          onTap: () =>
                              onSelectTab(_WarehouseLinePanelTab.current),
                        ),
                      ),
                      Expanded(
                        child: _LinePanelTabButton(
                          label: 'History',
                          count: selectedLineJobs.length,
                          selected:
                              linePanelTab == _WarehouseLinePanelTab.history,
                          onTap: () =>
                              onSelectTab(_WarehouseLinePanelTab.history),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: context.shellBorderColor),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: _WarehouseLinePanelBody(
                linePanelTab: linePanelTab,
                currentLineJobs: currentLineJobs,
                selectedLineJobs: selectedLineJobs,
                currentLineDetails: currentLineDetails,
                warehouseLineHistoryAvailable: warehouseLineHistoryAvailable,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WarehouseLinePanelBody extends StatelessWidget {
  const _WarehouseLinePanelBody({
    required this.linePanelTab,
    required this.currentLineJobs,
    required this.selectedLineJobs,
    required this.currentLineDetails,
    required this.warehouseLineHistoryAvailable,
  });

  final _WarehouseLinePanelTab linePanelTab;
  final List<WarehouseLineJobRecord> currentLineJobs;
  final List<WarehouseLineJobRecord> selectedLineJobs;
  final List<_CurrentLineDetailEntry> currentLineDetails;
  final bool warehouseLineHistoryAvailable;

  @override
  Widget build(BuildContext context) {
    if (linePanelTab == _WarehouseLinePanelTab.current) {
      if (currentLineJobs.isNotEmpty) {
        return ListView.separated(
          itemCount: currentLineJobs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (BuildContext context, int index) {
            return _WarehouseLineJobHistoryCard(job: currentLineJobs[index]);
          },
        );
      }

      if (currentLineDetails.isNotEmpty) {
        return ListView.separated(
          itemCount: currentLineDetails.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (BuildContext context, int index) {
            return _WarehouseCurrentLineDetailCard(
              entry: currentLineDetails[index],
            );
          },
        );
      }

      return const _LinePanelEmptyState(
        title: 'No current job',
        message:
            'This warehouse line is not running an active PO detail right now.',
      );
    }

    if (selectedLineJobs.isNotEmpty) {
      return ListView.separated(
        itemCount: selectedLineJobs.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (BuildContext context, int index) {
          return _WarehouseLineJobHistoryCard(job: selectedLineJobs[index]);
        },
      );
    }

    if (!warehouseLineHistoryAvailable) {
      return const _LinePanelEmptyState(
        title: 'History table missing',
        message:
            'The warehouse line jobs table is not available yet in this environment.',
      );
    }

    return const _LinePanelEmptyState(
      title: 'No job history',
      message:
          'No loaded PO detail is currently associated with this warehouse line.',
    );
  }
}

class _LinePanelTabButton extends StatelessWidget {
  const _LinePanelTabButton({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        backgroundColor: selected
            ? context.shellCanvasColor
            : Colors.transparent,
        foregroundColor: selected
            ? context.shellPrimaryTextColor
            : context.shellMutedTextColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(label),
          const SizedBox(width: 8),
          _InfoBadge(label: '$count', compact: true, outlined: true),
        ],
      ),
    );
  }
}

class _WarehouseLineJobHistoryCard extends StatelessWidget {
  const _WarehouseLineJobHistoryCard({required this.job});

  final WarehouseLineJobRecord job;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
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
                      children: <Widget>[
                        _InfoBadge(
                          label: job.poNumber,
                          outlined: true,
                          compact: true,
                        ),
                        _InfoBadge(
                          label: 'Line ${job.lineNumber}',
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      job.productName ?? job.sku ?? 'Unknown variant',
                      style: context.theme.textTheme.titleMedium?.copyWith(
                        color: context.shellPrimaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${job.productCode ?? 'No product code'} / ${job.sku ?? 'No SKU'}',
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      job.customerName,
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    'Duration',
                    style: context.theme.textTheme.labelSmall?.copyWith(
                      color: context.shellMutedTextColor,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _formatDuration(job.startedAt, job.completedAt),
                    style: context.theme.textTheme.titleMedium?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                  if (job.completedAt == null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'Running',
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _MiniStatCard(
                  label: 'Stage',
                  value: job.stageName ?? 'Unassigned',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStatCard(
                  label: 'Status',
                  value: job.completedAt != null
                      ? 'Completed'
                      : (job.stageStatus ?? 'Active'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _MiniStatCard(
                  label: 'Started',
                  value: _formatDateTime(job.startedAt),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStatCard(
                  label: 'Finished',
                  value: job.completedAt != null
                      ? _formatDateTime(job.completedAt)
                      : 'In progress',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WarehouseCurrentLineDetailCard extends StatelessWidget {
  const _WarehouseCurrentLineDetailCard({required this.entry});

  final _CurrentLineDetailEntry entry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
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
                      children: <Widget>[
                        _InfoBadge(
                          label: entry.order.poNumber,
                          outlined: true,
                          compact: true,
                        ),
                        _InfoBadge(
                          label: 'Line ${entry.line.lineNumber}',
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      entry.line.productName,
                      style: context.theme.textTheme.titleMedium?.copyWith(
                        color: context.shellPrimaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${entry.line.productCode} / ${entry.line.sku}',
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      entry.order.customerName,
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    'Qty',
                    style: context.theme.textTheme.labelSmall?.copyWith(
                      color: context.shellMutedTextColor,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${entry.line.quantity}',
                    style: context.theme.textTheme.titleMedium?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _MiniStatCard(
                  label: 'Stage',
                  value: entry.line.assignedStage ?? 'Unassigned',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStatCard(
                  label: 'Status',
                  value: entry.line.stageStatus ?? 'Pending',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _MiniStatCard(
            label: 'Due Date',
            value: _formatDate(entry.order.dueDate),
          ),
        ],
      ),
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  const _MiniStatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(14),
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
          const SizedBox(height: 6),
          Text(
            value,
            style: context.theme.textTheme.bodyMedium?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _LinePanelEmptyState extends StatelessWidget {
  const _LinePanelEmptyState({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: context.shellBorderColor,
          style: BorderStyle.solid,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.theme.textTheme.titleMedium?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.theme.textTheme.bodyMedium?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrentLineDetailEntry {
  const _CurrentLineDetailEntry({required this.order, required this.line});

  final ProductionOrderDetail order;
  final ProductionOrderLineDetail line;
}

class _WarehouseZoneGroupsTable extends StatelessWidget {
  const _WarehouseZoneGroupsTable({
    required this.groups,
    required this.onEditGroup,
    required this.onDeleteGroup,
  });

  final List<WarehouseStorageZoneGroupRecord> groups;
  final ValueChanged<WarehouseStorageZoneGroupRecord> onEditGroup;
  final ValueChanged<WarehouseStorageZoneGroupRecord> onDeleteGroup;

  @override
  Widget build(BuildContext context) {
    return _TableFrame(
      headers: const <_TableHeader>[
        _TableHeader('Section', 26),
        _TableHeader('Prefix', 12),
        _TableHeader('Slots', 12),
        _TableHeader('Active', 12),
        _TableHeader('Occupied', 12),
        _TableHeader('Available', 12),
        _TableHeader('Action', 10),
      ],
      emptyMessage: 'No storage sections match the current filters.',
      rowCount: groups.length,
      rowBuilder: (BuildContext context, int index) {
        final WarehouseStorageZoneGroupRecord group = groups[index];
        return Row(
          children: <Widget>[
            Expanded(
              flex: 26,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    group.name,
                    style: context.theme.textTheme.titleMedium?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    group.zoneType.label,
                    style: context.theme.textTheme.bodyMedium?.copyWith(
                      color: context.shellMutedTextColor,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 12,
              child: Text(
                group.labelPrefix,
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ),
            Expanded(
              flex: 12,
              child: Text(
                '${group.totalBins}',
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ),
            Expanded(
              flex: 12,
              child: Text(
                '${group.activeBins}',
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ),
            Expanded(
              flex: 12,
              child: Text(
                '${group.occupiedBins}',
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ),
            Expanded(
              flex: 12,
              child: Text(
                '${group.availableBins}',
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ),
            Expanded(
              flex: 10,
              child: Align(
                alignment: Alignment.centerLeft,
                child: PopupMenuButton<_WarehouseZoneGroupAction>(
                  onSelected: (_WarehouseZoneGroupAction action) {
                    if (action == _WarehouseZoneGroupAction.preview) {
                      showDialog<void>(
                        context: context,
                        barrierDismissible: true,
                        builder: (BuildContext dialogContext) {
                          return storage_zone_preview.WarehouseStorageGroupPreviewDialog(
                            zoneType: group.zoneType,
                            group: group,
                          );
                        },
                      );
                      return;
                    }
                    if (action == _WarehouseZoneGroupAction.edit) {
                      onEditGroup(group);
                      return;
                    }
                    onDeleteGroup(group);
                  },
                  itemBuilder: (BuildContext context) =>
                      const <PopupMenuEntry<_WarehouseZoneGroupAction>>[
                        PopupMenuItem<_WarehouseZoneGroupAction>(
                          value: _WarehouseZoneGroupAction.preview,
                          child: Text('Preview'),
                        ),
                        PopupMenuItem<_WarehouseZoneGroupAction>(
                          value: _WarehouseZoneGroupAction.edit,
                          child: Text('Edit section'),
                        ),
                        PopupMenuItem<_WarehouseZoneGroupAction>(
                          value: _WarehouseZoneGroupAction.delete,
                          child: Text('Delete section'),
                        ),
                      ],
                  icon: const Icon(Icons.more_vert_rounded),
                ),
              ),
            ),
          ],
        );
      },
      onRowTap: (BuildContext context, int index) {
        final WarehouseStorageZoneGroupRecord group = groups[index];
        showDialog<void>(
          context: context,
          barrierDismissible: true,
          builder: (BuildContext dialogContext) {
            return storage_zone_preview.WarehouseStorageGroupPreviewDialog(
              zoneType: group.zoneType,
              group: group,
            );
          },
        );
      },
    );
  }
}

class _WarehouseOrdersTable extends StatelessWidget {
  const _WarehouseOrdersTable({required this.orders});

  final List<ProductionOrderSummary> orders;

  @override
  Widget build(BuildContext context) {
    return _TableFrame(
      headers: const <_TableHeader>[
        _TableHeader('PO', 20),
        _TableHeader('Customer', 22),
        _TableHeader('Priority', 12),
        _TableHeader('Status', 12),
        _TableHeader('Due', 14),
        _TableHeader('Quantity', 12),
      ],
      emptyMessage: 'No production orders are assigned to this warehouse.',
      rowCount: orders.length,
      rowBuilder: (BuildContext context, int index) {
        final ProductionOrderSummary order = orders[index];
        return Row(
          children: <Widget>[
            Expanded(
              flex: 20,
              child: Text(
                order.poNumber,
                style: context.theme.textTheme.titleMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ),
            Expanded(
              flex: 22,
              child: Text(
                order.customerName,
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ),
            Expanded(
              flex: 12,
              child: Text(
                order.priority,
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ),
            Expanded(
              flex: 12,
              child: _InfoBadge(label: order.status, outlined: true),
            ),
            Expanded(
              flex: 14,
              child: Text(
                _formatDate(order.dueDate),
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ),
            Expanded(
              flex: 12,
              child: Text(
                '${order.totalQuantity}',
                style: context.theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TableFrame extends StatelessWidget {
  const _TableFrame({
    required this.headers,
    required this.emptyMessage,
    required this.rowCount,
    required this.rowBuilder,
    this.onRowTap,
  });

  final List<_TableHeader> headers;
  final String emptyMessage;
  final int rowCount;
  final IndexedWidgetBuilder rowBuilder;
  final void Function(BuildContext context, int index)? onRowTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            decoration: BoxDecoration(
              color: context.shellPanelColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border(
                bottom: BorderSide(color: context.shellBorderColor),
              ),
            ),
            child: Row(
              children: headers.map((_TableHeader header) {
                return Expanded(
                  flex: header.flex,
                  child: Text(
                    header.label.toUpperCase(),
                    style: context.theme.textTheme.labelSmall?.copyWith(
                      color: context.shellMutedTextColor,
                      letterSpacing: 2,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          if (rowCount == 0)
            Padding(
              padding: const EdgeInsets.all(28),
              child: Text(
                emptyMessage,
                style: context.theme.textTheme.bodyLarge?.copyWith(
                  color: context.shellMutedTextColor,
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: rowCount,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, color: context.shellBorderColor),
              itemBuilder: (BuildContext context, int index) {
                final Widget row = Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 18,
                  ),
                  child: rowBuilder(context, index),
                );

                if (onRowTap == null) {
                  return row;
                }

                return InkWell(
                  onTap: () => onRowTap!(context, index),
                  child: row,
                );
              },
            ),
        ],
      ),
    );
  }
}

class _WarehouseDashboardEmptyState extends StatelessWidget {
  const _WarehouseDashboardEmptyState({
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;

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

class _WarehouseLineDraft {
  const _WarehouseLineDraft({required this.name, required this.stageId});

  final String name;
  final String stageId;
}

class _WarehouseZoneGroupDraft {
  const _WarehouseZoneGroupDraft({
    required this.name,
    required this.rowsCount,
    required this.columnsCount,
    required this.labelPrefix,
  });

  final String name;
  final int rowsCount;
  final int columnsCount;
  final String? labelPrefix;
}

class _WarehouseLineEditorDialog extends StatefulWidget {
  const _WarehouseLineEditorDialog({
    required this.stages,
    this.initialName,
    this.initialStageId,
    this.title = 'Add line',
    this.actionLabel = 'Create',
  });

  final List<WarehouseProductionStageOption> stages;
  final String? initialName;
  final String? initialStageId;
  final String title;
  final String actionLabel;

  @override
  State<_WarehouseLineEditorDialog> createState() =>
      _WarehouseLineEditorDialogState();
}

class _WarehouseLineEditorDialogState
    extends State<_WarehouseLineEditorDialog> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.initialName ?? '',
  );
  late String _selectedStageId =
      widget.initialStageId ?? widget.stages.first.id;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Line name',
                errorText: _error,
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _selectedStageId,
              decoration: const InputDecoration(labelText: 'Production stage'),
              items: widget.stages.map((WarehouseProductionStageOption stage) {
                return DropdownMenuItem<String>(
                  value: stage.id,
                  child: Text('${stage.name} (${stage.code.toUpperCase()})'),
                );
              }).toList(),
              onChanged: (String? value) {
                if (value == null) {
                  return;
                }
                setState(() {
                  _selectedStageId = value;
                });
              },
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final String name = _nameController.text.trim();
            if (name.isEmpty) {
              setState(() {
                _error = 'Line name is required.';
              });
              return;
            }
            Navigator.of(
              context,
            ).pop(_WarehouseLineDraft(name: name, stageId: _selectedStageId));
          },
          child: Text(widget.actionLabel),
        ),
      ],
    );
  }
}

class _WarehouseZoneGroupEditorDialog extends StatefulWidget {
  const _WarehouseZoneGroupEditorDialog({
    required this.zoneType,
    this.initialName,
    this.initialRowsCount = 2,
    this.initialColumnsCount = 2,
    this.initialLabelPrefix,
    this.title = 'Add section',
    this.actionLabel = 'Create',
  });

  final WarehouseZoneType zoneType;
  final String? initialName;
  final int initialRowsCount;
  final int initialColumnsCount;
  final String? initialLabelPrefix;
  final String title;
  final String actionLabel;

  @override
  State<_WarehouseZoneGroupEditorDialog> createState() =>
      _WarehouseZoneGroupEditorDialogState();
}

class _WarehouseZoneGroupEditorDialogState
    extends State<_WarehouseZoneGroupEditorDialog> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.initialName ?? '',
  );
  late final TextEditingController _rowsController = TextEditingController(
    text: '${widget.initialRowsCount}',
  );
  late final TextEditingController _columnsController = TextEditingController(
    text: '${widget.initialColumnsCount}',
  );
  late final TextEditingController _labelPrefixController =
      TextEditingController(text: widget.initialLabelPrefix ?? '');
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _rowsController.dispose();
    _columnsController.dispose();
    _labelPrefixController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.title} (${widget.zoneType.singularLabel})'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Section name',
                errorText: _error,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _rowsController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Rows'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _columnsController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Columns'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _labelPrefixController,
              decoration: const InputDecoration(
                labelText: 'Label prefix',
                helperText: 'Optional. Leave blank to auto-generate.',
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final String name = _nameController.text.trim();
            final int? rowsCount = int.tryParse(_rowsController.text.trim());
            final int? columnsCount = int.tryParse(
              _columnsController.text.trim(),
            );
            if (name.isEmpty) {
              setState(() {
                _error = 'Section name is required.';
              });
              return;
            }
            if (rowsCount == null || columnsCount == null) {
              setState(() {
                _error = 'Rows and columns must be valid numbers.';
              });
              return;
            }
            Navigator.of(context).pop(
              _WarehouseZoneGroupDraft(
                name: name,
                rowsCount: rowsCount,
                columnsCount: columnsCount,
                labelPrefix: _labelPrefixController.text.trim().isEmpty
                    ? null
                    : _labelPrefixController.text.trim(),
              ),
            );
          },
          child: Text(widget.actionLabel),
        ),
      ],
    );
  }
}

class _DeleteConfirmationDialog extends StatelessWidget {
  const _DeleteConfirmationDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
  });

  final String title;
  final String message;
  final String confirmLabel;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({
    required this.label,
    this.outlined = false,
    this.compact = false,
  });

  final String label;
  final bool outlined;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: outlined ? Colors.transparent : context.shellPanelColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Text(
        label,
        style: context.theme.textTheme.bodySmall?.copyWith(
          color: context.shellPrimaryTextColor,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _TableHeader {
  const _TableHeader(this.label, this.flex);

  final String label;
  final int flex;
}

String _formatDate(DateTime? value) {
  if (value == null) {
    return 'Not set';
  }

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

String _formatDateTime(DateTime? value) {
  if (value == null) {
    return 'Not set';
  }

  final String period = value.hour >= 12 ? 'PM' : 'AM';
  final int hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
  final String minute = value.minute.toString().padLeft(2, '0');
  return '${_formatDate(value)}, $hour:$minute $period';
}

String _formatDuration(DateTime? startedAt, DateTime? completedAt) {
  if (startedAt == null) {
    return 'N/A';
  }

  final DateTime end = completedAt ?? DateTime.now();
  final Duration duration = end.difference(startedAt);
  final int totalMinutes = duration.inMinutes <= 0 ? 1 : duration.inMinutes;
  final int hours = totalMinutes ~/ 60;
  final int minutes = totalMinutes % 60;

  if (hours > 0 && minutes > 0) {
    return '${hours}h ${minutes}m';
  }
  if (hours > 0) {
    return '${hours}h';
  }
  return '${minutes}m';
}
