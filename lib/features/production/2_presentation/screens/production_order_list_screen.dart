import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:production_system_online/app/config/app_router.dart';
import 'package:production_system_online/app/state/app_session_controller.dart';
import 'package:production_system_online/app/theme/app_theme.dart';
import 'package:production_system_online/app/widgets/branded_loading_indicator.dart';
import 'package:production_system_online/core/rbac/route_access.dart';
import 'package:production_system_online/core/rbac/route_access_service.dart';
import 'package:production_system_online/dependencies_injection.dart';
import 'package:production_system_online/features/production/0_data/models/production_order_detail.dart';
import 'package:production_system_online/features/production/2_presentation/bloc/production_order_list_bloc.dart';
import 'package:production_system_online/features/production/2_presentation/bloc/production_order_list_event.dart';
import 'package:production_system_online/features/production/2_presentation/bloc/production_order_list_state.dart';

class ProductionOrderListScreenProvider extends StatelessWidget {
  const ProductionOrderListScreenProvider({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ProductionOrderListBloc>(
      create: (_) => getIt<ProductionOrderListBloc>(),
      child: const ProductionOrderListScreen(),
    );
  }
}

class ProductionOrderListScreen extends StatefulWidget {
  const ProductionOrderListScreen({super.key});

  @override
  State<ProductionOrderListScreen> createState() =>
      _ProductionOrderListScreenState();
}

class _ProductionOrderListScreenState extends State<ProductionOrderListScreen> {
  String? _lastWarehouseId;
  int _lastProductionRefreshToken = 0;
  String? _selectedOrderId;
  String _searchQuery = '';
  RouteAccess _access = const RouteAccess.none();
  bool _isLoadingAccess = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final AppSessionController session = AppSessionScope.of(context);
    final String? warehouseId = session.selectedWarehouse?.id;
    final int refreshToken = session.productionRefreshToken;

    if (_lastWarehouseId != warehouseId) {
      _lastWarehouseId = warehouseId;
      _lastProductionRefreshToken = refreshToken;
      _loadAccessAndOrders(warehouseId);
      return;
    }

    if (_lastProductionRefreshToken != refreshToken) {
      _lastProductionRefreshToken = refreshToken;
      if (warehouseId != null && _access.canView) {
        _loadOrders();
      }
    }
  }

  Future<void> _loadAccessAndOrders(String? warehouseId) async {
    if (warehouseId == null) {
      setState(() {
        _selectedOrderId = null;
        _access = const RouteAccess.none();
        _isLoadingAccess = false;
      });
      return;
    }

    setState(() {
      _isLoadingAccess = true;
    });

    try {
      debugPrint(
        '[ProductionOrderListScreen] Loading access for warehouseId=$warehouseId route=${RouteAccessService.productionOrdersRoute}',
      );
      final RouteAccess access = await getIt<RouteAccessService>().getAccess(
        route: RouteAccessService.productionOrdersRoute,
        warehouseId: warehouseId,
      );
      if (!mounted || _lastWarehouseId != warehouseId) {
        return;
      }

      setState(() {
        _access = access;
        _isLoadingAccess = false;
        if (!access.canView) {
          _selectedOrderId = null;
        }
      });

      if (!access.canView) {
        debugPrint(
          '[ProductionOrderListScreen] Access denied for warehouseId=$warehouseId',
        );
        return;
      }

      debugPrint(
        '[ProductionOrderListScreen] Access granted for warehouseId=$warehouseId; loading orders.',
      );
      _loadOrders();
    } catch (error, stackTrace) {
      debugPrint(
        '[ProductionOrderListScreen] Failed loading access/orders bootstrap for warehouseId=$warehouseId: $error',
      );
      debugPrint('[ProductionOrderListScreen] Stack trace:\n$stackTrace');
      if (!mounted || _lastWarehouseId != warehouseId) {
        return;
      }
      setState(() {
        _access = const RouteAccess.none();
        _isLoadingAccess = false;
        _selectedOrderId = null;
      });
    }
  }

