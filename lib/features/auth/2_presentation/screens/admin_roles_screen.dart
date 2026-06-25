import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:production_inventory_system/app/config/app_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/app/widgets/branded_loading_indicator.dart';
import 'package:production_inventory_system/core/rbac/admin_route_access_dto.dart';
import 'package:production_inventory_system/core/rbac/route_access_service.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/auth/1_domain/services/auth_post_login_service.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/app_menu_summary.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_role_assignment_summary.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_role_menu_access.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_role_summary.dart';

class AdminRolesScreenProvider extends StatelessWidget {
  const AdminRolesScreenProvider({this.roleId, super.key});

  final String? roleId;

  @override
  Widget build(BuildContext context) {
    return AdminRolesScreen(roleId: roleId);
  }
}

class AdminRolesScreen extends StatefulWidget {
  const AdminRolesScreen({this.roleId, super.key});

  final String? roleId;

  @override
  State<AdminRolesScreen> createState() => _AdminRolesScreenState();
}

class _AdminRolesScreenState extends State<AdminRolesScreen> {
  Future<List<WarehouseRoleSummary>>? _rolesFuture;
  String? _lastWarehouseId;
  late final TextEditingController _searchController;
  String _searchTerm = '';
  AdminRouteAccessDto _adminAccess = const AdminRouteAccessDto.none();

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppSessionController session = AppSessionScope.of(context);
    final String? warehouseId = session.selectedWarehouse?.id;

    if (warehouseId != null && warehouseId != _lastWarehouseId) {
      _lastWarehouseId = warehouseId;
      _rolesFuture = getIt<AuthPostLoginService>().fetchWarehouseRoles(
        warehouseId: warehouseId,
      );
      _loadAdminAccess(warehouseId: warehouseId);
    }
  }

  Future<void> _loadAdminAccess({required String warehouseId}) async {
    final AdminRouteAccessDto access = await getIt<RouteAccessService>()
        .getRouteAccess(
          routeLocation: AppRoutePaths.authRoles,
          warehouseId: warehouseId,
          requiredActionPermissionKey: 'admin.roles.manage',
        );
    if (!mounted) {
      return;
    }
    setState(() {
      _adminAccess = access;
    });
  }

  Future<void> _refreshRoles(String warehouseId) async {
    setState(() {
      _lastWarehouseId = warehouseId;
      _rolesFuture = getIt<AuthPostLoginService>().fetchWarehouseRoles(
        warehouseId: warehouseId,
      );
    });
  }

  Future<void> _showCreateRoleSheet(String warehouseId) async {
    final bool? created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return _CreateWarehouseRoleSheet(warehouseId: warehouseId);
      },
    );

    if (created == true) {
      await _refreshRoles(warehouseId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final session = AppSessionScope.of(context);
    final selectedWarehouse = session.selectedWarehouse;

    if (selectedWarehouse == null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: context.shellPanelColor,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: context.shellBorderColor),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 42,
                  color: context.shellMutedTextColor,
                ),
                const SizedBox(height: 16),
                Text(
                  'Select a warehouse first',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Roles are warehouse-specific. Choose a warehouse before managing roles.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: () {
                    context.go(AppRoutePaths.authWarehouseSelection);
                  },
                  icon: const Icon(Icons.warehouse_rounded),
                  label: const Text('Open Warehouse Picker'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (widget.roleId != null) {
      return _WarehouseRoleDetailsScreen(
        roleId: widget.roleId!,
        warehouseId: selectedWarehouse.id,
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Warehouse Roles',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: context.shellPrimaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Existing roles for ${selectedWarehouse.name}',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _adminAccess.canCreate
                    ? () => _showCreateRoleSheet(selectedWarehouse.id)
                    : null,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Create Role'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _searchController,
            onChanged: (String value) {
              setState(() {
                _searchTerm = value.trim().toLowerCase();
              });
            },
            decoration: const InputDecoration(
              hintText: 'Search roles by name, key, or description',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 20),
          FutureBuilder<List<WarehouseRoleSummary>>(
            future: _rolesFuture,
            builder:
                (
                  BuildContext context,
                  AsyncSnapshot<List<WarehouseRoleSummary>> snapshot,
                ) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(32),
                      child: BrandedLoadingIndicator(label: 'Loading roles...'),
                    );
                  }

                  if (snapshot.hasError) {
                    return Text(
                      snapshot.error.toString(),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    );
                  }

                  final List<WarehouseRoleSummary> roles =
                      snapshot.data ?? <WarehouseRoleSummary>[];
                  final List<WarehouseRoleSummary> filteredRoles = roles.where((
                    WarehouseRoleSummary role,
                  ) {
                    if (_searchTerm.isEmpty) {
                      return true;
                    }

                    final String haystack =
                        '${role.name} ${role.roleKey} ${role.description ?? ''}'
                            .toLowerCase();
                    return haystack.contains(_searchTerm);
                  }).toList();

                  if (roles.isEmpty) {
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: context.shellPanelColor,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: context.shellBorderColor),
                      ),
                      child: Column(
                        children: <Widget>[
                          Icon(
                            Icons.manage_accounts_outlined,
                            size: 40,
                            color: context.shellMutedTextColor,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'No roles yet',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: context.shellPrimaryTextColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Create the first role for this warehouse to start assigning permissions.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellMutedTextColor,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  if (filteredRoles.isEmpty) {
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: context.shellPanelColor,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: context.shellBorderColor),
                      ),
                      child: Text(
                        'No roles matched your search.',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: context.shellMutedTextColor,
                        ),
                      ),
                    );
                  }

                  return LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints constraints) {
                      final bool useTable = constraints.maxWidth >= 860;

                      if (!useTable) {
                        return Column(
                          children: filteredRoles
                              .map(
                                (WarehouseRoleSummary role) => Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _RoleListTileCard(role: role),
                                ),
                              )
                              .toList(),
                        );
                      }

                      final double descriptionWidth =
                          (constraints.maxWidth * 0.38)
                              .clamp(220, 460)
                              .toDouble();

                      return Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: context.shellPanelColor,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: context.shellBorderColor),
                        ),
                        child: DataTable(
                          columnSpacing: 24,
                          horizontalMargin: 20,
                          columns: <DataColumn>[
                            const DataColumn(label: Text('Role Key')),
                            const DataColumn(label: Text('Name')),
                            DataColumn(
                              label: SizedBox(
                                width: descriptionWidth,
                                child: const Text('Description'),
                              ),
                            ),
                            const DataColumn(label: Text('Status')),
                          ],
                          rows: filteredRoles.map((WarehouseRoleSummary role) {
                            return DataRow(
                              onSelectChanged: (_) {
                                context.go(
                                  '${AppRoutePaths.authRoles}?roleId=${role.id}',
                                );
                              },
                              cells: <DataCell>[
                                DataCell(Text(role.roleKey)),
                                DataCell(Text(role.name)),
                                DataCell(
                                  SizedBox(
                                    width: descriptionWidth,
                                    child: Text(
                                      role.description?.trim().isNotEmpty ??
                                              false
                                          ? role.description!
                                          : 'No description',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(role.isActive ? 'Active' : 'Inactive'),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      );
                    },
                  );
                },
          ),
        ],
      ),
    );
  }
}

