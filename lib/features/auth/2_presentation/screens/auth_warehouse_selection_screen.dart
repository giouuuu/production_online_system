import 'package:android_id/android_id.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:production_inventory_system/app/config/app_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/auth/0_data/data_sources/auth_remote_data_source.dart';
import 'package:production_inventory_system/features/auth/1_domain/services/auth_post_login_service.dart';
import 'package:production_inventory_system/features/auth/1_domain/use_cases/save_current_device.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';
import 'package:production_inventory_system/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart';

class AuthWarehouseSelectionScreenProvider extends StatelessWidget {
  const AuthWarehouseSelectionScreenProvider({super.key});

  @override
  Widget build(BuildContext context) {
    return const AuthWarehouseSelectionScreen();
  }
}

class AuthWarehouseSelectionScreen extends StatefulWidget {
  const AuthWarehouseSelectionScreen({super.key});

  @override
  State<AuthWarehouseSelectionScreen> createState() =>
      _AuthWarehouseSelectionScreenState();
}

class _AuthWarehouseSelectionScreenState
    extends State<AuthWarehouseSelectionScreen> {
  static const AndroidId _androidIdPlugin = AndroidId();

  late final TextEditingController _androidIdController;
  bool _isLoadingAndroidId = false;
  bool _isSavingDevice = false;
  bool _isCheckingEnrollment = true;
  bool _isWaitingForWarehouseAssignment = false;

  @override
  void initState() {
    super.initState();
    _androidIdController = TextEditingController();
    _loadAndroidId();
  }

  String get _defaultDeviceName {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'Android warehouse device';
      case TargetPlatform.iOS:
        return 'iOS warehouse device';
      case TargetPlatform.windows:
        return 'Windows warehouse device';
      case TargetPlatform.macOS:
        return 'macOS warehouse device';
      case TargetPlatform.linux:
        return 'Linux warehouse device';
      case TargetPlatform.fuchsia:
        return 'Warehouse device';
    }
  }

  @override
  void dispose() {
    _androidIdController.dispose();
    super.dispose();
  }

  Future<void> _loadAndroidId() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      await _refreshDeviceAccess();
      return;
    }

    setState(() {
      _isLoadingAndroidId = true;
    });

    try {
      final String? androidId = await _androidIdPlugin.getId();
      if (!mounted) {
        return;
      }

      if (androidId != null && androidId.trim().isNotEmpty) {
        _androidIdController.text = androidId.trim();
      }
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to read the Android ID automatically. You can still enter it manually.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingAndroidId = false;
        });
      }
      await _refreshDeviceAccess();
    }
  }

  Future<void> _refreshDeviceAccess() async {
    if (!mounted) {
      return;
    }

    setState(() {
      _isCheckingEnrollment = true;
    });

    try {
      final String androidId = _androidIdController.text.trim();
      final String? assignedWarehouseId =
          await getIt<WarehouseRemoteDataSource>()
              .findAssignedWarehouseIdForDevice(localIdentifier: androidId);
      getIt<AppSessionController>().setDeviceAssignedWarehouseId(
        assignedWarehouseId,
      );

      if (assignedWarehouseId != null) {
        final List<WarehouseSummary> warehouses =
            await getIt<AuthPostLoginService>().fetchWarehouses();
        WarehouseSummary? assignedWarehouse;
        for (final WarehouseSummary warehouse in warehouses) {
          if (warehouse.id == assignedWarehouseId &&
              warehouse.isActive &&
              warehouse.canEnter) {
            assignedWarehouse = warehouse;
            break;
          }
        }

        if (assignedWarehouse != null) {
          await getIt<AuthPostLoginService>().selectWarehouse(
            assignedWarehouse,
          );

          if (!mounted) {
            return;
          }

          final AppSessionController sessionController =
              getIt<AppSessionController>();
          context.go(
            AppRouter.resolveAccessibleShellLocation(
              sessionController.allowedRouteLocations,
            ),
          );
          return;
        }
      }

      final bool isEnrolled = await getIt<AuthRemoteDataSource>()
          .isCurrentDeviceEnrolled(androidId: androidId);

      if (!isEnrolled) {
        debugPrint(
          '[AuthWarehouseSelectionScreen] Device is not enrolled in devices table; staying on enrollment screen.',
        );
        if (!mounted) {
          return;
        }
        setState(() {
          _isWaitingForWarehouseAssignment = false;
          _isCheckingEnrollment = false;
        });
        return;
      }

      debugPrint(
        '[AuthWarehouseSelectionScreen] Device is enrolled in devices table but has no active warehouse_devices assignment; staying in waiting state.',
      );

      setState(() {
        _isWaitingForWarehouseAssignment = true;
        _isCheckingEnrollment = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isCheckingEnrollment = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to refresh device status: $error')),
      );
    }
  }

  String _buildVerificationCode(AppSessionController session) {
    final String seed =
        '${session.userProfile?.id ?? 'unknown'}|${defaultTargetPlatform.name}|${DateTime.now().millisecondsSinceEpoch}';
    return sha256
        .convert(seed.codeUnits)
        .toString()
        .substring(0, 8)
        .toUpperCase();
  }

  String _buildEnrollmentRequest({
    required AppSessionController session,
    required String deviceName,
    required String androidId,
    required String verificationCode,
  }) {
    final String profileName =
        session.userProfile?.displayName ?? 'Unknown user';
    final String profileId = session.userProfile?.id ?? 'Unknown user id';
    return <String>[
      'Warehouse Device Enrollment Request',
      'Requested by: $profileName',
      'User ID: $profileId',
      'Device name: $deviceName',
      'Platform: ${defaultTargetPlatform.name}',
      'Android ID: ${androidId.isEmpty ? 'N/A' : androidId}',
      'Android verification: $verificationCode',
      'Requested at: ${DateTime.now().toIso8601String()}',
    ].join('\n');
  }

  Future<void> _enrollDevice(AppSessionController session) async {
    final String deviceName = _defaultDeviceName;
    final String androidId = _androidIdController.text.trim();
    final String verificationCode = _buildVerificationCode(session);

    debugPrint(
      '[AuthWarehouseSelectionScreen] Enroll device requested | '
      'deviceName=$deviceName, platform=${defaultTargetPlatform.name}, '
      'androidIdPresent=${androidId.isNotEmpty}, '
      'verificationCode=$verificationCode, '
      'userId=${session.userProfile?.id}',
    );

    if (androidId.isEmpty && verificationCode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'An Android ID or Android verification code is required before saving.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _isSavingDevice = true;
    });

    try {
      await getIt<SaveCurrentDevice>().call(
        deviceName: deviceName,
        platform: defaultTargetPlatform.name,
        androidId: androidId,
        verificationCode: verificationCode,
        notes: null,
      );

      final String request = _buildEnrollmentRequest(
        session: session,
        deviceName: deviceName,
        androidId: androidId,
        verificationCode: verificationCode,
      );
      await Clipboard.setData(ClipboardData(text: request));

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Device enrolled. Enrollment details were copied for the admin.',
          ),
        ),
      );

      await _refreshDeviceAccess();
    } catch (error) {
      debugPrint(
        '[AuthWarehouseSelectionScreen] Failed to save device | error=$error',
      );
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to save device: $error')));
    } finally {
      if (mounted) {
        setState(() {
          _isSavingDevice = false;
        });
      }
    }
  }

  Future<void> _signOut() async {
    await getIt<AuthPostLoginService>().signOut();
    if (!mounted) {
      return;
    }
    context.go(AppRoutePaths.entryLogin);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final tokens = context.tokens;
    final AppSessionController session = AppSessionScope.of(context);

    if (!session.hasCompletedRequiredProfile) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.go(AppRoutePaths.authCompleteProfile);
        }
      });
    }

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: context.shellScaffoldColor,
        body: SafeArea(
          child: ListView(
            padding: EdgeInsets.all(tokens.pagePadding),
            children: <Widget>[
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _HeroCard(
                        theme: theme,
                        session: session,
                        isLoadingAndroidId: _isLoadingAndroidId,
                        onSignOut: _signOut,
                      ),
                      SizedBox(height: tokens.sectionGap),
                      if (_isCheckingEnrollment) ...<Widget>[
                        const _LoadingStateCard(),
                      ] else if (_isWaitingForWarehouseAssignment) ...<Widget>[
                        _WaitingAssignmentCard(onReload: _refreshDeviceAccess),
                      ] else ...<Widget>[
                        _SectionCard(
                          title: 'Enrollment Summary',
                          subtitle:
                              'This device will send its captured credentials with one tap.',
                          child: _EnrollmentInfoCard(
                            session: session,
                            defaultDeviceName: _defaultDeviceName,
                            androidId: _androidIdController.text.trim(),
                            isLoadingAndroidId: _isLoadingAndroidId,
                          ),
                        ),
                        SizedBox(height: tokens.sectionGap),
                        _ActionNotice(theme: theme),
                        SizedBox(height: tokens.sectionGap),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _isSavingDevice
                                ? null
                                : () => _enrollDevice(session),
                            icon: _isSavingDevice
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.verified_user_rounded),
                            label: Text(
                              _isSavingDevice
                                  ? 'Enrolling Device...'
                                  : 'Enroll This Device',
                            ),
                          ),
                        ),
                      ],
                    ],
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

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.theme,
    required this.session,
    required this.isLoadingAndroidId,
    required this.onSignOut,
  });

  final ThemeData theme;
  final AppSessionController session;
  final bool isLoadingAndroidId;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: tokens.heroGradient,
        borderRadius: BorderRadius.circular(tokens.cardRadius + 4),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: <Widget>[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: _EnrollmentHeader(theme: theme),
                ),
                OutlinedButton.icon(
                  onPressed: onSignOut,
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Sign Out'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: <Widget>[
                _StatusPill(
                  icon: Icons.person_outline_rounded,
                  label: session.userProfile?.displayName ?? 'Unknown user',
                ),
                _StatusPill(
                  icon: Icons.phone_android_rounded,
                  label: isLoadingAndroidId
                      ? 'Reading Android ID'
                      : 'Device capture ready',
                ),
                _StatusPill(
                  icon: Icons.approval_outlined,
                  label: 'Admin assignment required',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final tokens = context.tokens;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: theme.textTheme.bodyMedium?.copyWith(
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

class _ActionNotice extends StatelessWidget {
  const _ActionNotice({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: context.shellPanelMutedColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.tips_and_updates_outlined,
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'One tap enrollment',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'The app uses the detected Android ID when available, creates a verification code automatically, saves the device, and copies the enrollment details for your administrator.',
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
    );
  }
}

class _LoadingStateCard extends StatelessWidget {
  const _LoadingStateCard();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = context.theme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: <Widget>[
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
            const SizedBox(height: 16),
            Text(
              'Checking this device',
              style: theme.textTheme.titleMedium?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Please wait while we verify enrollment and warehouse access.',
              textAlign: TextAlign.center,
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

class _WaitingAssignmentCard extends StatelessWidget {
  const _WaitingAssignmentCard({required this.onReload});

  final Future<void> Function() onReload;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = context.theme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Waiting for warehouse assignment',
              style: theme.textTheme.headlineSmall?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'This device is enrolled, but it is not yet assigned to a warehouse. Please contact management, then tap reload after the assignment is ready.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onReload,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reload'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnrollmentInfoCard extends StatelessWidget {
  const _EnrollmentInfoCard({
    required this.session,
    required this.defaultDeviceName,
    required this.androidId,
    required this.isLoadingAndroidId,
  });

  final AppSessionController session;
  final String defaultDeviceName;
  final String androidId;
  final bool isLoadingAndroidId;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _ReadOnlyLine(
          label: 'Requested by',
          value: session.userProfile?.displayName ?? 'Unknown user',
        ),
        const SizedBox(height: 12),
        _ReadOnlyLine(label: 'Device name', value: defaultDeviceName),
        const SizedBox(height: 12),
        _ReadOnlyLine(
          label: 'Android ID',
          value: isLoadingAndroidId
              ? 'Reading from this device...'
              : (androidId.isEmpty
                    ? 'Will use generated verification code'
                    : androidId),
        ),
        const SizedBox(height: 12),
        _ReadOnlyLine(
          label: 'User ID',
          value: session.userProfile?.id ?? 'Unknown user id',
        ),
        const SizedBox(height: 12),
        _ReadOnlyLine(label: 'Platform', value: defaultTargetPlatform.name),
        const SizedBox(height: 12),
        _ReadOnlyLine(
          label: 'Status',
          value: 'Pending warehouse assignment',
          valueColor: context.shellPrimaryTextColor,
        ),
      ],
    );
  }
}

class _EnrollmentHeader extends StatelessWidget {
  const _EnrollmentHeader({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Enroll this device to a warehouse',
          style: theme.textTheme.headlineMedium?.copyWith(
            color: context.shellPrimaryTextColor,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Tap one button and the app will save this device and prepare the enrollment details your administrator needs.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: context.shellMutedTextColor,
          ),
        ),
      ],
    );
  }
}

class _ReadOnlyLine extends StatelessWidget {
  const _ReadOnlyLine({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 110,
              child: Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: context.shellMutedTextColor,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: valueColor ?? context.shellPrimaryTextColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 16, color: context.shellPrimaryTextColor),
            const SizedBox(width: 8),
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
