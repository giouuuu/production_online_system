import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:production_inventory_system/app/config/app_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/app/widgets/branded_loading_indicator.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_item_stage_summary.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_order_detail.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_unit_item.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_order_service.dart';
import 'package:production_inventory_system/features/production/2_presentation/screens/stage_workspace/cutting_stage_workspace_screen.dart';
import 'package:production_inventory_system/features/production/2_presentation/screens/stage_workspace/embroidery_stage_workspace_screen.dart';
import 'package:production_inventory_system/features/production/2_presentation/screens/stage_workspace/packing_stage_workspace_screen.dart';
import 'package:production_inventory_system/features/production/2_presentation/screens/stage_workspace/printing_stage_workspace_screen.dart';
import 'package:production_inventory_system/features/production/2_presentation/screens/stage_workspace/qc_stage_workspace_screen.dart';
import 'package:production_inventory_system/features/production/2_presentation/screens/stage_workspace/sewing_stage_workspace_screen.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_dashboard_snapshot.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_line_job_record.dart';
import 'package:production_inventory_system/features/warehouse/1_domain/services/warehouse_dashboard_service.dart';

class ProductionWorkspaceScreenProvider extends StatelessWidget {
  const ProductionWorkspaceScreenProvider({required this.viewKey, super.key});

  final String viewKey;

  @override
  Widget build(BuildContext context) {
    return ProductionWorkspaceScreen(viewKey: viewKey);
  }
}

class ProductionWorkspaceScreen extends StatelessWidget {
  const ProductionWorkspaceScreen({required this.viewKey, super.key});

  final String viewKey;

  @override
  Widget build(BuildContext context) {
    if (viewKey == 'cutting') {
      return const CuttingStageWorkspaceScreen();
    }

    if (viewKey == 'sewing') {
      return const SewingStageWorkspaceScreen();
    }

    if (viewKey == 'embroidery') {
      return const EmbroideryStageWorkspaceScreen();
    }

    if (viewKey == 'printing') {
      return const PrintingStageWorkspaceScreen();
    }

    if (viewKey == 'qc-alerts') {
      return const QcStageWorkspaceScreen();
    }

    if (viewKey == 'packing') {
      return const PackingStageWorkspaceScreen();
    }

    return const _ProductionDashboardScreen();
  }
}

class _ProductionDashboardScreen extends StatefulWidget {
  const _ProductionDashboardScreen();

  @override
  State<_ProductionDashboardScreen> createState() =>
      _ProductionDashboardScreenState();
}

