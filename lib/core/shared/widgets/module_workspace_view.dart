import 'package:flutter/material.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';

class WorkspaceMetric {
  const WorkspaceMetric({
    required this.label,
    required this.value,
    required this.changeLabel,
  });

  final String label;
  final String value;
  final String changeLabel;
}

class WorkspaceCollection {
  const WorkspaceCollection({
    required this.title,
    required this.description,
    required this.items,
  });

  final String title;
  final String description;
  final List<String> items;
}

class ModuleWorkspaceContent {
  const ModuleWorkspaceContent({
    required this.badge,
    required this.title,
    required this.description,
    required this.metrics,
    required this.leftCollection,
    required this.rightCollection,
  });

  final String badge;
  final String title;
  final String description;
  final List<WorkspaceMetric> metrics;
  final WorkspaceCollection leftCollection;
  final WorkspaceCollection rightCollection;
}

class ModuleWorkspaceView extends StatelessWidget {
  const ModuleWorkspaceView({required this.content, super.key});

  final ModuleWorkspaceContent content;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final bool isMobile = MediaQuery.sizeOf(context).width < 900;

    return SingleChildScrollView(
      padding: EdgeInsets.all(tokens.pagePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _HeroSection(
            badge: content.badge,
            title: content.title,
            description: content.description,
          ),
          SizedBox(height: tokens.sectionGap),
          if (isMobile)
            Column(
              children: content.metrics
                  .map(
                    (WorkspaceMetric metric) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _MetricCard(metric: metric),
                    ),
                  )
                  .toList(),
            )
          else
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: content.metrics
                  .map(
                    (WorkspaceMetric metric) => SizedBox(
                      width: 220,
                      child: _MetricCard(metric: metric),
                    ),
                  )
                  .toList(),
            ),
          SizedBox(height: tokens.sectionGap),
          if (isMobile)
            Column(
              children: <Widget>[
                _CollectionPanel(collection: content.leftCollection),
                const SizedBox(height: 16),
                _CollectionPanel(collection: content.rightCollection),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: _CollectionPanel(collection: content.leftCollection),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _CollectionPanel(collection: content.rightCollection),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _HeroSection extends StatelessWidget {
  const _HeroSection({
    required this.badge,
    required this.title,
    required this.description,
  });

  final String badge;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final tokens = context.tokens;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        gradient: context.tokens.heroGradient,
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: context.shellPanelMutedColor,
              borderRadius: BorderRadius.circular(tokens.pillRadius),
              border: Border.all(color: context.shellBorderColor),
            ),
            child: Text(
              badge,
              style: theme.textTheme.labelLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: theme.textTheme.displaySmall?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            description,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.metric});

  final WorkspaceMetric metric;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              metric.label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.shellSoftTextColor,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              metric.value,
              style: theme.textTheme.headlineMedium?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              metric.changeLabel,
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

class _CollectionPanel extends StatelessWidget {
  const _CollectionPanel({required this.collection});

  final WorkspaceCollection collection;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.shellPanelMutedColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              collection.title,
              style: theme.textTheme.titleLarge?.copyWith(
                color: context.shellPrimaryTextColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              collection.description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.shellMutedTextColor,
              ),
            ),
            const SizedBox(height: 18),
            ...collection.items.map(
              (String item) => Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: context.shellPanelColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.shellBorderColor),
                ),
                child: Text(
                  item,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: context.shellPrimaryTextColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
