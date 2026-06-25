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
import 'package:production_inventory_system/features/warehouse/0_data/models/invitable_user_summary.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_role_summary.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_user_summary.dart';

class AdminUsersScreenProvider extends StatelessWidget {
  const AdminUsersScreenProvider({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminUsersScreen();
  }
}

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  Future<List<WarehouseUserSummary>>? _usersFuture;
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
      _usersFuture = getIt<AuthPostLoginService>().fetchWarehouseUsers(
        warehouseId: warehouseId,
      );
      _loadAdminAccess(warehouseId: warehouseId);
    }
  }

  Future<void> _loadAdminAccess({required String warehouseId}) async {
    final AdminRouteAccessDto access = await getIt<RouteAccessService>()
        .getRouteAccess(
          routeLocation: AppRoutePaths.authLogin,
          warehouseId: warehouseId,
          requiredActionPermissionKey: 'admin.users.assign_roles',
        );
    if (!mounted) {
      return;
    }
    setState(() {
      _adminAccess = access;
    });
  }

  Future<void> _showInviteDialog() async {
    final selectedWarehouse = AppSessionScope.of(context).selectedWarehouse;
    if (selectedWarehouse == null) {
      return;
    }
    if (!_adminAccess.canCreate) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You do not have permission to invite users.'),
        ),
      );
      return;
    }

    debugPrint(
      'Opening invite dialog for warehouseId=${selectedWarehouse.id} warehouseName=${selectedWarehouse.name}',
    );

    final bool? invited = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return _InviteWarehouseUserDialog(
          warehouseId: selectedWarehouse.id,
          canSendInvite: _adminAccess.canCreate,
        );
      },
    );

    if (invited == true && mounted) {
      setState(() {
        _usersFuture = getIt<AuthPostLoginService>().fetchWarehouseUsers(
          warehouseId: selectedWarehouse.id,
        );
      });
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
                  Icons.group_outlined,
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
                  'Users are tracked per warehouse. Choose a warehouse before opening this page.',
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
                      'Warehouse Users',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: context.shellPrimaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Members with warehouse roles in ${selectedWarehouse.name} plus system admins',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _adminAccess.canCreate ? _showInviteDialog : null,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Invite User'),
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
              hintText: 'Search users by name, email, source, or role',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 20),
          FutureBuilder<List<WarehouseUserSummary>>(
            future: _usersFuture,
            builder:
                (
                  BuildContext context,
                  AsyncSnapshot<List<WarehouseUserSummary>> snapshot,
                ) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(32),
                      child: BrandedLoadingIndicator(label: 'Loading users...'),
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

                  final List<WarehouseUserSummary> users =
                      snapshot.data ?? <WarehouseUserSummary>[];
                  final List<WarehouseUserSummary> filteredUsers = users.where((
                    WarehouseUserSummary user,
                  ) {
                    if (_searchTerm.isEmpty) {
                      return true;
                    }

                    final String haystack =
                        '${user.displayName} ${user.email} ${user.status} ${user.rolesLabel} ${user.roleSourcesLabel} ${user.warehouseRoleIdsLabel}'
                            .toLowerCase();
                    return haystack.contains(_searchTerm);
                  }).toList();

                  if (users.isEmpty) {
                    return _WarehouseUsersEmptyState(
                      onInviteUser: _showInviteDialog,
                    );
                  }

                  if (filteredUsers.isEmpty) {
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: context.shellPanelColor,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: context.shellBorderColor),
                      ),
                      child: Text(
                        'No users matched your search.',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: context.shellMutedTextColor,
                        ),
                      ),
                    );
                  }

                  return LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                          final bool useTable = constraints.maxWidth >= 860;

                          if (!useTable) {
                            return Column(
                              children: filteredUsers
                                  .map(
                                    (WarehouseUserSummary user) => Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: _WarehouseUserCard(user: user),
                                    ),
                                  )
                                  .toList(),
                            );
                          }

                          final double rolesWidth =
                              (constraints.maxWidth * 0.22)
                                  .clamp(160, 260)
                                  .toDouble();

                          return Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: context.shellPanelColor,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: context.shellBorderColor,
                              ),
                            ),
                            child: DataTable(
                              columnSpacing: 24,
                              horizontalMargin: 20,
                              columns: <DataColumn>[
                                const DataColumn(label: Text('Name')),
                                const DataColumn(label: Text('Email')),
                                const DataColumn(label: Text('Status')),
                                const DataColumn(label: Text('Source')),
                                DataColumn(
                                  label: SizedBox(
                                    width: rolesWidth,
                                    child: const Text('Roles'),
                                  ),
                                ),
                                DataColumn(
                                  label: SizedBox(
                                    width: rolesWidth,
                                    child: const Text('Warehouse Role IDs'),
                                  ),
                                ),
                                const DataColumn(label: Text('Joined')),
                              ],
                              rows: filteredUsers.map((
                                WarehouseUserSummary user,
                              ) {
                                return DataRow(
                                  cells: <DataCell>[
                                    DataCell(Text(user.displayName)),
                                    DataCell(Text(user.email)),
                                    DataCell(Text(_formatStatus(user.status))),
                                    DataCell(Text(user.roleSourcesLabel)),
                                    DataCell(
                                      SizedBox(
                                        width: rolesWidth,
                                        child: Text(
                                          user.rolesLabel,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      SizedBox(
                                        width: rolesWidth,
                                        child: Text(
                                          user.warehouseRoleIdsLabel,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                    DataCell(Text(_formatDate(user.joinedAt))),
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

  String _formatDate(DateTime? value) {
    if (value == null) {
      return 'Not set';
    }
    final DateTime localValue = value.toLocal();
    const List<String> monthNames = <String>[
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
    return '${monthNames[localValue.month - 1]} ${localValue.day}, ${localValue.year}';
  }

  String _formatStatus(String value) {
    if (value.isEmpty) {
      return 'Unknown';
    }

    return value[0].toUpperCase() + value.substring(1);
  }
}

class _WarehouseUsersEmptyState extends StatelessWidget {
  const _WarehouseUsersEmptyState({required this.onInviteUser});

  final VoidCallback onInviteUser;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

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
            Icons.group_outlined,
            size: 40,
            color: context.shellMutedTextColor,
          ),
          const SizedBox(height: 14),
          Text(
            'No warehouse users yet',
            style: theme.textTheme.titleLarge?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Invite teammates or assign users to this warehouse to start building the member list.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.tonalIcon(
            onPressed: onInviteUser,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Invite User'),
          ),
        ],
      ),
    );
  }
}

class _InviteWarehouseUserDialog extends StatefulWidget {
  const _InviteWarehouseUserDialog({
    required this.warehouseId,
    required this.canSendInvite,
  });

  final String warehouseId;
  final bool canSendInvite;

  @override
  State<_InviteWarehouseUserDialog> createState() =>
      _InviteWarehouseUserDialogState();
}

class _InviteWarehouseUserDialogState
    extends State<_InviteWarehouseUserDialog> {
  late final TextEditingController _emailController;
  late final TextEditingController _messageController;
  late Future<List<WarehouseRoleSummary>> _rolesFuture;
  List<InvitableUserSummary> _searchResults = const <InvitableUserSummary>[];
  InvitableUserSummary? _selectedUser;
  String? _selectedRoleId;
  String? _emailError;
  bool _isSearching = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
    _messageController = TextEditingController();
    _rolesFuture = getIt<AuthPostLoginService>().fetchWarehouseRoles(
      warehouseId: widget.warehouseId,
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _searchByEmail() async {
    final String query = _emailController.text.trim();
    debugPrint(
      'Invite dialog search: warehouseId=${widget.warehouseId} query=$query',
    );
    if (query.isEmpty) {
      setState(() {
        _searchResults = const <InvitableUserSummary>[];
        _selectedUser = null;
        _emailError = 'Enter an email address to search.';
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _emailError = null;
      _selectedUser = null;
    });

    try {
      final List<InvitableUserSummary> results =
          await getIt<AuthPostLoginService>().findInvitableUsersByEmail(
            warehouseId: widget.warehouseId,
            query: query,
          );

      if (!mounted) {
        return;
      }

      setState(() {
        _searchResults = results;
        _selectedUser = results.length == 1 ? results.first : null;
        _emailError = results.isEmpty
            ? 'No available user found for that email. They may already be in this warehouse.'
            : null;
      });
      debugPrint(
        'Invite dialog results for warehouseId=${widget.warehouseId}: ${results.map((InvitableUserSummary user) => '${user.email} (${user.userId})').toList()}',
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _searchResults = const <InvitableUserSummary>[];
        _selectedUser = null;
        _emailError = error.toString();
      });
      debugPrint(
        'Invite dialog search failed for warehouseId=${widget.warehouseId}: $error',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  Future<void> _submitInvite() async {
    if (_selectedUser == null) {
      setState(() {
        _emailError = 'Search and select a user by email first.';
      });
      return;
    }

    if (_selectedRoleId == null || _selectedRoleId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a role for this invitation.')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      await getIt<AuthPostLoginService>().inviteUserToWarehouse(
        warehouseId: widget.warehouseId,
        targetUserId: _selectedUser!.userId,
        warehouseRoleId: _selectedRoleId!,
        message: _messageController.text,
      );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Invitation sent to ${_selectedUser!.email}.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSubmitting = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Dialog(
      backgroundColor: context.shellPanelColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: FutureBuilder<List<WarehouseRoleSummary>>(
            future: _rolesFuture,
            builder:
                (
                  BuildContext context,
                  AsyncSnapshot<List<WarehouseRoleSummary>> snapshot,
                ) {
                  final List<WarehouseRoleSummary> roles =
                      snapshot.data ?? <WarehouseRoleSummary>[];

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Invite User',
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(
                                        color: context.shellPrimaryTextColor,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Use an email address to invite a teammate who is not already part of this warehouse.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: context.shellMutedTextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: _isSubmitting
                                ? null
                                : () => Navigator.of(context).pop(false),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'User Email',
                          hintText: 'name@company.com',
                          errorText: _emailError,
                          prefixIcon: const Icon(Icons.alternate_email_rounded),
                        ),
                        onSubmitted: (_) => _searchByEmail(),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.tonalIcon(
                          onPressed: _isSearching || _isSubmitting
                              ? null
                              : _searchByEmail,
                          icon: _isSearching
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.search_rounded),
                          label: const Text('Search'),
                        ),
                      ),
                      if (_searchResults.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 16),
                        Container(
                          constraints: const BoxConstraints(maxHeight: 220),
                          decoration: BoxDecoration(
                            color: context.shellCanvasColor,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: context.shellBorderColor),
                          ),
                          child: SingleChildScrollView(
                            child: Column(
                              children: List<Widget>.generate(
                                _searchResults.length,
                                (int index) {
                                  final InvitableUserSummary user =
                                      _searchResults[index];
                                  final bool isSelected =
                                      _selectedUser?.userId == user.userId;

                                  return Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      if (index > 0)
                                        Divider(
                                          color: context.shellBorderColor,
                                          height: 1,
                                        ),
                                      ListTile(
                                        onTap: () {
                                          setState(() {
                                            _selectedUser = user;
                                            _emailController.text = user.email;
                                            _emailError = null;
                                          });
                                        },
                                        selected: isSelected,
                                        leading: CircleAvatar(
                                          backgroundColor:
                                              context.shellPanelMutedColor,
                                          child: Text(
                                            user.displayName.trim().isNotEmpty
                                                ? user.displayName
                                                      .trim()[0]
                                                      .toUpperCase()
                                                : 'U',
                                          ),
                                        ),
                                        title: Text(user.displayName),
                                        subtitle: Text(user.email),
                                        trailing: isSelected
                                            ? Icon(
                                                Icons.check_circle_rounded,
                                                color: context.shellAccentColor,
                                              )
                                            : null,
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedRoleId,
                        items: roles
                            .where((WarehouseRoleSummary role) => role.isActive)
                            .map(
                              (WarehouseRoleSummary role) =>
                                  DropdownMenuItem<String>(
                                    value: role.id,
                                    child: Text(role.name),
                                  ),
                            )
                            .toList(),
                        onChanged: _isSubmitting
                            ? null
                            : (String? value) {
                                setState(() {
                                  _selectedRoleId = value;
                                });
                              },
                        decoration: const InputDecoration(
                          labelText: 'Role',
                          prefixIcon: Icon(Icons.admin_panel_settings_outlined),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _messageController,
                        enabled: !_isSubmitting,
                        minLines: 4,
                        maxLines: 6,
                        decoration: const InputDecoration(
                          labelText: 'Message',
                          hintText:
                              'Write a short invitation message for this user.',
                          alignLabelWithHint: true,
                        ),
                      ),
                      if (_selectedUser != null) ...<Widget>[
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: context.shellCanvasColor,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: context.shellBorderColor),
                          ),
                          child: Text(
                            'Selected: ${_selectedUser!.displayName} • ${_selectedUser!.email}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellPrimaryTextColor,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 12,
                        runSpacing: 12,
                        children: <Widget>[
                          TextButton(
                            onPressed: _isSubmitting
                                ? null
                                : () => Navigator.of(context).pop(false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton.icon(
                            onPressed: _isSubmitting || !widget.canSendInvite
                                ? null
                                : _submitInvite,
                            icon: _isSubmitting
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded),
                            label: const Text('Send Invite'),
                          ),
                        ],
                      ),
                    ],
                  );
                },
          ),
        ),
      ),
    );
  }
}

class _WarehouseUserCard extends StatelessWidget {
  const _WarehouseUserCard({required this.user});

  final WarehouseUserSummary user;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Container(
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
                  user.displayName,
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
                  user.status,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            user.email,
            style: theme.textTheme.bodySmall?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            user.rolesLabel,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Source: ${user.roleSourcesLabel}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Warehouse role IDs: ${user.warehouseRoleIdsLabel}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
        ],
      ),
    );
  }
}
