import 'package:flutter/material.dart';
import 'package:production_inventory_system/app/theme/app_colors.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/features/auth/2_presentation/widgets/auth_login_form.dart';

class AuthLoginPage extends StatelessWidget {
  const AuthLoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final tokens = context.tokens;
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.black,
              borderRadius: BorderRadius.circular(tokens.cardRadius + 8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.charcoal,
                    borderRadius: BorderRadius.circular(tokens.pillRadius),
                    border: Border.all(color: AppColors.graphite),
                  ),
                  child: Text(
                    'Secure Access',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: AppColors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Sign in to the factory floor',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: AppColors.white,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Use your employee ID, line PIN, or badge scan to unlock MES and WMS actions.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: AppColors.silver,
                  ),
                ),
                const SizedBox(height: 20),
                const Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    _SignalPill(
                      icon: Icons.badge_outlined,
                      label: 'Badge Ready',
                    ),
                    _SignalPill(
                      icon: Icons.lock_outline_rounded,
                      label: 'PIN Login',
                    ),
                    _SignalPill(
                      icon: Icons.cloud_done_outlined,
                      label: 'Offline Queue Ready',
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: tokens.sectionGap),
          Text('Login', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          Text(
            'Choose the fastest secure path for operators, supervisors, and warehouse staff.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          const AuthLoginForm(),
        ],
      ),
    );
  }
}

class _SignalPill extends StatelessWidget {
  const _SignalPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.charcoal,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.graphite),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 18, color: AppColors.white),
          const SizedBox(width: 8),
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(color: AppColors.white),
          ),
        ],
      ),
    );
  }
}
