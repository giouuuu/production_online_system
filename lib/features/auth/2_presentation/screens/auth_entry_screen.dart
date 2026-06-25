import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:production_inventory_system/app/config/app_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/auth/0_data/models/offline_cached_account_summary.dart';
import 'package:production_inventory_system/features/auth/1_domain/services/auth_post_login_service.dart';
import 'package:production_inventory_system/features/auth/2_presentation/bloc/auth_login_bloc.dart';
import 'package:production_inventory_system/features/auth/2_presentation/bloc/auth_login_event.dart';
import 'package:production_inventory_system/features/auth/2_presentation/bloc/auth_login_state.dart';
import 'package:production_inventory_system/features/auth/2_presentation/widgets/auth_login_form.dart';

class AuthEntryScreenProvider extends StatelessWidget {
  const AuthEntryScreenProvider({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AuthLoginBloc>(
      create: (_) => getIt<AuthLoginBloc>(),
      child: const AuthEntryScreen(),
    );
  }
}

class AuthEntryScreen extends StatelessWidget {
  const AuthEntryScreen({super.key});

  Future<void> _handleAuthSuccess(
    BuildContext context,
    AuthLoginSuccessState state,
  ) async {
    if (state.usedOfflineAuth) {
      final String nextRoute = getIt<AppSessionController>().initialLocation;
      if (!context.mounted) {
        return;
      }
      context.go(nextRoute);
      return;
    }

    final AuthPostLoginService authPostLoginService =
        getIt<AuthPostLoginService>();

    if (state.mode == AuthFormMode.signUp &&
        !authPostLoginService.hasActiveSession) {
      if (!context.mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account created. If email confirmation is enabled, verify your email and then sign in.',
          ),
        ),
      );
      context.go(AppRoutePaths.entryLogin);
      return;
    }

    if (state.mode == AuthFormMode.signIn) {
      final String? accountId =
          authPostLoginService.currentAuthenticatedAccountId;
      if (accountId != null &&
          accountId.isNotEmpty &&
          !await authPostLoginService.hasPinForAccount(accountId) &&
          context.mounted) {
        final String? pin = await _openPinScreen(
          context,
          title: 'Create Account PIN',
          subtitle:
              'Set a 4-digit PIN for quick account switching on this device.',
          mode: _PinRouteMode.create,
          allowSkip: true,
        );
        if (pin != null) {
          await authPostLoginService.savePinForAccount(
            accountId: accountId,
            pin: pin,
          );
        }
      }
    }

    final String nextRoute = await authPostLoginService
        .resolveNextRouteAfterAuth();
    if (!context.mounted) {
      return;
    }

    if (!context.mounted) {
      return;
    }
    context.go(nextRoute);
  }

  Future<String?> _openPinScreen(
    BuildContext context, {
    required String title,
    required String subtitle,
    required _PinRouteMode mode,
    bool allowSkip = false,
  }) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        fullscreenDialog: true,
        builder: (_) => _AccountPinRouteScreen(
          title: title,
          subtitle: subtitle,
          mode: mode,
          allowSkip: allowSkip,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final bool isWide = MediaQuery.sizeOf(context).width >= 1100;

    return BlocConsumer<AuthLoginBloc, AuthLoginState>(
      listener: (BuildContext context, AuthLoginState state) {
        if (state is AuthLoginSuccessState) {
          _handleAuthSuccess(context, state);
        }
      },
      builder: (BuildContext context, AuthLoginState state) {
        final bool isLoading = state is AuthLoginLoadingState;
        final String? errorText = state is AuthLoginFailureState
            ? state.message
            : null;

        return Scaffold(
          backgroundColor: context.shellScaffoldColor,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double bottomInset = MediaQuery.viewInsetsOf(
                  context,
                ).bottom;

                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    tokens.pagePadding,
                    tokens.pagePadding,
                    tokens.pagePadding,
                    tokens.pagePadding + bottomInset,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                      maxWidth: 1360,
                    ),
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: context.tokens.heroGradient,
                          borderRadius: BorderRadius.circular(
                            tokens.cardRadius + 8,
                          ),
                          border: Border.all(color: context.shellBorderColor),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: isWide
                              ? Row(
                                  children: <Widget>[
                                    Expanded(child: _EntryHero()),
                                    const SizedBox(width: 24),
                                    Expanded(
                                      child: _EntryLoginPanel(
                                        isLoading: isLoading,
                                        errorText: errorText,
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    const _EntryHero(),
                                    const SizedBox(height: 24),
                                    _EntryLoginPanel(
                                      isLoading: isLoading,
                                      errorText: errorText,
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _EntryHero extends StatelessWidget {
  const _EntryHero();

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final tokens = context.tokens;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: context.shellPanelMutedColor,
              borderRadius: BorderRadius.circular(tokens.pillRadius),
              border: Border.all(color: context.shellBorderColor),
            ),
            child: Text(
              'UA Production and Inventory System',
              style: theme.textTheme.labelLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'One secure entry point for MES and WMS control.',
            style: theme.textTheme.displaySmall?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Sign in first, then move into production, inventory, warehouse, and stain workspaces from the routed shell.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: const <Widget>[
              _EntrySignal(label: 'Role-based access'),
              _EntrySignal(label: 'Scan-first workflows'),
              _EntrySignal(label: 'Offline-ready shell'),
            ],
          ),
        ],
      ),
    );
  }
}

class _EntryLoginPanel extends StatelessWidget {
  const _EntryLoginPanel({required this.isLoading, required this.errorText});

  final bool isLoading;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AuthLoginForm(
            isLoading: isLoading,
            errorText: errorText,
            onDummyAccess: () {
              context.go(AppRoutePaths.productionOrders);
            },
            onSignIn:
                (
                  ({String email, String password, AuthFormMode mode})
                  credentials,
                ) {
                  context.read<AuthLoginBloc>().add(
                    AuthLoginSubmittedEvent(
                      email: credentials.email,
                      password: credentials.password,
                      mode: credentials.mode,
                    ),
                  );
                },
          ),
          const SizedBox(height: 18),
          const _OfflineAccountSection(),
        ],
      ),
    );
  }
}

