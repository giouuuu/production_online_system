import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:production_system_online/app/config/app_router.dart';
import 'package:production_system_online/app/theme/app_theme.dart';
import 'package:production_system_online/dependencies_injection.dart';
import 'package:production_system_online/features/auth/1_domain/services/auth_post_login_service.dart';
import 'package:production_system_online/features/auth/2_presentation/bloc/auth_login_bloc.dart';
import 'package:production_system_online/features/auth/2_presentation/bloc/auth_login_event.dart';
import 'package:production_system_online/features/auth/2_presentation/bloc/auth_login_state.dart';
import 'package:production_system_online/features/auth/2_presentation/widgets/auth_login_form.dart';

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

    final String nextRoute = await authPostLoginService
        .resolveNextRouteAfterAuth();
    if (!context.mounted) {
      return;
    }
    context.go(nextRoute);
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
              _EntrySignal(label: 'Online-first workflows'),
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
        ],
      ),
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