class _ProductionDashboardScreenState
    extends State<_ProductionDashboardScreen> {
  late final ProductionOrderService _service;
  late final WarehouseDashboardService _warehouseDashboardService;
  String? _lastWarehouseId;
  bool _isLoading = true;
  String? _errorMessage;
  List<ProductionOrderDetail> _orders = const <ProductionOrderDetail>[];
  List<ProductionUnitItem> _items = const <ProductionUnitItem>[];
  List<ProductionItemStageSummary> _itemStageSummaries =
      const <ProductionItemStageSummary>[];
  List<WarehouseLineJobRecord> _warehouseLineJobs =
      const <WarehouseLineJobRecord>[];
  List<WarehouseDashboardLineRecord> _warehouseLines =
      const <WarehouseDashboardLineRecord>[];
  String? _selectedPoNumber;

  @override
  void initState() {
    super.initState();
    _service = getIt<ProductionOrderService>();
    _warehouseDashboardService = getIt<WarehouseDashboardService>();
  }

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
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null) {
      setState(() {
        _orders = const <ProductionOrderDetail>[];
        _items = const <ProductionUnitItem>[];
        _isLoading = false;
        _errorMessage = 'Select a warehouse first to view production overview.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final List<dynamic> response = await Future.wait<dynamic>(
        <Future<dynamic>>[
          _service.fetchProductionOrdersWithDetails(warehouseId: warehouseId),
          _service.fetchProductionItemStageSummaries(warehouseId: warehouseId),
          _warehouseDashboardService.fetchWarehouseLineJobs(
            warehouseId: warehouseId,
          ),
          _warehouseDashboardService.fetchWarehouseDashboardLines(
            warehouseId: warehouseId,
          ),
        ],
      );
      final List<ProductionOrderDetail> orders =
          response[0] as List<ProductionOrderDetail>;
      final List<ProductionItemStageSummary> itemStageSummaries =
          response[1] as List<ProductionItemStageSummary>;
      final WarehouseLineJobsResult lineJobsResult =
          response[2] as WarehouseLineJobsResult;
      final List<WarehouseDashboardLineRecord> warehouseLines =
          response[3] as List<WarehouseDashboardLineRecord>;

      _logProductionDashboardFetch(
        warehouseId: warehouseId,
        orders: orders,
        items: const <ProductionUnitItem>[],
        warehouseLineJobs: lineJobsResult.records,
        warehouseLines: warehouseLines,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _orders = orders;
        _items = const <ProductionUnitItem>[];
        _itemStageSummaries = itemStageSummaries;
        _warehouseLineJobs = lineJobsResult.records;
        _warehouseLines = warehouseLines;
        if (_selectedPoNumber != null &&
            !orders.any(
              (ProductionOrderDetail order) =>
                  order.poNumber == _selectedPoNumber,
            )) {
          _selectedPoNumber = null;
        }
        _isLoading = false;
        if (orders.isEmpty &&
            itemStageSummaries.isEmpty &&
            lineJobsResult.records.isEmpty &&
            warehouseLines.isEmpty) {
          _errorMessage =
              'Cached production dashboard data is not available for this warehouse yet.';
        }
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _orders = const <ProductionOrderDetail>[];
        _items = const <ProductionUnitItem>[];
        _isLoading = false;
        _errorMessage = 'Unable to load the production dashboard right now.';
      });
    }
  }

  void _logProductionDashboardFetch({
    required String warehouseId,
    required List<ProductionOrderDetail> orders,
    required List<ProductionUnitItem> items,
    required List<WarehouseLineJobRecord> warehouseLineJobs,
    required List<WarehouseDashboardLineRecord> warehouseLines,
  }) {
    if (!kDebugMode) {
      return;
    }

    debugPrint(
      '[ProductionDashboard] warehouse=$warehouseId orders=${orders.length} '
      'items=${items.length} warehouseLineJobs=${warehouseLineJobs.length} '
      'warehouseLines=${warehouseLines.length}',
    );

    for (final ProductionOrderDetail order in orders) {
      debugPrint(
        '[ProductionDashboard][Order] po=${order.poNumber} status=${order.status} '
        'priority=${order.priority} due=${order.dueDate.toIso8601String()} '
        'lines=${order.lines.length}',
      );
      for (final ProductionOrderLineDetail line in order.lines) {
        debugPrint(
          '[ProductionDashboard][Line] po=${order.poNumber} detailId=${line.id} '
          'line=${line.lineNumber} product=${line.productName} '
          'assignedStage=${line.assignedStage} stageStatus=${line.stageStatus} '
          'requestedQty=${line.requestedQuantity} qty=${line.quantity} '
          'warehouseLineId=${line.warehouseLineId}',
        );
      }
    }

    for (final ProductionUnitItem item in items) {
      debugPrint(
        '[ProductionDashboard][Item] id=${item.id} detailId=${item.productionOrderDetailId} '
        'unit=${item.unitNumber} status=${item.status} '
        'stageName=${item.currentStageName} stageCode=${item.currentStageCode} '
        'hold=${item.isHold} stain=${item.isStain} redo=${item.isRedo} '
        'warehouseLineId=${item.warehouseLineId}',
      );
    }

    for (final WarehouseDashboardLineRecord line in warehouseLines) {
      debugPrint(
        '[ProductionDashboard][WarehouseLine] id=${line.id} name=${line.name} '
        'stageName=${line.stageName} stageCode=${line.stageCode} '
        'isWorking=${line.isWorking}',
      );
    }

    for (final WarehouseLineJobRecord job in warehouseLineJobs) {
      debugPrint(
        '[ProductionDashboard][WarehouseLineJob] lineId=${job.warehouseLineId} '
        'po=${job.poNumber} stage=${job.stageName} status=${job.status} '
        'startedAt=${job.startedAt?.toIso8601String()} '
        'completedAt=${job.completedAt?.toIso8601String()}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: BrandedLoadingIndicator());
    }

    if (_errorMessage != null) {
      return _ProductionDashboardEmptyState(
        message: _errorMessage!,
        onRetry: _loadDashboard,
      );
    }

    final AppSessionController session = AppSessionScope.of(context);
    final String warehouseName =
        session.selectedWarehouse?.name ?? 'No warehouse selected';
    final _ProductionDashboardData data = _buildDashboardData(
      orders: _orders,
      items: _items,
      summaries: _itemStageSummaries,
      warehouseLineJobs: _warehouseLineJobs,
      warehouseLines: _warehouseLines,
      selectedPoNumber: _selectedPoNumber,
    );
    final bool isNarrow = MediaQuery.sizeOf(context).width < 1100;

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(context.tokens.pagePadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _ProductionHeroCard(
              warehouseName: warehouseName,
              activeOrders: data.activeOrders,
              onRefresh: _loadDashboard,
            ),
            const SizedBox(height: 20),
            _ProductionPoFilterBar(
              poNumbers:
                  _orders
                      .map((ProductionOrderDetail order) => order.poNumber)
                      .toSet()
                      .toList()
                    ..sort(),
              value: _selectedPoNumber,
              onChanged: (String? value) {
                setState(() {
                  _selectedPoNumber = value;
                });
              },
            ),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final Orientation orientation = MediaQuery.orientationOf(
                  context,
                );
                final List<Widget> cards = _buildMetricCards(data);
                final int desiredColumns = orientation == Orientation.landscape
                    ? 5
                    : 3;
                final int columns = desiredColumns.clamp(1, cards.length);
                const double spacing = 16;
                final double itemWidth =
                    (constraints.maxWidth - (spacing * (columns - 1))) /
                    columns;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: cards
                      .map(
                        (Widget card) =>
                            SizedBox(width: itemWidth, child: card),
                      )
                      .toList(growable: false),
                );
              },
            ),
            const SizedBox(height: 20),
            if (isNarrow)
              Column(
                children: <Widget>[
                  _StageVolumeCard(entries: data.stageQueueEntries),
                  const SizedBox(height: 16),
                  _LineStatusCard(entries: data.lineStatusEntries),
                ],
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    flex: 14,
                    child: _StageVolumeCard(entries: data.stageQueueEntries),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 7,
                    child: _LineStatusCard(entries: data.lineStatusEntries),
                  ),
                ],
              ),
            const SizedBox(height: 20),
            if (isNarrow)
              Column(
                children: <Widget>[
                  _ProductionOrdersTable(entries: data.recentOrderEntries),
                  const SizedBox(height: 16),
                  _HeldItemsCard(entries: data.heldItemEntries),
                ],
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    flex: 11,
                    child: _ProductionOrdersTable(
                      entries: data.recentOrderEntries,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 9,
                    child: _HeldItemsCard(entries: data.heldItemEntries),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildMetricCards(_ProductionDashboardData data) {
    return <Widget>[
      _DashboardMetricCard(
        label: 'Production Orders',
        value: '${data.totalOrderCount}',
        caption:
            '${data.activeOrders} active order${data.activeOrders == 1 ? '' : 's'} loaded',
      ),
      _DashboardMetricCard(
        label: 'Active Lines',
        value: '${data.activeLineCount}/${data.totalLineCount}',
        caption:
            '${data.activeLineCount} working line${data.activeLineCount == 1 ? '' : 's'} right now',
      ),
      _DashboardMetricCard(
        label: 'Completed',
        value: '${data.completedItems}',
        caption: 'Completed production items',
      ),
    ];
  }
}

class _ProductionDashboardData {
  const _ProductionDashboardData({
    required this.filteredOrders,
    required this.itemsByDetailId,
    required this.totalOrderCount,
    required this.activeOrders,
    required this.completedItems,
    required this.totalUnits,
    required this.queuedUnits,
    required this.filteredLineCount,
    required this.holdItems,
    required this.filteredHoldUnitCount,
    required this.redoItems,
    required this.overdueOrders,
    required this.dueTodayOrders,
    required this.dueSoonOrders,
    required this.workingLines,
    required this.unstartedLines,
    required this.activeLineCount,
    required this.totalLineCount,
    required this.stageQueueEntries,
    required this.lineStatusEntries,
    required this.recentOrderEntries,
    required this.heldItemEntries,
  });

  final List<ProductionOrderDetail> filteredOrders;
  final Map<String, List<ProductionUnitItem>> itemsByDetailId;
  final int totalOrderCount;
  final int activeOrders;
  final int completedItems;
  final int totalUnits;
  final int queuedUnits;
  final int filteredLineCount;
  final int holdItems;
  final int filteredHoldUnitCount;
  final int redoItems;
  final int overdueOrders;
  final int dueTodayOrders;
  final int dueSoonOrders;
  final int workingLines;
  final int unstartedLines;
  final int activeLineCount;
  final int totalLineCount;
  final List<_StageQueueEntry> stageQueueEntries;
  final List<_LineStatusEntry> lineStatusEntries;
  final List<_RecentOrderEntry> recentOrderEntries;
  final List<_HeldItemEntry> heldItemEntries;
}

class _StageQueueEntry {
  const _StageQueueEntry({
    required this.label,
    required this.detailCount,
    required this.unitCount,
    required this.itemsInLineCount,
    required this.pendingCount,
    required this.holdCount,
    required this.rejectedCount,
  });

  final String label;
  final int detailCount;
  final int unitCount;
  final int itemsInLineCount;
  final int pendingCount;
  final int holdCount;
  final int rejectedCount;
}

class _RecentOrderEntry {
  const _RecentOrderEntry({
    required this.poNumber,
    required this.subtitle,
    required this.priority,
    required this.status,
  });

  final String poNumber;
  final String subtitle;
  final String priority;
  final String status;
}

class _HeldItemEntry {
  const _HeldItemEntry({
    required this.title,
    required this.subtitle,
    required this.reason,
  });

  final String title;
  final String subtitle;
  final String reason;
}

class _LineStatusEntry {
  const _LineStatusEntry({
    required this.lineName,
    required this.isWorking,
    required this.durationLabel,
    required this.detailLabel,
  });

  final String lineName;
  final bool isWorking;
  final String durationLabel;
  final String detailLabel;
}

_ProductionDashboardData _buildDashboardData({
  required List<ProductionOrderDetail> orders,
  required List<ProductionUnitItem> items,
  required List<ProductionItemStageSummary> summaries,
  required List<WarehouseLineJobRecord> warehouseLineJobs,
  required List<WarehouseDashboardLineRecord> warehouseLines,
  required String? selectedPoNumber,
}) {
  if (kDebugMode) {
    debugPrint(
      '[ProductionDashboard][BuildData] selectedPo=$selectedPoNumber '
      'orders=${orders.length} items=${items.length} warehouseLineJobs=${warehouseLineJobs.length} '
      'warehouseLines=${warehouseLines.length}',
    );
  }

  final List<ProductionOrderDetail> filteredOrders = orders
      .where((ProductionOrderDetail order) {
        return selectedPoNumber == null || order.poNumber == selectedPoNumber;
      })
      .toList(growable: false);
  final int totalOrderCount = orders.where((ProductionOrderDetail order) {
    return selectedPoNumber == null || order.poNumber == selectedPoNumber;
  }).length;
  final Set<String> filteredDetailIds = filteredOrders
      .expand(
        (ProductionOrderDetail order) =>
            order.lines.map((ProductionOrderLineDetail line) => line.id),
      )
      .toSet();
  final Map<String, List<ProductionUnitItem>> itemsByDetailId =
      <String, List<ProductionUnitItem>>{};
  final Map<String, ProductionItemStageSummary> summariesByDetailId =
      <String, ProductionItemStageSummary>{};
  final List<ProductionUnitItem> excludedItems = <ProductionUnitItem>[];
  for (final ProductionUnitItem item in items) {
    if (!filteredDetailIds.contains(item.productionOrderDetailId)) {
      excludedItems.add(item);
      continue;
    }
    itemsByDetailId
        .putIfAbsent(item.productionOrderDetailId, () => <ProductionUnitItem>[])
        .add(item);
  }
  for (final ProductionItemStageSummary summary in summaries) {
    if (filteredDetailIds.contains(summary.productionOrderDetailId)) {
      summariesByDetailId[summary.productionOrderDetailId] = summary;
    }
  }

  final List<ProductionOrderLineDetail> filteredLines = filteredOrders
      .expand((ProductionOrderDetail order) => order.lines)
      .toList(growable: false);
  final List<ProductionUnitItem> filteredItems = itemsByDetailId.values
      .expand((List<ProductionUnitItem> group) => group)
      .toList(growable: false);
  final List<ProductionItemStageSummary> filteredSummaries = summariesByDetailId
      .values
      .toList(growable: false);

  if (kDebugMode) {
    debugPrint(
      '[ProductionDashboard][BuildDataItems] filteredOrders=${filteredOrders.length} '
      'filteredDetails=${filteredDetailIds.length} includedItems=${filteredItems.length} '
      'excludedItems=${excludedItems.length}',
    );
    for (final ProductionUnitItem item in filteredItems) {
      debugPrint(
        '[ProductionDashboard][BuildDataItem] included=true '
        'id=${item.id} detailId=${item.productionOrderDetailId} '
        'unit=${item.unitNumber} status=${item.status} '
        'stageName=${item.currentStageName} stageCode=${item.currentStageCode} '
        'hold=${item.isHold} stain=${item.isStain} redo=${item.isRedo} '
        'warehouseLineId=${item.warehouseLineId}',
      );
    }
    for (final ProductionUnitItem item in excludedItems) {
      debugPrint(
        '[ProductionDashboard][BuildDataItem] included=false '
        'id=${item.id} detailId=${item.productionOrderDetailId} '
        'unit=${item.unitNumber} status=${item.status} '
        'stageName=${item.currentStageName} stageCode=${item.currentStageCode} '
        'hold=${item.isHold} stain=${item.isStain} redo=${item.isRedo} '
        'warehouseLineId=${item.warehouseLineId}',
      );
    }
  }

  final int activeOrders = filteredOrders
      .where((ProductionOrderDetail order) => order.status != 'draft')
      .length;
  final int completedItems = filteredItems.isNotEmpty
      ? filteredItems.where((ProductionUnitItem item) {
          return item.status.trim().toLowerCase() == 'completed';
        }).length
      : filteredSummaries.fold<int>(
          0,
          (int total, ProductionItemStageSummary row) =>
              total + row.completedCount,
        );
  final int totalUnits = filteredLines.fold<int>(
    0,
    (int total, ProductionOrderLineDetail line) =>
        total + line.requestedQuantity,
  );
  final int queuedUnits = filteredItems.isNotEmpty
      ? filteredItems.where((ProductionUnitItem item) {
          final String status = item.status.trim().toLowerCase();
          return !item.isHold &&
              !item.isStain &&
              !_isRedoItem(item) &&
              status != 'completed' &&
              status != 'rejected';
        }).length
      : filteredSummaries.fold<int>(
          0,
          (int total, ProductionItemStageSummary row) =>
              total +
              row.activeInCutting +
              row.activeInEmbroidery +
              row.activeInSewing +
              row.activeInQc +
              row.activeInPacking +
              row.activeInPrinting,
        );
  final int effectiveQueuedUnits = queuedUnits == 0 ? totalUnits : queuedUnits;
  final int holdItems = filteredItems.isNotEmpty
      ? filteredItems.where((ProductionUnitItem item) {
          return item.isHold;
        }).length
      : filteredSummaries.fold<int>(
          0,
          (int total, ProductionItemStageSummary row) => total + row.holdCount,
        );
  final int filteredHoldUnitCount = holdItems;
  final int redoItems = filteredItems.isNotEmpty
      ? filteredItems.where(_isRedoItem).length
      : filteredSummaries.fold<int>(
          0,
          (int total, ProductionItemStageSummary row) => total + row.redoCount,
        );
  final int overdueOrders = 0;
  final int dueTodayOrders = 0;
  final int dueSoonOrders = 0;
  final Map<String, WarehouseLineJobRecord> latestJobByLineId =
      <String, WarehouseLineJobRecord>{};
  for (final WarehouseLineJobRecord job in warehouseLineJobs) {
    final WarehouseLineJobRecord? current =
        latestJobByLineId[job.warehouseLineId];
    final DateTime currentStartedAt =
        current?.startedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final DateTime nextStartedAt =
        job.startedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    if (current == null || nextStartedAt.isAfter(currentStartedAt)) {
      latestJobByLineId[job.warehouseLineId] = job;
    }
  }
  bool latestJobIsWorking(WarehouseLineJobRecord? job) {
    if (job == null) {
      return false;
    }
    final String normalizedStatus = job.status.trim().toLowerCase();
    return normalizedStatus == 'active' || job.completedAt == null;
  }

  final int workingLines = filteredLines.where((
    ProductionOrderLineDetail line,
  ) {
    final List<ProductionUnitItem> lineItems =
        itemsByDetailId[line.id] ?? const <ProductionUnitItem>[];
    if (lineItems.isNotEmpty) {
      return lineItems.any((ProductionUnitItem item) {
        final String status = item.status.trim().toLowerCase();
        return item.warehouseLineId != null &&
            !item.isHold &&
            !item.isStain &&
            status != 'completed' &&
            status != 'rejected';
      });
    }

    final String status = line.stageStatus?.trim().toLowerCase() ?? '';
    return <String>{
      'cutting',
      'embroidering',
      'sewing',
      'qc',
      'packing',
    }.contains(status);
  }).length;
  final int unstartedLines = filteredLines.where((
    ProductionOrderLineDetail line,
  ) {
    return (itemsByDetailId[line.id]?.isEmpty ?? true) &&
        line.stageStatus == null;
  }).length;
  final int activeLineCount = latestJobByLineId.values
      .where(latestJobIsWorking)
      .map((WarehouseLineJobRecord job) => job.warehouseLineId)
      .toSet()
      .length;
  final int totalLineCount = warehouseLines.length;
  final List<ProductionUnitItem> stageQueueItems = filteredItems.isNotEmpty
      ? filteredItems
      : items;
  final List<ProductionOrderLineDetail> stageQueueLines =
      filteredLines.isNotEmpty
      ? filteredLines
      : orders
            .expand((ProductionOrderDetail order) => order.lines)
            .toList(growable: false);
  final Map<String, String> detailIdToPoNumber = <String, String>{};
  for (final ProductionOrderDetail order
      in filteredOrders.isNotEmpty ? filteredOrders : orders) {
    for (final ProductionOrderLineDetail line in order.lines) {
      detailIdToPoNumber[line.id] = order.poNumber;
    }
  }

  final List<String> dashboardStages = <String>[
    'Cutting',
    'Embroidery',
    'Sewing',
    'QC',
    'Packing',
    'Rejected',
  ];
  final List<_StageQueueEntry> stageQueueEntries = dashboardStages
      .map((String stage) {
        final bool isRejectedStage = stage == 'Rejected';
        final bool isCuttingStage = stage == 'Cutting';
        final List<ProductionItemStageSummary> stageSummaryRows =
            filteredSummaries
                .where((ProductionItemStageSummary row) {
                  return _summaryCountForStage(row, stage) > 0;
                })
                .toList(growable: false);
        final List<ProductionUnitItem> stageLiveItems = stageQueueItems
            .where((ProductionUnitItem item) {
              final String status = item.status.trim().toLowerCase();
              if (isRejectedStage) {
                return status == 'rejected';
              }
              return _itemBelongsToStage(item, stage) &&
                  !item.isStain &&
                  status != 'completed' &&
                  status != 'rejected';
            })
            .toList(growable: false);
        final List<ProductionUnitItem> stagePendingItems = stageLiveItems
            .where((ProductionUnitItem item) {
              return !item.isHold && !_isRedoItem(item);
            })
            .toList(growable: false);
        final Set<String> itemDetailIds = stageLiveItems
            .map((ProductionUnitItem item) => item.productionOrderDetailId)
            .toSet();
        final List<ProductionOrderLineDetail> legacyStageLines = stageQueueLines
            .where((ProductionOrderLineDetail line) {
              if (isRejectedStage) {
                return false;
              }
              if (itemsByDetailId[line.id]?.isNotEmpty ?? false) {
                return false;
              }
              if (isCuttingStage &&
                  (line.assignedStage == null ||
                      line.assignedStage!.trim().isEmpty)) {
                return false;
              }
              return _normalizeStageName(line.assignedStage) ==
                      _normalizeStageName(stage) ||
                  _normalizeStageName(_stageLabelForLine(line)) ==
                      _normalizeStageName(stage);
            })
            .toList(growable: false);
        final List<ProductionOrderLineDetail> cuttingPendingLines =
            isCuttingStage
            ? stageQueueLines
                  .where((ProductionOrderLineDetail line) {
                    if (itemsByDetailId[line.id]?.isNotEmpty ?? false) {
                      return false;
                    }
                    return line.assignedStage == null ||
                        line.assignedStage!.trim().isEmpty;
                  })
                  .toList(growable: false)
            : const <ProductionOrderLineDetail>[];
        final int unitCount = stageLiveItems.isNotEmpty
            ? stageLiveItems.length
            : stageSummaryRows.isNotEmpty
            ? stageSummaryRows.fold<int>(
                0,
                (int total, ProductionItemStageSummary row) =>
                    total + _summaryCountForStage(row, stage),
              )
            : <ProductionOrderLineDetail>[
                ...legacyStageLines,
                ...cuttingPendingLines,
              ].fold<int>(
                0,
                (int total, ProductionOrderLineDetail line) =>
                    total + line.requestedQuantity,
              );
        final int itemsInLineCount = stageLiveItems.isNotEmpty
            ? stageLiveItems
                  .where(
                    (ProductionUnitItem item) => item.warehouseLineId != null,
                  )
                  .length
            : stageSummaryRows.isNotEmpty
            ? stageSummaryRows.fold<int>(0, (
                int total,
                ProductionItemStageSummary row,
              ) {
                return total +
                    ((_summaryActiveLineIdForStage(row, stage) ?? '')
                            .trim()
                            .isNotEmpty
                        ? _summaryActiveCountForStage(row, stage)
                        : 0);
              })
            : isCuttingStage
            ? legacyStageLines
                  .where(
                    (ProductionOrderLineDetail line) =>
                        line.warehouseLineId != null,
                  )
                  .fold<int>(
                    0,
                    (int total, ProductionOrderLineDetail line) =>
                        total + line.requestedQuantity,
                  )
            : legacyStageLines
                  .where(
                    (ProductionOrderLineDetail line) =>
                        line.warehouseLineId != null,
                  )
                  .fold<int>(
                    0,
                    (int total, ProductionOrderLineDetail line) =>
                        total + line.requestedQuantity,
                  );
        final int pendingCount = isRejectedStage
            ? 0
            : stageSummaryRows.isNotEmpty
            ? stageSummaryRows.fold<int>(
                0,
                (int total, ProductionItemStageSummary row) =>
                    total + _summaryActiveCountForStage(row, stage),
              )
            : isCuttingStage
            ? stagePendingItems.length + cuttingPendingLines.length
            : stagePendingItems.length;
        final int stageHoldCount = isRejectedStage
            ? 0
            : stageSummaryRows.isNotEmpty
            ? stageSummaryRows.fold<int>(
                0,
                (int total, ProductionItemStageSummary row) =>
                    total + _summaryHeldCountForStage(row, stage),
              )
            : stageLiveItems
                  .where((ProductionUnitItem item) => item.isHold)
                  .length;
        final int stageRejectedCount = isRejectedStage
            ? stageLiveItems.length
            : 0;
        if (kDebugMode) {
          debugPrint(
            '[ProductionDashboard][StageQueue] stage=$stage '
            'liveItems=${stageLiveItems.length} pendingItems=${stagePendingItems.length} '
            'detailIds=${itemDetailIds.length} legacyLines=${legacyStageLines.length} '
            'cuttingPendingLines=${cuttingPendingLines.length} '
            'sourceItems=${stageQueueItems.length} sourceLines=${stageQueueLines.length} '
            'itemsInLineCount=$itemsInLineCount pendingCount=$pendingCount '
            'holdCount=$stageHoldCount rejectedCount=$stageRejectedCount',
          );
          for (final ProductionUnitItem item in stageLiveItems) {
            debugPrint(
              '[ProductionDashboard][StageQueueItem] stage=$stage '
              'itemId=${item.id} detailId=${item.productionOrderDetailId} unit=${item.unitNumber} '
              'status=${item.status} stageName=${item.currentStageName} '
              'stageCode=${item.currentStageCode} hold=${item.isHold} '
              'stain=${item.isStain} redo=${item.isRedo} '
              'warehouseLineId=${item.warehouseLineId}',
            );
          }
          for (final ProductionOrderLineDetail line in legacyStageLines) {
            debugPrint(
              '[ProductionDashboard][StageQueueLegacyLine] stage=$stage '
              'detailId=${line.id} line=${line.lineNumber} assignedStage=${line.assignedStage} '
              'stageStatus=${line.stageStatus} requestedQty=${line.requestedQuantity} '
              'warehouseLineId=${line.warehouseLineId}',
            );
          }
          for (final ProductionOrderLineDetail line in cuttingPendingLines) {
            debugPrint(
              '[ProductionDashboard][StageQueuePendingLine] stage=$stage '
              'detailId=${line.id} line=${line.lineNumber} assignedStage=${line.assignedStage} '
              'stageStatus=${line.stageStatus} requestedQty=${line.requestedQuantity} '
              'warehouseLineId=${line.warehouseLineId}',
            );
          }
        }
        return _StageQueueEntry(
          label: stage == 'QC' ? 'QC Alerts' : stage,
          detailCount: itemDetailIds.isNotEmpty
              ? itemDetailIds.length
              : stageSummaryRows.isNotEmpty
              ? stageSummaryRows.length
              : legacyStageLines.length + cuttingPendingLines.length,
          unitCount: unitCount,
          itemsInLineCount: itemsInLineCount,
          pendingCount: pendingCount,
          holdCount: stageHoldCount,
          rejectedCount: stageRejectedCount,
        );
      })
      .toList(growable: false);

  final List<ProductionOrderDetail> recentOrdersSorted =
      <ProductionOrderDetail>[...filteredOrders]
        ..sort((ProductionOrderDetail a, ProductionOrderDetail b) {
          return a.dueDate.compareTo(b.dueDate);
        });
  final List<_RecentOrderEntry> recentOrderEntries = recentOrdersSorted
      .take(6)
      .map((ProductionOrderDetail order) {
        return _RecentOrderEntry(
          poNumber: order.poNumber,
          subtitle:
              '${order.customerName} / ${order.totalQuantity} units / due ${_formatLongDate(order.dueDate)}',
          priority: _titleCase(order.priority),
          status: _titleCase(order.status),
        );
      })
      .toList(growable: false);

  final Map<String, ProductionOrderDetail> orderByDetailId =
      <String, ProductionOrderDetail>{};
  final Map<String, ProductionOrderLineDetail> lineByDetailId =
      <String, ProductionOrderLineDetail>{};
  for (final ProductionOrderDetail order in filteredOrders) {
    for (final ProductionOrderLineDetail line in order.lines) {
      orderByDetailId[line.id] = order;
      lineByDetailId[line.id] = line;
    }
  }
  final List<_HeldItemEntry> heldItemEntries = itemsByDetailId.values
      .expand((List<ProductionUnitItem> group) => group)
      .where((ProductionUnitItem item) => item.isHold)
      .take(8)
      .map((ProductionUnitItem item) {
        final ProductionOrderDetail? order =
            orderByDetailId[item.productionOrderDetailId];
        final ProductionOrderLineDetail? line =
            lineByDetailId[item.productionOrderDetailId];
        final String title =
            '${order?.poNumber ?? 'Unknown PO'} / Line ${line?.lineNumber ?? '-'} / Unit ${item.unitNumber}';
        final String subtitle =
            '${line?.productName ?? 'Unknown product'} / ${item.currentStageName ?? line?.assignedStage ?? 'Unknown stage'}';
        final String reason = item.holdReason?.trim().isNotEmpty == true
            ? item.holdReason!
            : 'No hold reason provided';
        return _HeldItemEntry(title: title, subtitle: subtitle, reason: reason);
      })
      .toList(growable: false);

  final List<_LineStatusEntry> lineStatusEntries = warehouseLines
      .map((WarehouseDashboardLineRecord line) {
        final WarehouseLineJobRecord? latestJob = latestJobByLineId[line.id];
        final bool isWorking = latestJobIsWorking(latestJob);
        final String detailLabel;
        if (latestJob == null) {
          detailLabel = line.stageName?.trim().isNotEmpty == true
              ? line.stageName!
              : 'No current detail';
        } else {
          final String stageName =
              latestJob.stageName?.trim().isNotEmpty == true
              ? latestJob.stageName!
              : (line.stageName?.trim().isNotEmpty == true
                    ? line.stageName!
                    : 'Unassigned stage');
          detailLabel = isWorking
              ? '${latestJob.poNumber} / $stageName'
              : 'Idle / $stageName';
        }
        return _LineStatusEntry(
          lineName: line.name,
          isWorking: isWorking,
          durationLabel: isWorking
              ? _formatWorkingDuration(
                  latestJob!.startedAt,
                  latestJob.completedAt,
                )
              : '--',
          detailLabel: detailLabel,
        );
      })
      .toList(growable: false);

  return _ProductionDashboardData(
    filteredOrders: filteredOrders,
    itemsByDetailId: itemsByDetailId,
    totalOrderCount: totalOrderCount,
    activeOrders: activeOrders,
    completedItems: completedItems,
    totalUnits: totalUnits,
    queuedUnits: effectiveQueuedUnits,
    filteredLineCount: filteredLines.length,
    holdItems: holdItems,
    filteredHoldUnitCount: filteredHoldUnitCount,
    redoItems: redoItems,
    overdueOrders: overdueOrders,
    dueTodayOrders: dueTodayOrders,
    dueSoonOrders: dueSoonOrders,
    workingLines: workingLines,
    unstartedLines: unstartedLines,
    activeLineCount: activeLineCount,
    totalLineCount: totalLineCount,
    stageQueueEntries: stageQueueEntries,
    lineStatusEntries: lineStatusEntries,
    recentOrderEntries: recentOrderEntries,
    heldItemEntries: heldItemEntries,
  );
}

String _stageLabelForLine(ProductionOrderLineDetail line) {
  final String status = line.stageStatus?.trim() ?? '';
  if (status.isEmpty) {
    return line.assignedStage?.trim().isNotEmpty == true
        ? line.assignedStage!
        : 'Unstarted';
  }

  switch (status.toLowerCase()) {
    case 'cutting':
      return 'Cutting';
    case 'embroidering':
      return 'Embroidery';
    case 'sewing':
      return 'Sewing';
    case 'qc':
      return 'QC';
    case 'packing':
      return 'Packing';
    default:
      return line.assignedStage?.trim().isNotEmpty == true
          ? line.assignedStage!
          : 'Other';
  }
}

int _summaryCountForStage(ProductionItemStageSummary row, String stage) {
  return switch (stage) {
    'Cutting' => row.inCutting,
    'Embroidery' => row.inEmbroidery,
    'Sewing' => row.inSewing,
    'QC' => row.inQc,
    'Packing' => row.inPacking,
    'Printing' => row.inPrinting,
    _ => 0,
  };
}

int _summaryHeldCountForStage(ProductionItemStageSummary row, String stage) {
  return switch (stage) {
    'Cutting' => row.heldInCutting,
    'Embroidery' => row.heldInEmbroidery,
    'Sewing' => row.heldInSewing,
    'QC' => row.heldInQc,
    'Packing' => row.heldInPacking,
    'Printing' => row.heldInPrinting,
    _ => 0,
  };
}

int _summaryActiveCountForStage(ProductionItemStageSummary row, String stage) {
  return switch (stage) {
    'Cutting' => row.activeInCutting,
    'Embroidery' => row.activeInEmbroidery,
    'Sewing' => row.activeInSewing,
    'QC' => row.activeInQc,
    'Packing' => row.activeInPacking,
    'Printing' => row.activeInPrinting,
    _ => 0,
  };
}

String? _summaryActiveLineIdForStage(
  ProductionItemStageSummary row,
  String stage,
) {
  return switch (stage) {
    'Cutting' => row.activeCuttingWarehouseLineId,
    'Embroidery' => row.activeEmbroideryWarehouseLineId,
    'Sewing' => row.activeSewingWarehouseLineId,
    'QC' => row.activeQcWarehouseLineId,
    'Packing' => row.activePackingWarehouseLineId,
    'Printing' => row.activePrintingWarehouseLineId,
    _ => null,
  };
}

String _normalizeStageName(String? value) {
  final String normalized = (value ?? '').trim().toLowerCase().replaceAll(
    RegExp(r'\s+'),
    '_',
  );
  switch (normalized) {
    case 'qc alerts':
    case 'quality_control':
    case 'quality_check':
    case 'quality':
    case 'qc':
      return 'qc';
    case 'cut':
    case 'cutted':
    case 'cutting':
      return 'cutting';
    case 'embroidering':
    case 'embroidered':
    case 'embroidery':
      return 'embroidery';
    case 'sewed':
    case 'sewing':
      return 'sewing';
    case 'print':
    case 'printed':
    case 'printing':
      return 'printing';
    case 'pack':
    case 'packed':
    case 'packing':
      return 'packing';
    default:
      return normalized;
  }
}

bool _itemBelongsToStage(ProductionUnitItem item, String stage) {
  final String currentStageCode = item.currentStageCode?.trim() ?? '';
  if (currentStageCode.isNotEmpty) {
    return _normalizeStageName(currentStageCode) == _normalizeStageName(stage);
  }

  final String currentStageName = item.currentStageName?.trim() ?? '';
  return _normalizeStageName(currentStageName) == _normalizeStageName(stage);
}

bool _isRedoItem(ProductionUnitItem item) {
  return item.isRedo || item.status.trim().toLowerCase() == 'redo';
}

String _titleCase(String value) {
  final List<String> words = value
      .replaceAll('_', ' ')
      .trim()
      .split(RegExp(r'\s+'))
      .where((String word) => word.isNotEmpty)
      .toList(growable: false);
  if (words.isEmpty) {
    return 'Unknown';
  }
  return words
      .map(
        (String word) =>
            '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
      )
      .join(' ');
}

String _formatLongDate(DateTime value) {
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

class _ProductionHeroCard extends StatelessWidget {
  const _ProductionHeroCard({
    required this.warehouseName,
    required this.activeOrders,
    required this.onRefresh,
  });

  final String warehouseName;
  final int activeOrders;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.tokens.cardRadius),
        gradient: context.tokens.heroGradient,
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: context.shellPanelMutedColor,
                    borderRadius: BorderRadius.circular(
                      context.tokens.pillRadius,
                    ),
                    border: Border.all(color: context.shellBorderColor),
                  ),
                  child: Text(
                    'Production Overview',
                    style: context.theme.textTheme.labelLarge?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  warehouseName,
                  style: context.theme.textTheme.displaySmall?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '$activeOrders active order${activeOrders == 1 ? '' : 's'} in production.',
                  style: context.theme.textTheme.bodyLarge?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          IconButton.filledTonal(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
    );
  }
}