class _OfflineAccountSection extends StatelessWidget {
  const _OfflineAccountSection();

  Future<void> _signInWithPin(
    BuildContext context,
    OfflineCachedAccountSummary account,
  ) async {
    final String? pin = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        fullscreenDialog: true,
        builder: (_) => _AccountPinRouteScreen(
          title: account.displayName,
          subtitle: account.email?.trim().isNotEmpty ?? false
              ? account.email!
              : 'Enter the PIN for this cached account.',
          mode: _PinRouteMode.unlock,
        ),
      ),
    );
    if (!context.mounted || pin == null) {
      return;
    }

    try {
      await getIt<AuthPostLoginService>().signInWithCachedAccountPin(
        accountId: account.accountId,
        pin: pin,
      );
      if (!context.mounted) {
        return;
      }
      final AppSessionController session = AppSessionScope.of(context);
      context.go(session.initialLocation);
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return FutureBuilder<List<OfflineCachedAccountSummary>>(
      future: getIt<AuthPostLoginService>().loadCachedAccounts(),
      builder:
          (
            BuildContext context,
            AsyncSnapshot<List<OfflineCachedAccountSummary>> snapshot,
          ) {
            final List<OfflineCachedAccountSummary> accounts =
                snapshot.data ?? const <OfflineCachedAccountSummary>[];

            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: context.shellPanelMutedColor,
                borderRadius: BorderRadius.circular(context.tokens.cardRadius),
                border: Border.all(color: context.shellBorderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Offline Account Access',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Previously signed-in accounts can reopen the app offline on this device. First-time sign in still needs internet.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: context.shellMutedTextColor,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Center(child: CircularProgressIndicator())
                  else if (accounts.isEmpty)
                    Text(
                      'No offline-capable accounts have been cached yet.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: context.shellMutedTextColor,
                      ),
                    )
                  else
                    ...accounts.map(
                      (OfflineCachedAccountSummary account) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: OutlinedButton(
                          onPressed: account.hasSelectedWarehouse
                              ? (account.hasPin
                                    ? () => _signInWithPin(context, account)
                                    : () {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Sign in online once and save a PIN for this account first.',
                                            ),
                                          ),
                                        );
                                      })
                              : null,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.all(14),
                            alignment: Alignment.centerLeft,
                          ),
                          child: Row(
                            children: <Widget>[
                              CircleAvatar(child: Text(account.initials)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(account.displayName),
                                    const SizedBox(height: 4),
                                    Text(
                                      account.hasSelectedWarehouse
                                          ? '${account.selectedWarehouseName ?? 'No warehouse selected'} • ${account.hasPin ? 'PIN ready' : 'PIN not set'} • Last sync ${account.lastSyncedAt?.toLocal() ?? 'unknown'}'
                                          : 'Profile cached, but no warehouse snapshot is ready yet.',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: context.shellMutedTextColor,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Icon(Icons.arrow_forward_rounded),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
    );
  }
}

class _EntrySignal extends StatelessWidget {
  const _EntrySignal({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelLarge?.copyWith(
          color: context.shellPrimaryTextColor,
        ),
      ),
    );
  }
}

enum _PinRouteMode { create, unlock }

class _AccountPinRouteScreen extends StatefulWidget {
  const _AccountPinRouteScreen({
    required this.title,
    required this.subtitle,
    required this.mode,
    this.allowSkip = false,
  });

  final String title;
  final String subtitle;
  final _PinRouteMode mode;
  final bool allowSkip;

  @override
  State<_AccountPinRouteScreen> createState() => _AccountPinRouteScreenState();
}

class _AccountPinRouteScreenState extends State<_AccountPinRouteScreen> {
  static const int _pinLength = 4;

  String _digits = '';
  String? _firstPin;
  String? _errorText;
  bool _isCompleting = false;

  bool get _isCreateMode => widget.mode == _PinRouteMode.create;
  bool get _isConfirming => _isCreateMode && _firstPin != null;

  String get _headline {
    if (!_isCreateMode) {
      return 'Enter PIN';
    }
    return _isConfirming ? 'Confirm PIN' : 'Create PIN';
  }

  String get _supportText {
    if (!_isCreateMode) {
      return widget.subtitle;
    }
    return _isConfirming
        ? 'Enter the same 4-digit PIN again to finish setup.'
        : widget.subtitle;
  }

  void _appendDigit(String digit) {
    if (_isCompleting || _digits.length >= _pinLength) {
      return;
    }

    setState(() {
      _digits = '$_digits$digit';
      _errorText = null;
    });

    if (_digits.length == _pinLength) {
      _completeEntry();
    }
  }

  void _removeDigit() {
    if (_isCompleting || _digits.isEmpty) {
      return;
    }

    setState(() {
      _digits = _digits.substring(0, _digits.length - 1);
      _errorText = null;
    });
  }

  Future<void> _completeEntry() async {
    if (_isCompleting || _digits.length != _pinLength) {
      return;
    }

    if (!_isCreateMode) {
      Navigator.of(context).pop(_digits);
      return;
    }

    if (_firstPin == null) {
      setState(() {
        _firstPin = _digits;
        _digits = '';
        _errorText = null;
      });
      return;
    }

    if (_firstPin != _digits) {
      setState(() {
        _firstPin = null;
        _digits = '';
        _errorText = 'PIN entries did not match. Please try again.';
      });
      return;
    }

    setState(() {
      _isCompleting = true;
    });
    Navigator.of(context).pop(_digits);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Scaffold(
      backgroundColor: context.shellScaffoldColor,
      appBar: AppBar(
        title: Text(widget.title),
        actions: <Widget>[
          if (widget.allowSkip)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Skip'),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    _headline,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _supportText,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: context.shellMutedTextColor,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List<Widget>.generate(
                      _pinLength,
                      (int index) => Container(
                        width: 18,
                        height: 18,
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: index < _digits.length
                              ? context.shellPrimaryTextColor
                              : context.shellPanelMutedColor,
                          border: Border.all(color: context.shellBorderColor),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 24,
                    child: _errorText == null
                        ? null
                        : Text(
                            _errorText!,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: GridView.count(
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 3,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 1.25,
                      children: <Widget>[
                        for (final String digit in <String>[
                          '1',
                          '2',
                          '3',
                          '4',
                          '5',
                          '6',
                          '7',
                          '8',
                          '9',
                        ])
                          _PinPadButton(
                            label: digit,
                            onPressed: () => _appendDigit(digit),
                          ),
                        const SizedBox.shrink(),
                        _PinPadButton(
                          label: '0',
                          onPressed: () => _appendDigit('0'),
                        ),
                        _PinPadButton(
                          icon: Icons.backspace_outlined,
                          onPressed: _removeDigit,
                        ),
                      ],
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

class _PinPadButton extends StatelessWidget {
  const _PinPadButton({this.label, this.icon, required this.onPressed})
    : assert(label != null || icon != null);

  final String? label;
  final IconData? icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Material(
      color: context.shellPanelColor,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: context.shellBorderColor),
          ),
          child: Center(
            child: label != null
                ? Text(
                    label!,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  )
                : Icon(icon, color: context.shellPrimaryTextColor, size: 28),
          ),
        ),
      ),
    );
  }
}
