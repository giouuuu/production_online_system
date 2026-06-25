import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/app/config/app_router.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/auth/0_data/data_sources/auth_remote_data_source.dart';
import 'package:production_inventory_system/features/auth/0_data/data_sources/auth_local_data_source.dart';
import 'package:production_inventory_system/features/auth/0_data/models/remembered_auth_credentials.dart';
import 'package:production_inventory_system/features/auth/2_presentation/bloc/auth_login_bloc.dart';
import 'package:production_inventory_system/features/auth/2_presentation/bloc/auth_login_event.dart';
import 'package:production_inventory_system/features/auth/2_presentation/bloc/auth_login_state.dart';
import 'package:production_inventory_system/features/auth/2_presentation/utils/auth_post_login_navigation.dart';
import 'package:production_inventory_system/features/auth/2_presentation/widgets/auth_login_form.dart';

class AuthLoginScreenProvider extends StatelessWidget {
  const AuthLoginScreenProvider({required this.viewKey, super.key});

  final String viewKey;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<RememberedAuthCredentials?>(
      future: getIt<AuthLocalDataSource>().loadRememberedCredentials(),
      builder:
          (
            BuildContext context,
            AsyncSnapshot<RememberedAuthCredentials?> snapshot,
          ) {
            return BlocProvider<AuthLoginBloc>(
              create: (_) => getIt<AuthLoginBloc>(),
              child: AuthLoginScreen(
                viewKey: viewKey,
                rememberedCredentials: snapshot.data,
              ),
            );
          },
    );
  }
}

class AuthLoginScreen extends StatefulWidget {
  const AuthLoginScreen({
    required this.viewKey,
    this.rememberedCredentials,
    super.key,
  });

  final String viewKey;
  final RememberedAuthCredentials? rememberedCredentials;

  @override
  State<AuthLoginScreen> createState() => _AuthLoginScreenState();
}

class _AuthLoginScreenState extends State<AuthLoginScreen> {
  late Future<String> _connectionStatusFuture;

  @override
  void initState() {
    super.initState();
    _connectionStatusFuture =
        getIt<AuthRemoteDataSource>().checkConnectionStatus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final tokens = context.tokens;
    final ({String title, String description}) copy = switch (widget.viewKey) {
      'access-dashboard' => (
        title: 'Secure access',
        description: 'Sign in to review dashboards and operational controls.',
      ),
      'access-roles' => (
        title: 'Role access',
        description: 'Sign in to manage role permissions and approvals.',
      ),
      _ => (
        title: 'Welcome back',
        description:
            'Use your company credentials to continue to production and warehouse tools.',
      ),
    };

    return BlocConsumer<AuthLoginBloc, AuthLoginState>(
      listener: (BuildContext context, AuthLoginState state) {
        if (state is AuthLoginSuccessState) {
          handleAuthSuccess(
            context,
            mode: state.mode,
            usedOfflineAuth: state.usedOfflineAuth,
          );
        }
      },
      builder: (BuildContext context, AuthLoginState state) {
        final bool isLoading = state is AuthLoginLoadingState;
        final String? errorText = state is AuthLoginFailureState
            ? state.message
            : null;

        final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

        return Center(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              tokens.pagePadding,
              tokens.pagePadding,
              tokens.pagePadding,
              tokens.pagePadding + bottomInset,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    copy.title,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: context.shellPrimaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    copy.description,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: context.shellMutedTextColor,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FutureBuilder<String>(
                    future: _connectionStatusFuture,
                    builder: (
                      BuildContext context,
                      AsyncSnapshot<String> snapshot,
                    ) {
                      return AuthLoginForm(
                        isLoading: isLoading,
                        errorText: errorText,
                        connectionStatusText: snapshot.data,
                        initialEmail: widget.rememberedCredentials?.email,
                        initialPassword:
                            widget.rememberedCredentials?.password,
                        onDummyAccess: () {
                          context.go(AppRoutePaths.productionOrders);
                        },
                        onSignIn:
                            (
                              ({
                                String email,
                                String password,
                                AuthFormMode mode,
                              })
                              credentials,
                            ) {
                              setState(() {
                                _connectionStatusFuture = getIt<
                                  AuthRemoteDataSource
                                >().checkConnectionStatus();
                              });
                              context.read<AuthLoginBloc>().add(
                                AuthLoginSubmittedEvent(
                                  email: credentials.email,
                                  password: credentials.password,
                                  mode: credentials.mode,
                                ),
                              );
                            },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
