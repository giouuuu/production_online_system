import 'package:flutter/material.dart';
import 'package:production_inventory_system/app/theme/app_colors.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';

class BrandedLoadingIndicator extends StatelessWidget {
  const BrandedLoadingIndicator({
    this.label = 'Loading...',
    super.key,
  });

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 220),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              height: 72,
              width: 72,
              decoration: BoxDecoration(
                color: context.shellAccentColor,
                borderRadius: BorderRadius.circular(24),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: context.isDarkMode ? 0.18 : 0.08,
                    ),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Text(
                'UA',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: context.isDarkMode ? AppColors.black : AppColors.white,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                minHeight: 8,
                backgroundColor: context.shellPanelMutedColor,
                valueColor: AlwaysStoppedAnimation<Color>(
                  context.shellAccentColor,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              label,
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