class _ProductionPoFilterBar extends StatefulWidget {
  const _ProductionPoFilterBar({
    required this.poNumbers,
    required this.value,
    required this.onChanged,
  });

  final List<String> poNumbers;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  State<_ProductionPoFilterBar> createState() => _ProductionPoFilterBarState();
}

class _ProductionPoFilterBarState extends State<_ProductionPoFilterBar> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value ?? '');
  }

  @override
  void didUpdateWidget(covariant _ProductionPoFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String nextText = widget.value ?? '';
    if (_controller.text != nextText) {
      _controller.text = nextText;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        SizedBox(
          width: 320,
          child: DropdownMenu<String>(
            controller: _controller,
            width: 320,
            enableSearch: true,
            enableFilter: true,
            requestFocusOnTap: true,
            hintText: 'Filter PO',
            label: const Text('Production Order'),
            initialSelection: widget.value,
            inputDecorationTheme: InputDecorationTheme(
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
            ),
            dropdownMenuEntries: widget.poNumbers
                .map(
                  (String poNumber) => DropdownMenuEntry<String>(
                    value: poNumber,
                    label: poNumber,
                  ),
                )
                .toList(growable: false),
            onSelected: widget.onChanged,
          ),
        ),
        if (widget.value != null)
          TextButton(
            onPressed: () {
              _controller.clear();
              widget.onChanged(null);
            },
            child: const Text('All POs'),
          ),
      ],
    );
  }
}