  void _loadOrders() {
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (warehouseId == null || !_access.canView) {
      return;
    }

    context.read<ProductionOrderListBloc>().add(
      ProductionOrderListEvent.load(warehouseId: warehouseId),
    );
  }

  void _openCreate() {
    context.go(AppRoutePaths.productionOrdersCreate);
  }

  Future<void> _showOrderDetailsModal(ProductionOrderDetail order) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        final double maxHeight = MediaQuery.sizeOf(context).height * 0.9;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: _PoSectionCard(
                title: order.poNumber,
                subtitle: '',
                subtitleWidget: _PoModalSubtitleRow(order: order),
                child: _PoDetailPanel(order: order),
              ),
            ),
          ),
        );
      },
    );
  }

  void _syncSelectedOrder(List<ProductionOrderDetail> orders) {
    final List<ProductionOrderDetail> filteredOrders = _visibleOrders(orders);
    if (filteredOrders.isEmpty) {
      _selectedOrderId = null;
      return;
    }

    final bool selectedStillExists = filteredOrders.any((
      ProductionOrderDetail order,
    ) {
      return order.id == _selectedOrderId;
    });

    if (!selectedStillExists) {
      _selectedOrderId = filteredOrders.first.id;
    }
  }

  List<ProductionOrderDetail> _visibleOrders(
    List<ProductionOrderDetail> orders,
  ) {
    final String query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      final List<ProductionOrderDetail> sortedOrders =
          List<ProductionOrderDetail>.from(orders);
      sortedOrders.sort(
        (ProductionOrderDetail left, ProductionOrderDetail right) =>
            left.dueDate.compareTo(right.dueDate),
      );
      return sortedOrders;
    }

    final List<ProductionOrderDetail> filtered = orders.where((
      ProductionOrderDetail order,
    ) {
      final bool orderMatches = <String>[
        order.poNumber,
        order.customerName,
        order.customerReference ?? '',
        order.priority,
        order.status,
        order.notes ?? '',
      ].any((String value) => value.toLowerCase().contains(query));

      final bool lineMatches = order.lines.any((
        ProductionOrderLineDetail line,
      ) {
        return <String>[
          line.productName,
          line.productCode,
          line.sku,
          line.color,
          line.size,
          line.assignedStage ?? '',
          line.stageStatus ?? '',
        ].any((String value) => value.toLowerCase().contains(query));
      });

      return orderMatches || lineMatches;
    }).toList();

    filtered.sort(
      (ProductionOrderDetail left, ProductionOrderDetail right) =>
          left.dueDate.compareTo(right.dueDate),
    );

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final String warehouseName =
        AppSessionScope.of(context).selectedWarehouse?.name ??
        'No warehouse selected';
    return BlocBuilder<ProductionOrderListBloc, ProductionOrderListState>(
      builder: (BuildContext context, ProductionOrderListState state) {
        final List<ProductionOrderDetail> visibleOrders = _visibleOrders(
          state.orders,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _syncSelectedOrder(state.orders);
          }
        });
        final ProductionOrderDetail? selectedOrder = visibleOrders
            .where(
              (ProductionOrderDetail order) => order.id == _selectedOrderId,
            )
            .cast<ProductionOrderDetail?>()
            .firstWhere(
              (ProductionOrderDetail? order) => order != null,
              orElse: () =>
                  visibleOrders.isNotEmpty ? visibleOrders.first : null,
            );

        if (_isLoadingAccess || state.isLoading) {
          return const Center(child: BrandedLoadingIndicator());
        }

        if (!_access.canView) {
          return _InlineListState(
            title: 'No Access',
            message:
                'You do not have permission to view production orders in this warehouse.',
            actionLabel: 'Go Back',
            onAction: () => context.go(
              AppRouter.resolveAccessibleShellLocation(
                AppSessionScope.of(context).allowedRouteLocations,
              ),
            ),
          );
        }

        if (state.errorMessage != null) {
          return _InlineListState(
            title: 'Production Orders Unavailable',
            message: state.errorMessage!,
            actionLabel: 'Retry',
            onAction: _loadOrders,
          );
        }

        if (state.orders.isEmpty) {
          return Padding(
            padding: EdgeInsets.all(context.tokens.pagePadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(height: context.tokens.sectionGap),
                Expanded(
                  child: _InlineListState(
                    title: 'No Production Orders Yet',
                    message:
                        'Start your first production order for $warehouseName and track releases from one place.',
                    actionLabel: 'Create PO',
                    onAction: _access.canCreate ? _openCreate : null,
                  ),
                ),
              ],
            ),
          );
        }

        return Padding(
          padding: EdgeInsets.all(context.tokens.pagePadding),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final Orientation orientation = MediaQuery.orientationOf(context);
              final bool useVerticalLayout = orientation == Orientation.portrait
                  ? constraints.maxWidth < 1100
                  : constraints.maxWidth < 900;
              final bool showDetailSidebar =
                  !useVerticalLayout && selectedOrder != null;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(height: context.tokens.sectionGap),
                  Expanded(
                    child: useVerticalLayout
                        ? _PoSectionCard(
                            title: '',
                            subtitle: '',
                            headerTrailing: _PoQueueSearchBar(
                              searchQuery: _searchQuery,
                              totalCount: visibleOrders.length,
                              useRowLayout: false,
                              onSearchChanged: (String value) {
                                setState(() {
                                  _searchQuery = value;
                                  _syncSelectedOrder(state.orders);
                                });
                              },
                              onClear: () {
                                setState(() {
                                  _searchQuery = '';
                                  _syncSelectedOrder(state.orders);
                                });
                              },
                              onCreate: _access.canCreate ? _openCreate : null,
                            ),
                            child: _PoQueueTable(
                              orders: visibleOrders,
                              selectedOrderId: selectedOrder?.id,
                              warehouseName: warehouseName,
                              onSelect: (ProductionOrderDetail order) async {
                                setState(() {
                                  _selectedOrderId = order.id;
                                });
                                await _showOrderDetailsModal(order);
                              },
                            ),
                          )
                        : showDetailSidebar
                        ? Row(
                            children: <Widget>[
                              Expanded(
                                flex: 9,
                                child: _PoSectionCard(
                                  title: '',
                                  subtitle: '',
                                  headerTrailing: _PoQueueSearchBar(
                                    searchQuery: _searchQuery,
                                    totalCount: visibleOrders.length,
                                    useRowLayout: false,
                                    onSearchChanged: (String value) {
                                      setState(() {
                                        _searchQuery = value;
                                        _syncSelectedOrder(state.orders);
                                      });
                                    },
                                    onClear: () {
                                      setState(() {
                                        _searchQuery = '';
                                        _syncSelectedOrder(state.orders);
                                      });
                                    },
                                    onCreate: _access.canCreate
                                        ? _openCreate
                                        : null,
                                  ),
                                  child: _PoQueueTable(
                                    orders: visibleOrders,
                                    selectedOrderId: selectedOrder.id,
                                    warehouseName: warehouseName,
                                    onSelect: (ProductionOrderDetail order) {
                                      setState(() {
                                        _selectedOrderId = order.id;
                                      });
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                flex: 4,
                                child: _PoSectionCard(
                                  title: 'PO Details',
                                  subtitle:
                                      'Line and customer details for ${selectedOrder.poNumber}.',
                                  child: _PoDetailPanel(order: selectedOrder),
                                ),
                              ),
                            ],
                          )
                        : _PoSectionCard(
                            title: '',
                            subtitle: '',
                            headerTrailing: _PoQueueSearchBar(
                              searchQuery: _searchQuery,
                              totalCount: visibleOrders.length,
                              useRowLayout: true,
                              onSearchChanged: (String value) {
                                setState(() {
                                  _searchQuery = value;
                                  _syncSelectedOrder(state.orders);
                                });
                              },
                              onClear: () {
                                setState(() {
                                  _searchQuery = '';
                                  _syncSelectedOrder(state.orders);
                                });
                              },
                              onCreate: _access.canCreate ? _openCreate : null,
                            ),
                            child: _PoQueueTable(
                              orders: visibleOrders,
                              selectedOrderId: selectedOrder?.id,
                              warehouseName: warehouseName,
                              onSelect: (ProductionOrderDetail order) {
                                setState(() {
                                  _selectedOrderId = order.id;
                                });
                              },
                            ),
                          ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _PoSectionCard extends StatelessWidget {
  const _PoSectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
    this.headerTrailing,
    this.subtitleWidget,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final Widget? headerTrailing;
  final Widget? subtitleWidget;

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
                    headerTrailing != null && constraints.maxWidth < 960;
                final bool hasTitle = title.trim().isNotEmpty;
                final bool hasSubtitle = subtitle.trim().isNotEmpty;
                final bool hasSubtitleWidget = subtitleWidget != null;

                if (useStackedHeader) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (hasTitle)
                        Text(
                          title,
                          style: context.theme.textTheme.titleLarge?.copyWith(
                            color: context.shellPrimaryTextColor,
                          ),
                        ),
                      if (hasSubtitle) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                      ],
                      if (hasSubtitleWidget) ...<Widget>[
                        const SizedBox(height: 10),
                        subtitleWidget!,
                      ],
                      if (hasTitle || hasSubtitle || hasSubtitleWidget)
                        const SizedBox(height: 14),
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
                            if (hasSubtitleWidget) ...<Widget>[
                              const SizedBox(height: 10),
                              subtitleWidget!,
                            ],
                          ],
                        ),
                      ),
                    if (headerTrailing != null) ...<Widget>[
                      if (hasTitle || hasSubtitle) const SizedBox(width: 18),
                      Flexible(child: headerTrailing!),
                    ],
                  ],
                );
              },
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _PoQueueSearchBar extends StatelessWidget {
  const _PoQueueSearchBar({
    required this.searchQuery,
    required this.totalCount,
    required this.useRowLayout,
    required this.onSearchChanged,
    required this.onClear,
    this.onCreate,
  });

  final String searchQuery;
  final int totalCount;
  final bool useRowLayout;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClear;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final Widget orderCount = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: TextButton(
        onPressed: null,
        style: TextButton.styleFrom(
          disabledForegroundColor: context.shellPrimaryTextColor,
          backgroundColor: context.shellPanelColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text('Orders  $totalCount'),
      ),
    );

    final Widget searchField = TextField(
      onChanged: onSearchChanged,
      controller: TextEditingController(text: searchQuery)
        ..selection = TextSelection.collapsed(offset: searchQuery.length),
      decoration: InputDecoration(
        hintText: 'Search PO, customer, product, SKU, stage, or notes...',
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

    if (!useRowLayout) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          orderCount,
          if (onCreate != null) ...<Widget>[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.post_add_rounded),
              label: const Text('Create PO'),
            ),
          ],
          const SizedBox(height: 12),
          searchField,
        ],
      );
    }

    return Row(
      children: <Widget>[
        orderCount,
        const SizedBox(width: 12),
        Expanded(child: searchField),
        if (onCreate != null) ...<Widget>[
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.post_add_rounded),
            label: const Text('Create PO'),
          ),
        ],
      ],
    );
  }
}