class _RoleListTileCard extends StatelessWidget {
  const _RoleListTileCard({required this.role});

  final WarehouseRoleSummary role;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () {
        context.go('${AppRoutePaths.authRoles}?roleId=${role.id}');
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: context.shellPanelColor,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: context.shellBorderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    role.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: context.shellPanelMutedColor,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: context.shellBorderColor),
                  ),
                  child: Text(
                    role.roleKey,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              role.description?.trim().isNotEmpty ?? false
                  ? role.description!
                  : 'No description',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              role.isActive ? 'Active' : 'Inactive',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WarehouseRoleDetailsScreen extends StatefulWidget {
  const _WarehouseRoleDetailsScreen({
    required this.roleId,
    required this.warehouseId,
  });

  final String roleId;
  final String warehouseId;

  @override
  State<_WarehouseRoleDetailsScreen> createState() =>
      _WarehouseRoleDetailsScreenState();
}

class _WarehouseRoleDetailsScreenState
    extends State<_WarehouseRoleDetailsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final TextEditingController _menuSearchController;
  late final ScrollController _menusVerticalScrollController;
  late final ScrollController _menusHorizontalScrollController;
  late Future<WarehouseRoleSummary> _roleFuture;
  late Future<List<WarehouseRoleAssignmentSummary>> _assignmentsFuture;
  late Future<List<AppMenuSummary>> _menusFuture;
  late Future<List<WarehouseRoleMenuAccess>> _menuAccessFuture;
  late Future<List<dynamic>> _menusTabFuture;
  String _menuSearchTerm = '';
  String _selectedMenuModule = 'All';
  _MenuAccessFilter _menuAccessFilter = _MenuAccessFilter.all;
  AdminRouteAccessDto _adminAccess = const AdminRouteAccessDto.none();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _menuSearchController = TextEditingController();
    _menusVerticalScrollController = ScrollController();
    _menusHorizontalScrollController = ScrollController();
    _roleFuture = getIt<AuthPostLoginService>().fetchWarehouseRoleById(
      roleId: widget.roleId,
    );
    _assignmentsFuture = getIt<AuthPostLoginService>()
        .fetchWarehouseRoleAssignments(roleId: widget.roleId);
    _menusFuture = getIt<AuthPostLoginService>().fetchAppMenus();
    _menuAccessFuture = getIt<AuthPostLoginService>()
        .fetchWarehouseRoleMenuAccess(roleId: widget.roleId);
    _menusTabFuture = _buildMenusTabFuture();
    _loadAdminAccess();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _menuSearchController.dispose();
    _menusVerticalScrollController.dispose();
    _menusHorizontalScrollController.dispose();
    super.dispose();
  }

  void _showAddUserPlaceholder() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Add user flow will be wired here next.')),
    );
  }

  Future<void> _refreshMenuAccess() async {
    setState(() {
      _menuAccessFuture = getIt<AuthPostLoginService>()
          .fetchWarehouseRoleMenuAccess(roleId: widget.roleId);
      _menusTabFuture = _buildMenusTabFuture();
    });
  }

  Future<List<dynamic>> _buildMenusTabFuture() {
    return Future.wait<dynamic>(<Future<dynamic>>[
      _menusFuture,
      _menuAccessFuture,
    ]);
  }

  Future<void> _loadAdminAccess() async {
    final AdminRouteAccessDto access = await getIt<RouteAccessService>()
        .getRouteAccess(
          routeLocation: AppRoutePaths.authRoles,
          warehouseId: widget.warehouseId,
          requiredActionPermissionKey: 'admin.roles.manage',
        );
    if (!mounted) {
      return;
    }
    setState(() {
      _adminAccess = access;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return FutureBuilder<WarehouseRoleSummary>(
      future: _roleFuture,
      builder: (BuildContext context, AsyncSnapshot<WarehouseRoleSummary> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const BrandedLoadingIndicator(
            label: 'Loading role details...',
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              snapshot.error.toString(),
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          );
        }

        final WarehouseRoleSummary role = snapshot.data!;

        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  IconButton.outlined(
                    onPressed: () => context.go(AppRoutePaths.authRoles),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          role.name,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: context.shellPrimaryTextColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          role.description?.trim().isNotEmpty ?? false
                              ? role.description!
                              : 'No description provided for this role.',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: context.shellMutedTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              AnimatedBuilder(
                animation: _tabController,
                builder: (BuildContext context, Widget? child) {
                  return Row(
                    children: <Widget>[
                      _RoleDetailTabButton(
                        label: 'Users',
                        isSelected: _tabController.index == 0,
                        onTap: () => _tabController.animateTo(0),
                      ),
                      const SizedBox(width: 12),
                      _RoleDetailTabButton(
                        label: 'Actions',
                        isSelected: _tabController.index == 1,
                        onTap: () => _tabController.animateTo(1),
                      ),
                      const SizedBox(width: 12),
                      _RoleDetailTabButton(
                        label: 'Menus',
                        isSelected: _tabController.index == 2,
                        onTap: () => _tabController.animateTo(2),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: <Widget>[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                'Assigned Users',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: context.shellPrimaryTextColor,
                                ),
                              ),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: _adminAccess.canUpdate
                                  ? _showAddUserPlaceholder
                                  : null,
                              icon: const Icon(Icons.person_add_alt_1_rounded),
                              label: const Text('Add User'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Expanded(
                          child: FutureBuilder<List<WarehouseRoleAssignmentSummary>>(
                            future: _assignmentsFuture,
                            builder:
                                (
                                  BuildContext context,
                                  AsyncSnapshot<
                                    List<WarehouseRoleAssignmentSummary>
                                  >
                                  assignmentSnapshot,
                                ) {
                                  if (assignmentSnapshot.connectionState ==
                                      ConnectionState.waiting) {
                                    return const BrandedLoadingIndicator(
                                      label: 'Loading assigned users...',
                                    );
                                  }

                                  if (assignmentSnapshot.hasError) {
                                    return Text(
                                      assignmentSnapshot.error.toString(),
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(
                                            color: theme.colorScheme.error,
                                          ),
                                    );
                                  }

                                  final List<WarehouseRoleAssignmentSummary>
                                  assignments =
                                      assignmentSnapshot.data ??
                                      <WarehouseRoleAssignmentSummary>[];

                                  if (assignments.isEmpty) {
                                    return Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(24),
                                      decoration: BoxDecoration(
                                        color: context.shellPanelColor,
                                        borderRadius: BorderRadius.circular(24),
                                        border: Border.all(
                                          color: context.shellBorderColor,
                                        ),
                                      ),
                                      child: Text(
                                        'No assigned users are visible for this role yet.',
                                        style: theme.textTheme.bodyLarge
                                            ?.copyWith(
                                              color:
                                                  context.shellMutedTextColor,
                                            ),
                                      ),
                                    );
                                  }

                                  return ListView.separated(
                                    itemCount: assignments.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 12),
                                    itemBuilder:
                                        (BuildContext context, int index) {
                                          final WarehouseRoleAssignmentSummary
                                          assignment = assignments[index];
                                          return ListTile(
                                            tileColor: context.shellPanelColor,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              side: BorderSide(
                                                color: context.shellBorderColor,
                                              ),
                                            ),
                                            title: Text(assignment.displayName),
                                            subtitle: Text(
                                              assignment.isActive
                                                  ? 'Active assignment'
                                                  : 'Inactive assignment',
                                            ),
                                            leading: const Icon(
                                              Icons.person_outline_rounded,
                                            ),
                                          );
                                        },
                                  );
                                },
                          ),
                        ),
                      ],
                    ),
                    ListView(
                      children: <Widget>[
                        _ActionTile(
                          title: 'Assign Users',
                          description:
                              'Attach warehouse members to this role next.',
                          icon: Icons.group_add_rounded,
                        ),
                        const SizedBox(height: 12),
                        _ActionTile(
                          title: 'Edit Role Settings',
                          description:
                              'Refine role name, description, and permission intent.',
                          icon: Icons.tune_rounded,
                        ),
                        const SizedBox(height: 12),
                        _ActionTile(
                          title: 'Deactivate Role',
                          description:
                              'Disable the role when it should no longer be used.',
                          icon: Icons.block_rounded,
                        ),
                      ],
                    ),
                    Column(
                      children: <Widget>[
                        Expanded(
                          child: FutureBuilder<List<dynamic>>(
                            future: _menusTabFuture,
                            builder:
                                (
                                  BuildContext context,
                                  AsyncSnapshot<List<dynamic>> menuSnapshot,
                                ) {
                                  if (menuSnapshot.connectionState ==
                                      ConnectionState.waiting) {
                                    return const BrandedLoadingIndicator(
                                      label: 'Loading menu access...',
                                    );
                                  }

                                  if (menuSnapshot.hasError) {
                                    return Text(
                                      menuSnapshot.error.toString(),
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(
                                            color: theme.colorScheme.error,
                                          ),
                                    );
                                  }

                                  final List<AppMenuSummary> appMenus =
                                      (menuSnapshot.data?[0]
                                          as List<AppMenuSummary>?) ??
                                      <AppMenuSummary>[];
                                  final List<WarehouseRoleMenuAccess>
                                  accessRows =
                                      (menuSnapshot.data?[1]
                                          as List<WarehouseRoleMenuAccess>?) ??
                                      <WarehouseRoleMenuAccess>[];

                                  final Map<String, bool>
                                  menuAccessByRoute = <String, bool>{
                                    for (final WarehouseRoleMenuAccess access
                                        in accessRows)
                                      access.routeLocation: access.canAccess,
                                  };
                                  final List<_MenuAccessRowData> menuRows =
                                      appMenus
                                          .map(
                                            (AppMenuSummary menu) =>
                                                _MenuAccessRowData(
                                                  moduleLabel: menu.moduleLabel,
                                                  menuLabel: menu.menuLabel,
                                                  description: menu.description,
                                                  routeLocation:
                                                      menu.routeLocation,
                                                  canAccess:
                                                      menuAccessByRoute[menu
                                                          .routeLocation] ??
                                                      false,
                                                ),
                                          )
                                          .toList();
                                  final List<String> availableModules =
                                      <String>[
                                        'All',
                                        ...menuRows
                                            .map(
                                              (_MenuAccessRowData row) =>
                                                  row.moduleLabel,
                                            )
                                            .toSet()
                                            .toList()
                                          ..sort(),
                                      ];
                                  final String normalizedSearch =
                                      _menuSearchTerm.trim().toLowerCase();
                                  final List<_MenuAccessRowData>
                                  filteredMenuRows = menuRows.where((
                                    _MenuAccessRowData row,
                                  ) {
                                    final bool matchesSearch =
                                        normalizedSearch.isEmpty ||
                                        row.moduleLabel.toLowerCase().contains(
                                          normalizedSearch,
                                        ) ||
                                        row.menuLabel.toLowerCase().contains(
                                          normalizedSearch,
                                        ) ||
                                        row.description.toLowerCase().contains(
                                          normalizedSearch,
                                        );
                                    final bool matchesModule =
                                        _selectedMenuModule == 'All' ||
                                        row.moduleLabel == _selectedMenuModule;
                                    final bool matchesAccess =
                                        switch (_menuAccessFilter) {
                                          _MenuAccessFilter.all => true,
                                          _MenuAccessFilter.enabled =>
                                            row.canAccess,
                                          _MenuAccessFilter.disabled =>
                                            !row.canAccess,
                                        };

                                    return matchesSearch &&
                                        matchesModule &&
                                        matchesAccess;
                                  }).toList();

                                  if (menuRows.isEmpty) {
                                    return Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(24),
                                      decoration: BoxDecoration(
                                        color: context.shellPanelColor,
                                        borderRadius: BorderRadius.circular(24),
                                        border: Border.all(
                                          color: context.shellBorderColor,
                                        ),
                                      ),
                                      child: Text(
                                        'No app menus have been seeded yet.',
                                        style: theme.textTheme.bodyLarge
                                            ?.copyWith(
                                              color:
                                                  context.shellMutedTextColor,
                                            ),
                                      ),
                                    );
                                  }

                                  return Column(
                                    children: <Widget>[
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(16),
                                        margin: const EdgeInsets.only(
                                          bottom: 16,
                                        ),
                                        decoration: BoxDecoration(
                                          color: context.shellPanelColor,
                                          borderRadius: BorderRadius.circular(
                                            24,
                                          ),
                                          border: Border.all(
                                            color: context.shellBorderColor,
                                          ),
                                        ),
                                        child: Wrap(
                                          spacing: 12,
                                          runSpacing: 12,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: <Widget>[
                                            SizedBox(
                                              width: 320,
                                              child: TextField(
                                                controller:
                                                    _menuSearchController,
                                                onChanged: (String value) {
                                                  setState(() {
                                                    _menuSearchTerm = value;
                                                  });
                                                },
                                                decoration: InputDecoration(
                                                  hintText:
                                                      'Search module, menu, or description',
                                                  prefixIcon: const Icon(
                                                    Icons.search_rounded,
                                                  ),
                                                  suffixIcon:
                                                      _menuSearchTerm.isEmpty
                                                      ? null
                                                      : IconButton(
                                                          onPressed: () {
                                                            _menuSearchController
                                                                .clear();
                                                            setState(() {
                                                              _menuSearchTerm =
                                                                  '';
                                                            });
                                                          },
                                                          icon: const Icon(
                                                            Icons.close_rounded,
                                                          ),
                                                        ),
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 200,
                                              child:
                                                  DropdownButtonFormField<
                                                    String
                                                  >(
                                                    initialValue:
                                                        _selectedMenuModule,
                                                    decoration:
                                                        const InputDecoration(
                                                          labelText: 'Module',
                                                        ),
                                                    items: availableModules.map(
                                                      (String module) {
                                                        return DropdownMenuItem<
                                                          String
                                                        >(
                                                          value: module,
                                                          child: Text(module),
                                                        );
                                                      },
                                                    ).toList(),
                                                    onChanged: (String? value) {
                                                      if (value == null) {
                                                        return;
                                                      }
                                                      setState(() {
                                                        _selectedMenuModule =
                                                            value;
                                                      });
                                                    },
                                                  ),
                                            ),
                                            SegmentedButton<_MenuAccessFilter>(
                                              segments:
                                                  const <
                                                    ButtonSegment<
                                                      _MenuAccessFilter
                                                    >
                                                  >[
                                                    ButtonSegment<
                                                      _MenuAccessFilter
                                                    >(
                                                      value:
                                                          _MenuAccessFilter.all,
                                                      label: Text('All'),
                                                    ),
                                                    ButtonSegment<
                                                      _MenuAccessFilter
                                                    >(
                                                      value: _MenuAccessFilter
                                                          .enabled,
                                                      label: Text('Enabled'),
                                                    ),
                                                    ButtonSegment<
                                                      _MenuAccessFilter
                                                    >(
                                                      value: _MenuAccessFilter
                                                          .disabled,
                                                      label: Text('Disabled'),
                                                    ),
                                                  ],
                                              selected: <_MenuAccessFilter>{
                                                _menuAccessFilter,
                                              },
                                              onSelectionChanged:
                                                  (
                                                    Set<_MenuAccessFilter>
                                                    value,
                                                  ) {
                                                    setState(() {
                                                      _menuAccessFilter =
                                                          value.first;
                                                    });
                                                  },
                                            ),
                                            OutlinedButton.icon(
                                              onPressed:
                                                  _menuSearchTerm.isEmpty &&
                                                      _selectedMenuModule ==
                                                          'All' &&
                                                      _menuAccessFilter ==
                                                          _MenuAccessFilter.all
                                                  ? null
                                                  : () {
                                                      _menuSearchController
                                                          .clear();
                                                      setState(() {
                                                        _menuSearchTerm = '';
                                                        _selectedMenuModule =
                                                            'All';
                                                        _menuAccessFilter =
                                                            _MenuAccessFilter
                                                                .all;
                                                      });
                                                    },
                                              icon: const Icon(
                                                Icons.filter_alt_off_rounded,
                                              ),
                                              label: const Text('Clear'),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (filteredMenuRows.isEmpty)
                                        Expanded(
                                          child: Container(
                                            width: double.infinity,
                                            padding: const EdgeInsets.all(24),
                                            decoration: BoxDecoration(
                                              color: context.shellPanelColor,
                                              borderRadius:
                                                  BorderRadius.circular(24),
                                              border: Border.all(
                                                color: context.shellBorderColor,
                                              ),
                                            ),
                                            child: Text(
                                              'No menus match the current search and filters.',
                                              style: theme.textTheme.bodyLarge
                                                  ?.copyWith(
                                                    color: context
                                                        .shellMutedTextColor,
                                                  ),
                                            ),
                                          ),
                                        )
                                      else
                                        Expanded(
                                          child: LayoutBuilder(
                                            builder:
                                                (
                                                  BuildContext context,
                                                  BoxConstraints constraints,
                                                ) {
                                                  final bool useTable =
                                                      constraints.maxWidth >=
                                                      860;

                                                  if (!useTable) {
                                                    return ListView.separated(
                                                      itemCount:
                                                          filteredMenuRows
                                                              .length,
                                                      separatorBuilder:
                                                          (_, _) =>
                                                              const SizedBox(
                                                                height: 12,
                                                              ),
                                                      itemBuilder:
                                                          (
                                                            BuildContext
                                                            context,
                                                            int index,
                                                          ) {
                                                            final _MenuAccessRowData
                                                            row =
                                                                filteredMenuRows[index];
                                                            return Container(
                                                              padding:
                                                                  const EdgeInsets.all(
                                                                    18,
                                                                  ),
                                                              decoration: BoxDecoration(
                                                                color: context
                                                                    .shellPanelColor,
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      22,
                                                                    ),
                                                                border: Border.all(
                                                                  color: context
                                                                      .shellBorderColor,
                                                                ),
                                                              ),
                                                              child: Row(
                                                                children: <Widget>[
                                                                  Expanded(
                                                                    child: Column(
                                                                      crossAxisAlignment:
                                                                          CrossAxisAlignment
                                                                              .start,
                                                                      children: <Widget>[
                                                                        Text(
                                                                          row.menuLabel,
                                                                          style: theme
                                                                              .textTheme
                                                                              .titleMedium
                                                                              ?.copyWith(
                                                                                color: context.shellPrimaryTextColor,
                                                                              ),
                                                                        ),
                                                                        const SizedBox(
                                                                          height:
                                                                              6,
                                                                        ),
                                                                        Text(
                                                                          '${row.moduleLabel} • ${row.description}',
                                                                          style: theme
                                                                              .textTheme
                                                                              .bodyMedium
                                                                              ?.copyWith(
                                                                                color: context.shellMutedTextColor,
                                                                              ),
                                                                        ),
                                                                      ],
                                                                    ),
                                                                  ),
                                                                  Switch(
                                                                    value: row
                                                                        .canAccess,
                                                                    onChanged:
                                                                        _adminAccess
                                                                            .canUpdate
                                                                        ? (
                                                                            bool
                                                                            value,
                                                                          ) async {
                                                                            await getIt<
                                                                                  AuthPostLoginService
                                                                                >()
                                                                                .setWarehouseRoleMenuAccess(
                                                                                  roleId: widget.roleId,
                                                                                  routeLocation: row.routeLocation,
                                                                                  canAccess: value,
                                                                                );
                                                                            await _refreshMenuAccess();
                                                                          }
                                                                        : null,
                                                                  ),
                                                                ],
                                                              ),
                                                            );
                                                          },
                                                    );
                                                  }

                                                  const double
                                                  horizontalMargin = 20;
                                                  const double columnSpacing =
                                                      24;
                                                  const double
                                                  moduleColumnWidth = 140;
                                                  const double menuColumnWidth =
                                                      180;
                                                  const double
                                                  accessColumnWidth = 120;
                                                  final double
                                                  descriptionColumnWidth =
                                                      constraints.maxWidth -
                                                              (horizontalMargin *
                                                                  2) -
                                                              (columnSpacing *
                                                                  3) -
                                                              moduleColumnWidth -
                                                              menuColumnWidth -
                                                              accessColumnWidth >
                                                          280
                                                      ? constraints.maxWidth -
                                                            (horizontalMargin *
                                                                2) -
                                                            (columnSpacing *
                                                                3) -
                                                            moduleColumnWidth -
                                                            menuColumnWidth -
                                                            accessColumnWidth
                                                      : 280;

                                                  return Container(
                                                    height: double.infinity,
                                                    width: double.infinity,
                                                    decoration: BoxDecoration(
                                                      color: context
                                                          .shellPanelColor,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            24,
                                                          ),
                                                      border: Border.all(
                                                        color: context
                                                            .shellBorderColor,
                                                      ),
                                                    ),
                                                    child: Scrollbar(
                                                      controller:
                                                          _menusVerticalScrollController,
                                                      thumbVisibility: true,
                                                      child: SingleChildScrollView(
                                                        controller:
                                                            _menusVerticalScrollController,
                                                        primary: false,
                                                        child: SingleChildScrollView(
                                                          controller:
                                                              _menusHorizontalScrollController,
                                                          scrollDirection:
                                                              Axis.horizontal,
                                                          primary: false,
                                                          child: SizedBox(
                                                            width: constraints
                                                                .maxWidth,
                                                            child: DataTable(
                                                              columnSpacing:
                                                                  columnSpacing,
                                                              horizontalMargin:
                                                                  horizontalMargin,
                                                              columns: <DataColumn>[
                                                                DataColumn(
                                                                  label: SizedBox(
                                                                    width:
                                                                        moduleColumnWidth,
                                                                    child: const Text(
                                                                      'Module',
                                                                    ),
                                                                  ),
                                                                ),
                                                                DataColumn(
                                                                  label: SizedBox(
                                                                    width:
                                                                        menuColumnWidth,
                                                                    child:
                                                                        const Text(
                                                                          'Menu',
                                                                        ),
                                                                  ),
                                                                ),
                                                                DataColumn(
                                                                  label: SizedBox(
                                                                    width:
                                                                        descriptionColumnWidth,
                                                                    child: const Text(
                                                                      'Description',
                                                                    ),
                                                                  ),
                                                                ),
                                                                DataColumn(
                                                                  label: SizedBox(
                                                                    width:
                                                                        accessColumnWidth,
                                                                    child: const Text(
                                                                      'Access',
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                              rows: filteredMenuRows.map((
                                                                _MenuAccessRowData
                                                                row,
                                                              ) {
                                                                return DataRow(
                                                                  cells: <DataCell>[
                                                                    DataCell(
                                                                      SizedBox(
                                                                        width:
                                                                            moduleColumnWidth,
                                                                        child: Text(
                                                                          row.moduleLabel,
                                                                          maxLines:
                                                                              1,
                                                                          overflow:
                                                                              TextOverflow.ellipsis,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                    DataCell(
                                                                      SizedBox(
                                                                        width:
                                                                            menuColumnWidth,
                                                                        child: Text(
                                                                          row.menuLabel,
                                                                          maxLines:
                                                                              1,
                                                                          overflow:
                                                                              TextOverflow.ellipsis,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                    DataCell(
                                                                      SizedBox(
                                                                        width:
                                                                            descriptionColumnWidth,
                                                                        child: Text(
                                                                          row.description,
                                                                          maxLines:
                                                                              2,
                                                                          overflow:
                                                                              TextOverflow.ellipsis,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                    DataCell(
                                                                      SizedBox(
                                                                        width:
                                                                            accessColumnWidth,
                                                                        child: Align(
                                                                          alignment:
                                                                              Alignment.centerLeft,
                                                                          child: Switch(
                                                                            value:
                                                                                row.canAccess,
                                                                            onChanged:
                                                                                _adminAccess.canUpdate
                                                                                ? (
                                                                                    bool value,
                                                                                  ) async {
                                                                                    await getIt<
                                                                                          AuthPostLoginService
                                                                                        >()
                                                                                        .setWarehouseRoleMenuAccess(
                                                                                          roleId: widget.roleId,
                                                                                          routeLocation: row.routeLocation,
                                                                                          canAccess: value,
                                                                                        );
                                                                                    await _refreshMenuAccess();
                                                                                  }
                                                                                : null,
                                                                          ),
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ],
                                                                );
                                                              }).toList(),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                },
                                          ),
                                        ),
                                    ],
                                  );
                                },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

enum _MenuAccessFilter { all, enabled, disabled }

class _MenuAccessRowData {
  const _MenuAccessRowData({
    required this.moduleLabel,
    required this.menuLabel,
    required this.description,
    required this.routeLocation,
    required this.canAccess,
  });

  final String moduleLabel;
  final String menuLabel;
  final String description;
  final String routeLocation;
  final bool canAccess;
}

class _RoleDetailTabButton extends StatelessWidget {
  const _RoleDetailTabButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final Color selectedBackground = context.shellAccentColor;
    final Color selectedForeground = context.isDarkMode
        ? Colors.black
        : Colors.white;

    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        backgroundColor: isSelected
            ? selectedBackground
            : context.shellPanelColor,
        foregroundColor: isSelected
            ? selectedForeground
            : context.shellPrimaryTextColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isSelected ? selectedBackground : context.shellBorderColor,
          ),
        ),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelLarge?.copyWith(
          color: isSelected
              ? selectedForeground
              : context.shellPrimaryTextColor,
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.title,
    required this.description,
    required this.icon,
  });

  final String title;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, color: context.shellPrimaryTextColor),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: context.shellMutedTextColor,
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

class _CreateWarehouseRoleSheet extends StatefulWidget {
  const _CreateWarehouseRoleSheet({required this.warehouseId});

  final String warehouseId;

  @override
  State<_CreateWarehouseRoleSheet> createState() =>
      _CreateWarehouseRoleSheetState();
}

class _CreateWarehouseRoleSheetState extends State<_CreateWarehouseRoleSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  bool _isSaving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _descriptionController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _createRole() async {
    final String name = _nameController.text.trim();
    final String description = _descriptionController.text.trim();

    if (name.isEmpty) {
      setState(() {
        _errorText = 'Role name is required.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    try {
      await getIt<AuthPostLoginService>().createWarehouseRole(
        warehouseId: widget.warehouseId,
        name: name,
        description: description.isEmpty ? null : description,
      );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorText = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final EdgeInsets insets = MediaQuery.viewInsetsOf(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + insets.bottom),
      child: Material(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Create Role',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Add a warehouse role for the currently selected warehouse.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: context.shellMutedTextColor,
                ),
              ),
              const SizedBox(height: 20),
              _RoleField(
                controller: _nameController,
                label: 'Role Name',
                hintText: 'Example: Picker Supervisor',
              ),
              const SizedBox(height: 16),
              _RoleField(
                controller: _descriptionController,
                label: 'Description',
                hintText: 'Optional role description',
                maxLines: 3,
                onSubmitted: (_) => _createRole(),
              ),
              if (_errorText != null) ...<Widget>[
                const SizedBox(height: 16),
                Text(
                  _errorText!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _createRole,
                  child: Text(_isSaving ? 'Creating...' : 'Create Role'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleField extends StatelessWidget {
  const _RoleField({
    required this.controller,
    required this.label,
    required this.hintText,
    this.maxLines = 1,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String hintText;
  final int maxLines;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: context.shellPrimaryTextColor,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          maxLines: maxLines,
          onSubmitted: onSubmitted,
          decoration: InputDecoration(hintText: hintText),
        ),
      ],
    );
  }
}