class _DashboardMetricCard extends StatelessWidget {
  const _DashboardMetricCard({
    required this.label,
    required this.value,
    required this.caption,
  });

  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.shellSoftTextColor,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: context.theme.textTheme.headlineMedium?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              caption,
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StageVolumeCard extends StatelessWidget {
  const _StageVolumeCard({required this.entries});

  final List<_StageQueueEntry> entries;

  @override
  Widget build(BuildContext context) {
    return _DashboardPanel(
      title: 'Stage Queue',
      subtitle:
          'Live queue depth by production stage from the current warehouse view.',
      child: entries.isEmpty
          ? const _PanelEmptyCopy(
              message: 'No stage queue data is available for this filter.',
            )
          : LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double width = constraints.maxWidth;
                final int columns = width >= 900
                    ? 3
                    : width >= 560
                    ? 2
                    : 1;
                final double spacing = 14;
                final double itemWidth =
                    (width - (spacing * (columns - 1))) / columns;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: entries
                      .map((_StageQueueEntry entry) {
                        return SizedBox(
                          width: itemWidth,
                          child: _StageQueueTile(entry: entry),
                        );
                      })
                      .toList(growable: false),
                );
              },
            ),
    );
  }
}

class _LineStatusCard extends StatelessWidget {
  const _LineStatusCard({required this.entries});

