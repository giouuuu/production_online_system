import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:production_inventory_system/app/config/app_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_colors.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/app/widgets/session_action_bar.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/production/0_data/models/production_item_stage_summary.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_order_service.dart';

class DashboardShellScaffold extends StatefulWidget {
  const DashboardShellScaffold({
    required this.currentLocation,
    required this.modules,
    required this.child,
    super.key,
  });

  final String currentLocation;
  final List<AppShellModule> modules;
  final Widget child;

  @override
  State<DashboardShellScaffold> createState() => _DashboardShellScaffoldState();
}

class _DashboardShellScaffoldState extends State<DashboardShellScaffold> {
  bool _isSidebarCollapsed = false;

  void _toggleSidebar() {
    setState(() {
      _isSidebarCollapsed = !_isSidebarCollapsed;
    });
  }

  void _collapseSidebar() {
    if (_isSidebarCollapsed) {
      return;
    }

    setState(() {
      _isSidebarCollapsed = true;
    });
  }

  void _expandSidebar() {
    if (!_isSidebarCollapsed) {
      return;
    }

    setState(() {
      _isSidebarCollapsed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final AppSessionController session = AppSessionScope.of(context);
    final String shellLocation = AppRouter.shellLocationFor(
      widget.currentLocation,
    );
    final List<AppShellModule> visibleModules =
        AppRouter.filterModulesByAllowedRoutes(session.allowedRouteLocations);
    final AppShellModule activeModule =
        visibleModules
            .where(
              (AppShellModule module) => module.subroutes.any(
                (AppShellSubroute route) => route.location == shellLocation,
              ),
            )
            .cast<AppShellModule?>()
            .firstWhere(
              (AppShellModule? module) => module != null,
              orElse: () =>
                  visibleModules.isNotEmpty ? visibleModules.first : null,
            ) ??
        AppRouter.moduleForLocation(widget.currentLocation);
    final bool isDesktop = _isDesktop(context);

    return Scaffold(
      backgroundColor: context.shellScaffoldColor,
      resizeToAvoidBottomInset: false,
      drawer: isDesktop
          ? null
          : Drawer(
              backgroundColor: context.shellPanelColor,
              child: SafeArea(
                child: _DashboardDrawer(
                  modules: visibleModules,
                  activeModule: activeModule,
                  currentLocation: shellLocation,
                ),
              ),
            ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(tokens.pagePadding),
          child: Column(
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: context.shellPanelColor,
                  borderRadius: BorderRadius.circular(tokens.cardRadius),
                  border: Border.all(color: context.shellBorderColor),
                ),
                child: _DashboardTopBar(
                  currentLocation: shellLocation,
                  isSidebarCollapsed: _isSidebarCollapsed,
                  onToggleSidebar: isDesktop ? _toggleSidebar : null,
                  onScanBatchPressed: _openScanBatchTestDialog,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (isDesktop) ...<Widget>[
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            width: _isSidebarCollapsed ? 84 : 404,
                            child: _DashboardSidebar(
                              modules: visibleModules,
                              activeModule: activeModule,
                              currentLocation: shellLocation,
                              showModuleList: true,
                              isCollapsed: _isSidebarCollapsed,
                              onToggleCollapse: _toggleSidebar,
                              onModuleSelected: (AppShellModule module) {
                                _expandSidebar();
                                context.go(module.defaultLocation);
                              },
                            ),
                          ),
                          const SizedBox(width: 20),
                        ],
                        Expanded(
                          child: Listener(
                            behavior: HitTestBehavior.translucent,
                            onPointerDown: (_) {
                              if (isDesktop) {
                                _collapseSidebar();
                              }
                            },
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: context.shellPanelColor,
                                borderRadius: BorderRadius.circular(
                                  tokens.cardRadius,
                                ),
                                border: Border.all(
                                  color: context.shellBorderColor,
                                ),
                              ),
                              child: _ShellContent(child: widget.child),
                            ),
                          ),
                        ),
                      ],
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

  bool _isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 1100;

  Future<void> _openScanBatchTestDialog() async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => const _ScanBatchTestDialog(),
    );
  }
}

class _ScanBatchTestDialog extends StatefulWidget {
  const _ScanBatchTestDialog();

  @override
  State<_ScanBatchTestDialog> createState() => _ScanBatchTestDialogState();
}

