import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/auth/2_presentation/bloc/auth_login_event.dart';
import 'package:production_inventory_system/features/auth/1_domain/services/auth_post_login_service.dart';

Future<void> continueAfterAuth(BuildContext context) async {
  try {
    final String nextRoute = await getIt<AuthPostLoginService>()
        .resolveNextRouteAfterAuth();
    if (!context.mounted) {
      return;
    }
    context.go(nextRoute);
  } catch (error) {
    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error.toString())));
  }
}

Future<void> handleAuthSuccess(
  BuildContext context, {
  required AuthFormMode mode,
  bool usedOfflineAuth = false,
}) async {
  if (usedOfflineAuth) {
    final String nextRoute = getIt<AppSessionController>().initialLocation;
    if (!context.mounted) {
      return;
    }
    context.go(nextRoute);
    return;
  }

  final AuthPostLoginService authPostLoginService =
      getIt<AuthPostLoginService>();

  if (mode == AuthFormMode.signUp && !authPostLoginService.hasActiveSession) {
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
    context.go('/auth/login');
    return;
  }

  await continueAfterAuth(context);
}