  final List<_LineStatusEntry> entries;

  @override
  Widget build(BuildContext context) {
    return _DashboardPanel(
      title: 'Warehouse Lines',
      subtitle:
          'Working state and duration from the existing Supabase warehouse line sources.',
      child: entries.isEmpty
          ? _PanelEmptyCopy(
              message: 'No warehouse lines are available for this warehouse.',
            )
          : Column(
              children: entries
                  .map((_LineStatusEntry entry) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _LineStatusTile(entry: entry),
                    );
                  })
                  .toList(growable: false),
            ),
    );
  }
}

class _DashboardPanel extends StatelessWidget {
  const _DashboardPanel({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: context.theme.textTheme.titleLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
            const SizedBox(height: 18),
            child,
          ],
        ),
      ),
    );
  }
}

class _PanelEmptyCopy extends StatelessWidget {
  const _PanelEmptyCopy({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Text(
      message,
      style: context.theme.textTheme.bodyMedium?.copyWith(
        color: context.shellMutedTextColor,
      ),
    );
  }
}

class _ProductionOrdersTable extends StatelessWidget {
  const _ProductionOrdersTable({required this.entries});

  final List<_RecentOrderEntry> entries;

  @override
  Widget build(BuildContext context) {
    return _DashboardPanel(
      title: 'Recent Production Orders',
      subtitle:
          'Closest due production orders inside the current dashboard view.',
      child: entries.isEmpty
          ? const _PanelEmptyCopy(
              message: 'No production orders match the current date filter.',
            )
          : Column(
              children: entries
                  .map((_RecentOrderEntry entry) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _RecentOrderTile(entry: entry),
                    );
                  })
                  .toList(growable: false),
            ),
    );
  }
}