class _ScanBatchTestDialogState extends State<_ScanBatchTestDialog> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final List<String> _scans = <String>[];
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _recordScan(String rawValue) {
    final String value = rawValue.trim();
    if (value.isEmpty) {
      setState(() {
        _message = 'Scan field is empty.';
      });
      _focusNode.requestFocus();
      return;
    }

    setState(() {
      _scans.insert(0, value);
      _controller.clear();
      _message = 'Captured "$value".';
    });
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final double dialogHeight = (MediaQuery.sizeOf(context).height * 0.62)
        .clamp(340.0, 560.0);

    return AlertDialog(
      title: const Text('Scan batch test'),
      content: SizedBox(
        width: 520,
        height: dialogHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              controller: _controller,
              focusNode: _focusNode,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Barcode value',
                hintText: 'Scan now or type a code, then press Enter',
                prefixIcon: Icon(Icons.qr_code_scanner_rounded),
              ),
              onSubmitted: _recordScan,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: () => _recordScan(_controller.text),
                  icon: const Icon(Icons.add_task_rounded),
                  label: const Text('Add scan'),
                ),
                TextButton(
                  onPressed: _scans.isEmpty
                      ? null
                      : () {
                          setState(() {
                            _scans.clear();
                            _message = 'Scan list cleared.';
                          });
                          _focusNode.requestFocus();
                        },
                  child: const Text('Clear'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _scans.isEmpty
                  ? 'Waiting for scanner input...'
                  : '${_scans.length} scan${_scans.length == 1 ? '' : 's'} captured',
              style: context.theme.textTheme.bodyMedium?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
            if (_message != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _message!,
                style: context.theme.textTheme.bodySmall?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Expanded(
              child: _scans.isEmpty
                  ? const Center(child: Text('No scans yet.'))
                  : ListView.separated(
                      itemCount: _scans.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: context.shellBorderColor),
                      itemBuilder: (BuildContext context, int index) {
                        final String scan = _scans[index];
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 14,
                            backgroundColor: context.shellPanelMutedColor,
                            child: Text('${_scans.length - index}'),
                          ),
                          title: Text(scan),
                        );
                      },
                    ),
            ),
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
  }
}

class _ShellContent extends StatefulWidget {
  const _ShellContent({required this.child});

  final Widget child;

  @override
  State<_ShellContent> createState() => _ShellContentState();
}

class _ShellContentState extends State<_ShellContent> {
  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        child: Container(color: context.shellCanvasColor, child: widget.child),
      ),
    );
  }
}

class _DashboardTopBar extends StatelessWidget {
  const _DashboardTopBar({
    required this.currentLocation,
    required this.isSidebarCollapsed,
    required this.onToggleSidebar,
    required this.onScanBatchPressed,
  });