class _PoQueueTable extends StatelessWidget {
  const _PoQueueTable({
    required this.orders,
    required this.selectedOrderId,
    required this.warehouseName,
    required this.onSelect,
  });

  final List<ProductionOrderDetail> orders;
  final String? selectedOrderId;
  final String warehouseName;
  final ValueChanged<ProductionOrderDetail> onSelect;

  @override
  Widget build(BuildContext context) {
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
            child: const Row(
              children: <Widget>[
                _PoTableHeaderCell(flex: 26, label: 'Production Order'),
                _PoTableHeaderCell(flex: 24, label: 'Customer'),
                _PoTableHeaderCell(flex: 16, label: 'Priority'),
                _PoTableHeaderCell(flex: 10, label: 'Qty'),
                _PoTableHeaderCell(flex: 12, label: 'Lines'),
                _PoTableHeaderCell(flex: 12, label: 'Due'),
                _PoTableHeaderCell(flex: 14, label: 'Status'),
              ],
            ),
          ),
          Expanded(
            child: orders.isEmpty
                ? const _PoEmptyState(
                    message: 'No production orders match this search.',
                  )
                : ListView.separated(
                    itemCount: orders.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: context.shellBorderColor),
                    itemBuilder: (BuildContext context, int index) {
                      final ProductionOrderDetail order = orders[index];
                      final bool isSelected = selectedOrderId == order.id;

                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => onSelect(order),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? context.shellPanelMutedColor
                                  : Colors.transparent,
                              border: Border(
                                left: BorderSide(
                                  color: isSelected
                                      ? context.shellAccentColor
                                      : Colors.transparent,
                                  width: 3,
                                ),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 16,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Expanded(
                                    flex: 26,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          order.poNumber,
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
                                          order.customerReference
                                                      ?.trim()
                                                      .isNotEmpty ??
                                                  false
                                              ? 'Ref: ${order.customerReference}'
                                              : 'No customer reference',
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
                                          order.customerName,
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
                                          order.lines.isEmpty
                                              ? 'No lines'
                                              : order.lines
                                                    .take(2)
                                                    .map(
                                                      (
                                                        ProductionOrderLineDetail
                                                        line,
                                                      ) => line.productName,
                                                    )
                                                    .join(', '),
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
                                      order.priority,
                                      style: context.theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color:
                                                context.shellPrimaryTextColor,
                                          ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 10,
                                    child: Text(
                                      '${order.totalQuantity}',
                                      style: context.theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color:
                                                context.shellPrimaryTextColor,
                                          ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 12,
                                    child: Text(
                                      '${order.lines.length}',
                                      style: context.theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color:
                                                context.shellPrimaryTextColor,
                                          ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 12,
                                    child: Text(
                                      _formatShortDate(order.dueDate),
                                      style: context.theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color:
                                                context.shellPrimaryTextColor,
                                          ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 14,
                                    child: _StatusPill(label: order.status),
                                  ),
                                ],
                              ),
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

class _PoTableHeaderCell extends StatelessWidget {
  const _PoTableHeaderCell({required this.flex, required this.label});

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
          letterSpacing: 1.3,
        ),
      ),
    );
  }
}

class _PoDetailPanel extends StatelessWidget {
  const _PoDetailPanel({required this.order});