class _HeldItemsCard extends StatelessWidget {
  const _HeldItemsCard({required this.entries});

  final List<_HeldItemEntry> entries;

  @override
  Widget build(BuildContext context) {
    return _DashboardPanel(
      title: 'Held Items',
      subtitle: 'Unit items currently blocked in the visible production queue.',
      child: entries.isEmpty
          ? const _PanelEmptyCopy(
              message: 'No held items are visible in this production filter.',
            )
          : Column(
              children: entries
                  .map((_HeldItemEntry entry) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _HeldItemTile(entry: entry),
                    );
                  })
                  .toList(growable: false),
            ),
    );
  }
}

class _StageQueueTile extends StatelessWidget {
  const _StageQueueTile({required this.entry});

  final _StageQueueEntry entry;

  @override
  Widget build(BuildContext context) {
    final Color accentColor = _stageAccentColor(entry.label);
    final String? route = _stageRouteForLabel(entry.label);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: route == null ? null : () => context.go(route),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: context.shellPanelMutedColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.shellBorderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      entry.label,
                      style: context.theme.textTheme.titleMedium?.copyWith(
                        color: context.shellPrimaryTextColor,
                      ),
                    ),
                  ),
                  if (route != null) ...<Widget>[
                    Icon(
                      Icons.arrow_outward_rounded,
                      size: 16,
                      color: context.shellMutedTextColor,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: accentColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${entry.detailCount} detail${entry.detailCount == 1 ? '' : 's'} / ${entry.unitCount} unit${entry.unitCount == 1 ? '' : 's'}',
                style: context.theme.textTheme.bodySmall?.copyWith(
                  color: context.shellMutedTextColor,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  _StageStatTile(
                    label: 'In Line',
                    value: '${entry.itemsInLineCount}',
                  ),
                  _StageStatTile(
                    label: 'Pending',
                    value: '${entry.pendingCount}',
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

String? _stageRouteForLabel(String label) {
  return switch (label) {
    'Cutting' => AppRoutePaths.productionCutting,
    'Embroidery' => AppRoutePaths.productionEmbroidery,
    'Sewing' => AppRoutePaths.productionSewing,
    'QC Alerts' => AppRoutePaths.productionQcAlerts,
    'Packing' => AppRoutePaths.productionPacking,
    'Rejected' => AppRoutePaths.productionRejected,
    _ => null,
  };
}

class _StageStatTile extends StatelessWidget {
  const _StageStatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 112,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.toUpperCase(),
            style: context.theme.textTheme.labelSmall?.copyWith(
              color: context.shellSoftTextColor,
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: context.theme.textTheme.titleLarge?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentOrderTile extends StatelessWidget {
  const _RecentOrderTile({required this.entry});

  final _RecentOrderEntry entry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(18),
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
                  entry.poNumber,
                  style: context.theme.textTheme.titleMedium?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  entry.subtitle,
                  style: context.theme.textTheme.bodyMedium?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: <Widget>[
              _StatusBadge(
                label: entry.priority,
                color: _priorityColor(entry.priority),
              ),
              _StatusBadge(
                label: entry.status,
                color: _statusColor(entry.status),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LineStatusTile extends StatelessWidget {
  const _LineStatusTile({required this.entry});

  final _LineStatusEntry entry;

  @override
  Widget build(BuildContext context) {
    final Color accent = entry.isWorking
        ? const Color(0xFF4FC39A)
        : const Color(0xFF6F7D90);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  entry.lineName,
                  style: context.theme.textTheme.titleSmall?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  entry.detailLabel,
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              _StatusBadge(
                label: entry.isWorking ? 'Working' : 'Idle',
                color: accent,
              ),
              const SizedBox(height: 8),
              Text(
                entry.durationLabel,
                style: context.theme.textTheme.bodySmall?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeldItemTile extends StatelessWidget {
  const _HeldItemTile({required this.entry});

  final _HeldItemEntry entry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(18),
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
                  entry.title,
                  style: context.theme.textTheme.titleMedium?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  entry.subtitle,
                  style: context.theme.textTheme.bodyMedium?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: _StatusBadge(
              label: entry.reason,
              color: const Color(0xFF7A5C61),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        label,
        overflow: TextOverflow.ellipsis,
        style: context.theme.textTheme.bodySmall?.copyWith(
          color: context.shellPrimaryTextColor,
        ),
      ),
    );
  }
}

Color _stageAccentColor(String label) {
  switch (_normalizeStageName(label)) {
    case 'cutting':
      return const Color(0xFF56A8E6);
    case 'embroidery':
      return const Color(0xFF8A7CF7);
    case 'sewing':
      return const Color(0xFF4FC39A);
    case 'qc':
      return const Color(0xFFF3B44D);
    case 'packing':
      return const Color(0xFFE76F8D);
    default:
      return const Color(0xFF9DA5B4);
  }
}

Color _priorityColor(String label) {
  switch (label.toLowerCase()) {
    case 'urgent':
      return const Color(0xFFE8684A);
    case 'high':
      return const Color(0xFFF3B44D);
    case 'normal':
      return const Color(0xFF7D8795);
    default:
      return const Color(0xFF5B8FF9);
  }
}

Color _statusColor(String label) {
  switch (label.toLowerCase()) {
    case 'ongoing':
    case 'in progress':
      return const Color(0xFF6F7D90);
    case 'completed':
      return const Color(0xFF4FC39A);
    case 'draft':
      return const Color(0xFF7D8795);
    default:
      return const Color(0xFF5B8FF9);
  }
}

class _ProductionDashboardEmptyState extends StatelessWidget {
  const _ProductionDashboardEmptyState({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Production Overview Unavailable',
              style: context.theme.textTheme.headlineSmall?.copyWith(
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
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatWorkingDuration(DateTime? startedAt, DateTime? completedAt) {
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