  final String currentLocation;
  final bool isSidebarCollapsed;
  final VoidCallback? onToggleSidebar;
  final VoidCallback onScanBatchPressed;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final session = AppSessionScope.of(context);
    final AppShellSubroute activeSubroute = AppRouter.subrouteForLocation(
      currentLocation,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: <Widget>[
          if (MediaQuery.sizeOf(context).width < 1100)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Builder(
                builder: (BuildContext context) {
                  return IconButton(
                    tooltip: 'Open navigation menu',
                    onPressed: () => Scaffold.of(context).openDrawer(),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.all(6),
                    icon: Icon(
                      Icons.menu_rounded,
                      size: 20,
                      color: context.shellPrimaryTextColor,
                    ),
                  );
                },
              ),
            ),
          if (onToggleSidebar != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton.outlined(
                tooltip: isSidebarCollapsed
                    ? 'Expand section sidebar'
                    : 'Collapse section sidebar',
                onPressed: onToggleSidebar,
                style: IconButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: context.shellPrimaryTextColor,
                  side: BorderSide(color: context.shellBorderColor),
                  backgroundColor: context.shellPanelMutedColor,
                ),
                icon: Icon(
                  isSidebarCollapsed
                      ? Icons.keyboard_double_arrow_right_rounded
                      : Icons.keyboard_double_arrow_left_rounded,
                  size: 18,
                ),
              ),
            ),
          Expanded(
            child: Text(
              activeSubroute.label,
              style: theme.textTheme.titleMedium?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
          ),
          // const SizedBox(width: 16),
          // Flexible(
          //   child: Container(
          //     constraints: const BoxConstraints(maxWidth: 440),
          //     padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          //     decoration: BoxDecoration(
          //       color: context.shellPanelMutedColor,
          //       borderRadius: BorderRadius.circular(18),
          //       border: Border.all(color: context.shellBorderColor),
          //     ),
          //     child: Row(
          //       children: <Widget>[
          //         Icon(
          //           Icons.travel_explore_rounded,
          //           color: context.shellMutedTextColor,
          //         ),
          //         const SizedBox(width: 12),
          //         Expanded(
          //           child: Column(
          //             crossAxisAlignment: CrossAxisAlignment.start,
          //             children: <Widget>[
          //               Text(
          //                 'Global Route Search',
          //                 style: theme.textTheme.labelLarge?.copyWith(
          //                   color: context.shellPrimaryTextColor,
          //                 ),
          //               ),
          //               const SizedBox(height: 2),
          //               Text(
          //                 session.selectedWarehouse == null
          //                     ? 'Select a warehouse during login to anchor dashboard context.'
          //                     : 'Current warehouse: ${session.selectedWarehouse!.code} • ${session.selectedWarehouse!.name}',
          //                 style: theme.textTheme.bodyMedium?.copyWith(
          //                   color: context.shellMutedTextColor,
          //                 ),
          //               ),
          //             ],
          //           ),
          //         ),
          //         const SizedBox(width: 12),
          //         Container(
          //           padding: const EdgeInsets.symmetric(
          //             horizontal: 10,
          //             vertical: 6,
          //           ),
          //           decoration: BoxDecoration(
          //             color: context.shellPanelColor,
          //             borderRadius: BorderRadius.circular(999),
          //             border: Border.all(color: context.shellBorderColor),
          //           ),
          //           child: Text(
          //             'Cmd K',
          //             style: theme.textTheme.labelLarge?.copyWith(
          //               color: context.shellMutedTextColor,
          //             ),
          //           ),
          //         ),
          //       ],
          //     ),
          //   ),
          // ),
          const SizedBox(width: 8),
          SessionActionBar(
            session: session,
            onScanBatchPressed: onScanBatchPressed,
          ),
        ],
      ),
    );
  }
}

class _DashboardSidebar extends StatelessWidget {
  const _DashboardSidebar({
    required this.modules,
    required this.activeModule,
    required this.currentLocation,
    required this.showModuleList,
    required this.isCollapsed,
    required this.onToggleCollapse,
    required this.onModuleSelected,
  });

