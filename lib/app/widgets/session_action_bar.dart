import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:production_system_online/app/app.dart';
import 'package:production_system_online/app/config/app_router.dart';
import 'package:production_system_online/app/state/app_session_controller.dart';
import 'package:production_system_online/app/theme/app_colors.dart';
import 'package:production_system_online/app/theme/app_theme.dart';
import 'package:production_system_online/dependencies_injection.dart';
import 'package:production_system_online/features/auth/0_data/models/app_notification_summary.dart';
import 'package:production_system_online/features/auth/1_domain/services/auth_post_login_service.dart';
import 'package:production_system_online/features/production/1_domain/services/production_order_service.dart';
import 'package:production_system_online/features/warehouse/0_data/models/warehouse_summary.dart';

class SessionActionBar extends StatelessWidget {
  const SessionActionBar({
    required this.session,
    this.showNotificationBadge = true,
    this.onScanBatchPressed,
    super.key,
  });

  final AppSessionController session;
  final bool showNotificationBadge;
  final VoidCallback? onScanBatchPressed;

  @override
  Widget build(BuildContext context) {
    final bool canViewRejectedItems = session.allowedRouteLocations.contains(
      AppRoutePaths.productionRejected,
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (canViewRejectedItems) ...<Widget>[
          _RejectedItemsButton(session: session),
          const SizedBox(width: 8),
        ],
        if (onScanBatchPressed != null) ...<Widget>[
          _ScanBatchButton(onPressed: onScanBatchPressed!),
          const SizedBox(width: 8),
        ],
        _WarehouseNotificationButton(
          session: session,
          showBadge: showNotificationBadge,
        ),
        const SizedBox(width: 8),
        _ProfileMenuButton(session: session),
      ],
    );
  }
}

class _ScanBatchButton extends StatelessWidget {
  const _ScanBatchButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.outlined(
      tooltip: 'Scan batch',
      onPressed: onPressed,
      style: IconButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.all(8),
        foregroundColor: context.shellPrimaryTextColor,
        backgroundColor: context.shellPanelMutedColor,
        side: BorderSide(color: context.shellBorderColor),
      ),
      icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
    );
  }
}

class _RejectedItemsButton extends StatelessWidget {
  const _RejectedItemsButton({required this.session});

  final AppSessionController session;