  final ProductionOrderDetail order;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _PoDetailCustomerReferenceRow(order: order),
        const SizedBox(height: 12),
        _PoDetailInfoRow(
          label: 'Notes',
          value: order.notes?.trim().isNotEmpty ?? false
              ? order.notes!
              : 'No notes added to this production order.',
        ),
        const SizedBox(height: 16),
        Text(
          'Order Lines',
          style: context.theme.textTheme.titleMedium?.copyWith(
            color: context.shellPrimaryTextColor,
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: context.shellCanvasColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.shellBorderColor),
            ),
            child: order.lines.isEmpty
                ? const _PoEmptyState(
                    message: 'This production order has no lines.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: order.lines.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (BuildContext context, int index) {
                      final ProductionOrderLineDetail line = order.lines[index];
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: context.shellPanelColor,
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
                                    'Line ${line.lineNumber} • ${line.productName}',
                                    style: context.theme.textTheme.bodyLarge
                                        ?.copyWith(
                                          color: context.shellPrimaryTextColor,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                                _StatusPill(
                                  label: line.stageStatus ?? 'pending',
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${line.productCode} / ${line.sku}',
                              style: context.theme.textTheme.bodyMedium
                                  ?.copyWith(
                                    color: context.shellMutedTextColor,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${line.color} / ${line.size} / ${line.unit}',
                              style: context.theme.textTheme.bodyMedium
                                  ?.copyWith(
                                    color: context.shellMutedTextColor,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                _MiniPill(
                                  label: 'Requested: ${line.requestedQuantity}',
                                ),
                                if (line.packedQuantity > 0 ||
                                    line.actualQuantity > 0 ||
                                    line.generatedItemCount > 0)
                                  _MiniPill(
                                    label:
                                        'Packed: ${line.packedQuantity > 0
                                            ? line.packedQuantity
                                            : line.actualQuantity > 0
                                            ? line.actualQuantity
                                            : line.generatedItemCount}',
                                  ),
                                _MiniPill(
                                  label:
                                      'Assigned: ${line.assignedStage ?? 'Not started'}',
                                ),
                              ],
                            ),
                            if (line.notes?.trim().isNotEmpty ??
                                false) ...<Widget>[
                              const SizedBox(height: 8),
                              Text(
                                line.notes!,
                                style: context.theme.textTheme.bodyMedium
                                    ?.copyWith(
                                      color: context.shellPrimaryTextColor,
                                    ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class _PoModalSubtitleRow extends StatelessWidget {
  const _PoModalSubtitleRow({required this.order});

  final ProductionOrderDetail order;

  @override
  Widget build(BuildContext context) {
    final TextStyle? textStyle = context.theme.textTheme.bodyMedium?.copyWith(
      color: context.shellMutedTextColor,
      fontWeight: FontWeight.w600,
    );

    Widget divider = Container(
      width: 1,
      height: 16,
      color: context.shellBorderColor,
      margin: const EdgeInsets.symmetric(horizontal: 10),
    );

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text('Due ${_formatLongDate(order.dueDate)}', style: textStyle),
        divider,
        Text('Priority ${order.priority}', style: textStyle),
        divider,
        Text('Status ${order.status}', style: textStyle),
      ],
    );
  }
}

class _PoDetailCustomerReferenceRow extends StatelessWidget {
  const _PoDetailCustomerReferenceRow({required this.order});

  final ProductionOrderDetail order;

  @override
  Widget build(BuildContext context) {
    final String reference = order.customerReference?.trim().isNotEmpty ?? false
        ? order.customerReference!
        : 'Not provided';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: _PoDetailInfoRow(label: 'Customer', value: order.customerName),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _PoDetailInfoRow(label: 'Reference', value: reference),
        ),
      ],
    );
  }
}

class _PoDetailInfoRow extends StatelessWidget {
  const _PoDetailInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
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
          const SizedBox(height: 4),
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

class _PoEmptyState extends StatelessWidget {
  const _PoEmptyState({required this.message});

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

class _InlineListState extends StatelessWidget {
  const _InlineListState({
    required this.title,
    required this.message,
    required this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            title,
            style: context.theme.textTheme.titleLarge?.copyWith(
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
          if (onAction != null) ...<Widget>[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ],
      ),
    );
  }
}

class _MiniPill extends StatelessWidget {
  const _MiniPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Text(
        label,
        style: context.theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: context.shellPrimaryTextColor,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.shellCanvasColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Text(
        label.replaceAll('_', ' ').toUpperCase(),
        style: context.theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: context.shellSoftTextColor,
        ),
      ),
    );
  }
}

String _formatShortDate(DateTime value) {
  return '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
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