  final List<AppShellModule> modules;
  final AppShellModule activeModule;
  final String currentLocation;
  final bool showModuleList;
  final bool isCollapsed;
  final VoidCallback? onToggleCollapse;
  final ValueChanged<AppShellModule> onModuleSelected;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final tokens = context.tokens;
    final List<AppShellSubroute> subroutes = activeModule.subroutes;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 84,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: <Widget>[
                  Container(
                    height: 42,
                    width: 42,
                    decoration: BoxDecoration(
                      color: context.shellAccentColor,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.grid_view_rounded,
                      color: context.isDarkMode
                          ? AppColors.black
                          : AppColors.white,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: ListView(
                      children: modules
                          .map(
                            (AppShellModule module) => _ModuleRailTile(
                              module: module,
                              isSelected: module.label == activeModule.label,
                              onTap: () => onModuleSelected(module),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  IconButton(
                    onPressed: () {},
                    icon: Icon(
                      Icons.settings_outlined,
                      color: context.shellMutedTextColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!isCollapsed) ...<Widget>[
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: context.shellBorderColor,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          height: 40,
                          width: 40,
                          decoration: BoxDecoration(
                            color: context.shellAccentColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            activeModule.icon,
                            color: context.isDarkMode
                                ? AppColors.black
                                : AppColors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                activeModule.label,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: context.shellPrimaryTextColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                activeModule.description,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: context.shellMutedTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (onToggleCollapse != null)
                          IconButton.outlined(
                            tooltip: 'Collapse section sidebar',
                            onPressed: onToggleCollapse,
                            style: IconButton.styleFrom(
                              foregroundColor: context.shellPrimaryTextColor,
                              side: BorderSide(color: context.shellBorderColor),
                            ),
                            icon: const Icon(Icons.chevron_left_rounded),
                          ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    if (showModuleList) ...<Widget>[
                      Text(
                        'SECTION PAGES',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: context.shellSoftTextColor,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Expanded(
                      child: ListView(
                        children: subroutes
                            .map(
                              (AppShellSubroute subroute) => _SubrouteListTile(
                                subroute: subroute,
                                isSelected:
                                    currentLocation == subroute.location,
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: context.shellPanelMutedColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: context.shellBorderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Workspace note',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: context.shellPrimaryTextColor,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Main routes live on the left. Subroutes for the active module live on the right.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellMutedTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DashboardDrawer extends StatelessWidget {
  const _DashboardDrawer({
    required this.modules,
    required this.activeModule,
    required this.currentLocation,
  });

  final List<AppShellModule> modules;
  final AppShellModule activeModule;
  final String currentLocation;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final tokens = context.tokens;
    final List<AppShellSubroute> subroutes = activeModule.subroutes;

    return Padding(
      padding: EdgeInsets.all(tokens.pagePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                height: 40,
                width: 40,
                decoration: BoxDecoration(
                  color: context.shellAccentColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  activeModule.icon,
                  color: context.isDarkMode ? AppColors.black : AppColors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      activeModule.label,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: context.shellPrimaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Drawer navigation',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            'MAIN MODULES',
            style: theme.textTheme.labelLarge?.copyWith(
              color: context.shellSoftTextColor,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: ListView(
              children: <Widget>[
                ...modules.map(
                  (AppShellModule module) => _ModuleListTile(
                    module: module,
                    isSelected: module.label == activeModule.label,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'SECTION PAGES',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: context.shellSoftTextColor,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 14),
                ...subroutes.map(
                  (AppShellSubroute subroute) => _SubrouteListTile(
                    subroute: subroute,
                    isSelected: currentLocation == subroute.location,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.shellPanelMutedColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.shellBorderColor),
            ),
            child: Text(
              'The drawer keeps the older mobile navigation style: main modules first, then the active module subroutes.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModuleListTile extends StatelessWidget {
  const _ModuleListTile({required this.module, required this.isSelected});

  final AppShellModule module;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          context.go(module.defaultLocation);
          if (Scaffold.maybeOf(context)?.isDrawerOpen ?? false) {
            Navigator.of(context).pop();
          }
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected
                ? context.shellPanelMutedColor
                : context.shellScaffoldColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.shellBorderColor),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                module.icon,
                color: isSelected
                    ? context.shellPrimaryTextColor
                    : context.shellMutedTextColor,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  module.label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModuleRailTile extends StatelessWidget {
  const _ModuleRailTile({
    required this.module,
    required this.isSelected,
    required this.onTap,
  });

  final AppShellModule module;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Tooltip(
        message: module.label,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isSelected
                ? context.shellPanelMutedColor
                : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.shellBorderColor),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: SizedBox(
              height: 54,
              child: Icon(
                module.icon,
                color: isSelected
                    ? context.shellPrimaryTextColor
                    : context.shellMutedTextColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SubrouteListTile extends StatelessWidget {
  const _SubrouteListTile({required this.subroute, required this.isSelected});

  final AppShellSubroute subroute;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          context.go(subroute.location);
          if (Scaffold.maybeOf(context)?.isDrawerOpen ?? false) {
            Navigator.of(context).pop();
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isSelected
                ? context.shellPanelMutedColor
                : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.shellBorderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                subroute.label,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: context.shellPrimaryTextColor,
                ),
              ),
              if (_productionStageLabelForLocation(subroute.location) !=
                  null) ...<Widget>[
                const SizedBox(height: 10),
                _ProductionStageTileCounters(
                  stageLabel: _productionStageLabelForLocation(
                    subroute.location,
                  )!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String? _productionStageLabelForLocation(String location) {
  return switch (location) {
    AppRoutePaths.productionCutting => 'Cutting',
    AppRoutePaths.productionSewing => 'Sewing',
    AppRoutePaths.productionEmbroidery => 'Embroidery',
    AppRoutePaths.productionPrinting => 'Printing',
    AppRoutePaths.productionQcAlerts => 'QC',
    AppRoutePaths.productionPacking => 'Packing',
    AppRoutePaths.productionStain => 'Stain',
    AppRoutePaths.productionRejected => 'Rejected',
    _ => null,
  };
}

class _ProductionStageTileCounters extends StatefulWidget {
  const _ProductionStageTileCounters({required this.stageLabel});

  final String stageLabel;

  @override
  State<_ProductionStageTileCounters> createState() =>
      _ProductionStageTileCountersState();
}

class _ProductionStageTileCountersState
    extends State<_ProductionStageTileCounters> {
  String? _lastWarehouseId;
  late Future<_ProductionStageCounters> _future =
      Future<_ProductionStageCounters>.value(
        const _ProductionStageCounters(queue: 0, redo: 0, hold: 0),
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final String? warehouseId = AppSessionScope.of(
      context,
    ).selectedWarehouse?.id;
    if (_lastWarehouseId != warehouseId) {
      _lastWarehouseId = warehouseId;
      _future = _loadCounters(warehouseId);
    }
  }

  Future<_ProductionStageCounters> _loadCounters(String? warehouseId) async {
    if (warehouseId == null) {
      return const _ProductionStageCounters(queue: 0, redo: 0, hold: 0);
    }

    final ProductionOrderService service = getIt<ProductionOrderService>();
    final List<ProductionItemStageSummary> summaries = await service
        .fetchProductionItemStageSummaries(warehouseId: warehouseId);
    if (summaries.isEmpty) {
      return const _ProductionStageCounters(queue: 0, redo: 0, hold: 0);
    }

    final int hold = summaries.fold<int>(
      0,
      (int total, ProductionItemStageSummary row) =>
          total + _heldCountForStage(row, widget.stageLabel),
    );
    final int redo = summaries.fold<int>(0, (
      int total,
      ProductionItemStageSummary row,
    ) {
      return total +
          (_stageCountForStage(row, widget.stageLabel) > 0 ? row.redoCount : 0);
    });
    final int queue = summaries.where((ProductionItemStageSummary row) {
      return _activeCountForStage(row, widget.stageLabel) > 0;
    }).length;

    return _ProductionStageCounters(queue: queue, redo: redo, hold: hold);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_ProductionStageCounters>(
      future: _future,
      builder:
          (
            BuildContext context,
            AsyncSnapshot<_ProductionStageCounters> snapshot,
          ) {
            final _ProductionStageCounters counters =
                snapshot.data ??
                const _ProductionStageCounters(queue: 0, redo: 0, hold: 0);

            return Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                _SidebarCounterChip(label: 'Q', value: '${counters.queue}'),
                _SidebarCounterChip(label: 'R', value: '${counters.redo}'),
              ],
            );
          },
    );
  }
}

int _stageCountForStage(ProductionItemStageSummary row, String stageLabel) {
  return switch (stageLabel) {
    'Cutting' => row.inCutting,
    'Embroidery' => row.inEmbroidery,
    'Sewing' => row.inSewing,
    'Printing' => row.inPrinting,
    'QC' => row.inQc,
    'Packing' => row.inPacking,
    _ => 0,
  };
}

int _activeCountForStage(ProductionItemStageSummary row, String stageLabel) {
  return switch (stageLabel) {
    'Cutting' => row.activeInCutting,
    'Embroidery' => row.activeInEmbroidery,
    'Sewing' => row.activeInSewing,
    'Printing' => row.activeInPrinting,
    'QC' => row.activeInQc,
    'Packing' => row.activeInPacking,
    _ => 0,
  };
}

int _heldCountForStage(ProductionItemStageSummary row, String stageLabel) {
  return switch (stageLabel) {
    'Cutting' => row.heldInCutting,
    'Embroidery' => row.heldInEmbroidery,
    'Sewing' => row.heldInSewing,
    'Printing' => row.heldInPrinting,
    'QC' => row.heldInQc,
    'Packing' => row.heldInPacking,
    _ => 0,
  };
}

class _SidebarCounterChip extends StatelessWidget {
  const _SidebarCounterChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Text(
        '$label$value',
        style: context.theme.textTheme.bodySmall?.copyWith(
          color: context.shellPrimaryTextColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ProductionStageCounters {
  const _ProductionStageCounters({
    required this.queue,
    required this.redo,
    required this.hold,
  });

  final int queue;
  final int redo;
  final int hold;
}