  Future<int> _loadRejectedCount() async {
    final String? warehouseId = session.selectedWarehouse?.id;
    if (warehouseId == null) {
      return 0;
    }

    final items = await getIt<ProductionOrderService>().fetchRejectedItems(
      warehouseId: warehouseId,
    );
    return items.length;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: _loadRejectedCount(),
      builder: (BuildContext context, AsyncSnapshot<int> snapshot) {
        final int count = snapshot.data ?? 0;

        return Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            IconButton.outlined(
              tooltip: 'Rejected items',
              onPressed: () => context.go(AppRoutePaths.productionRejected),
              style: IconButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.all(8),
                foregroundColor: context.shellPrimaryTextColor,
                backgroundColor: context.shellPanelMutedColor,
                side: BorderSide(color: context.shellBorderColor),
              ),
              icon: const Icon(Icons.dangerous_outlined, size: 20),
            ),
            if (count > 0)
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: context.theme.colorScheme.error,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: context.shellPanelColor),
                  ),
                  child: Text(
                    '$count',
                    style: context.theme.textTheme.labelSmall?.copyWith(
                      color: context.theme.colorScheme.onError,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _WarehouseNotificationButton extends StatelessWidget {
  const _WarehouseNotificationButton({
    required this.session,
    required this.showBadge,
  });

  final AppSessionController session;
  final bool showBadge;

  void _showInvitations(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        final theme = context.theme;

        return Padding(
          padding: const EdgeInsets.all(16),
          child: Material(
            color: context.shellPanelColor,
            borderRadius: BorderRadius.circular(28),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: FutureBuilder<List<AppNotificationSummary>>(
                future: getIt<AuthPostLoginService>().fetchNotifications(),
                builder:
                    (
                      BuildContext context,
                      AsyncSnapshot<List<AppNotificationSummary>> snapshot,
                    ) {
                      final List<AppNotificationSummary> notifications =
                          snapshot.data ?? <AppNotificationSummary>[];
                      final List<AppNotificationSummary> pendingInvites =
                          notifications
                              .where(
                                (AppNotificationSummary notification) =>
                                    notification.isPendingWarehouseInvite,
                              )
                              .toList();

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Warehouse Invitations',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: context.shellPrimaryTextColor,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            pendingInvites.isEmpty
                                ? 'No pending warehouse invitations right now.'
                                : 'Accept an invite before enrolling this device to that warehouse.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: context.shellMutedTextColor,
                            ),
                          ),
                          const SizedBox(height: 20),
                          if (snapshot.connectionState ==
                              ConnectionState.waiting)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.all(16),
                                child: CircularProgressIndicator(),
                              ),
                            )
                          else if (pendingInvites.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: context.shellPanelMutedColor,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: context.shellBorderColor,
                                ),
                              ),
                              child: Text(
                                'Ask an administrator to invite you to another warehouse if needed.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: context.shellMutedTextColor,
                                ),
                              ),
                            )
                          else
                            ...pendingInvites.map(
                              (AppNotificationSummary notification) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _WarehouseInviteNotificationCard(
                                  notification: notification,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final int count = session.availableWarehouses
        .where((WarehouseSummary warehouse) => warehouse.isInvited)
        .length;

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        IconButton.outlined(
          tooltip: 'Warehouse invitations',
          onPressed: () => _showInvitations(context),
          style: IconButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(8),
            foregroundColor: context.shellPrimaryTextColor,
            backgroundColor: context.shellPanelMutedColor,
            side: BorderSide(color: context.shellBorderColor),
          ),
          icon: const Icon(Icons.notifications_none_rounded, size: 20),
        ),
        if (showBadge && count > 0)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: context.shellAccentColor,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: context.shellPanelColor),
              ),
              child: Text(
                '$count',
                style: context.theme.textTheme.labelSmall?.copyWith(
                  color: context.isDarkMode ? AppColors.black : AppColors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _WarehouseInviteNotificationCard extends StatefulWidget {
  const _WarehouseInviteNotificationCard({required this.notification});

  final AppNotificationSummary notification;

  @override
  State<_WarehouseInviteNotificationCard> createState() =>
      _WarehouseInviteNotificationCardState();
}

class _WarehouseInviteNotificationCardState
    extends State<_WarehouseInviteNotificationCard> {
  bool _isLoading = false;

  Future<void> _acceptInvite() async {
    setState(() {
      _isLoading = true;
    });

    try {
      await getIt<AuthPostLoginService>().acceptWarehouseInvite(
        notificationId: widget.notification.id,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Accepted invite to ${widget.notification.warehouseName ?? 'warehouse'}.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _declineInvite() async {
    setState(() {
      _isLoading = true;
    });

    try {
      await getIt<AuthPostLoginService>().declineWarehouseInvite(
        notificationId: widget.notification.id,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Declined invite to ${widget.notification.warehouseName ?? 'warehouse'}.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: context.shellAccentColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.notifications_active_rounded,
                  color: context.isDarkMode ? AppColors.black : AppColors.white,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      widget.notification.warehouseName ??
                          widget.notification.title,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: context.shellPrimaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (widget.notification.warehouseCode?.isNotEmpty ??
                            false)
                          widget.notification.warehouseCode!,
                        if (widget.notification.warehouseRoleName?.isNotEmpty ??
                            false)
                          'Role: ${widget.notification.warehouseRoleName!}',
                      ].join(' • '),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            widget.notification.message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              OutlinedButton(
                onPressed: _isLoading ? null : _declineInvite,
                child: const Text('Decline'),
              ),
              ElevatedButton(
                onPressed: _isLoading ? null : _acceptInvite,
                child: Text(_isLoading ? 'Processing...' : 'Accept Invite'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuButton extends StatelessWidget {
  const _ProfileMenuButton({required this.session});

  final AppSessionController session;

  Future<void> _handleSelection(BuildContext context, String value) async {
    if (value == 'toggle-theme') {
      ProductionInventorySystemTheme.of(context).onToggleTheme();
      return;
    }

    if (value == 'switch-account' || value == 'logout') {
      await getIt<AuthPostLoginService>().signOut();
      if (!context.mounted) {
        return;
      }
      context.go(AppRoutePaths.entryLogin);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final appTheme = ProductionInventorySystemTheme.of(context);
    return PopupMenuButton<String>(
      tooltip: 'Open account menu',
      onSelected: (String value) => _handleSelection(context, value),
      itemBuilder: (BuildContext context) {
        final List<PopupMenuEntry<String>> items = <PopupMenuEntry<String>>[];
        items.add(
          PopupMenuItem<String>(
            value: 'toggle-theme',
            child: Row(
              children: <Widget>[
                Icon(
                  appTheme.isDarkMode
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                ),
                const SizedBox(width: 10),
                Text(
                  appTheme.isDarkMode
                      ? 'Switch To Light Mode'
                      : 'Switch To Dark Mode',
                ),
              ],
            ),
          ),
        );
        items.add(
          const PopupMenuItem<String>(
            value: 'switch-account',
            child: Row(
              children: <Widget>[
                Icon(Icons.switch_account_rounded),
                SizedBox(width: 10),
                Text('Switch Account'),
              ],
            ),
          ),
        );
        items.add(
          const PopupMenuItem<String>(
            value: 'logout',
            child: Row(
              children: <Widget>[
                Icon(Icons.logout_rounded),
                SizedBox(width: 10),
                Text('Logout'),
              ],
            ),
          ),
        );

        return items;
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: context.shellPanelMutedColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.shellBorderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.shellAccentColor,
              ),
              child: Center(
                child: Text(
                  session.userProfile?.initials ?? 'UA',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: context.isDarkMode
                        ? AppColors.black
                        : AppColors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  session.userProfile?.displayName ?? 'Warehouse User',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: context.shellPrimaryTextColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  session.selectedWarehouse?.name ?? 'No warehouse selected',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: context.shellMutedTextColor,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: context.shellMutedTextColor,
            ),
          ],
        ),
      ),
    );
  }
}
