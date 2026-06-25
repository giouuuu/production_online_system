import 'package:flutter/material.dart';
import 'package:production_inventory_system/app/config/app_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_colors.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/production/1_domain/services/production_sync_coordinator.dart';
import 'package:production_inventory_system/features/transfer/1_domain/services/transfer_sync_coordinator.dart';

class ProductionInventorySystemTheme extends InheritedWidget {
  const ProductionInventorySystemTheme({
    required this.themeMode,
    required this.onToggleTheme,
    required super.child,
    super.key,
  });

  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;

  static ProductionInventorySystemTheme of(BuildContext context) {
    final ProductionInventorySystemTheme? result = context
        .dependOnInheritedWidgetOfExactType<ProductionInventorySystemTheme>();
    assert(
      result != null,
      'No ProductionInventorySystemTheme found in context.',
    );
    return result!;
  }

  bool get isDarkMode => themeMode == ThemeMode.dark;

  @override
  bool updateShouldNotify(ProductionInventorySystemTheme oldWidget) {
    return oldWidget.themeMode != themeMode;
  }
}

class ProductionInventorySystemApp extends StatefulWidget {
  const ProductionInventorySystemApp({super.key});

  @override
  State<ProductionInventorySystemApp> createState() =>
      _ProductionInventorySystemAppState();
}

class _ProductionInventorySystemAppState
    extends State<ProductionInventorySystemApp> {
  ThemeMode _themeMode = ThemeMode.dark;
  late final AppSessionController _sessionController;
  late final RouterConfig<Object> _routerConfig;
  late final ProductionSyncCoordinator _productionSyncCoordinator;
  late final TransferSyncCoordinator _transferSyncCoordinator;

  @override
  void initState() {
    super.initState();
    _sessionController = getIt<AppSessionController>();
    _routerConfig = AppRouter.createRouter(_sessionController);
    _productionSyncCoordinator = getIt<ProductionSyncCoordinator>()..start();
    _transferSyncCoordinator = getIt<TransferSyncCoordinator>()..start();
  }

  @override
  void dispose() {
    _transferSyncCoordinator.dispose();
    _productionSyncCoordinator.dispose();
    super.dispose();
  }

  void _toggleTheme() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.dark
          ? ThemeMode.light
          : ThemeMode.dark;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ProductionInventorySystemTheme(
      themeMode: _themeMode,
      onToggleTheme: _toggleTheme,
      child: AppSessionScope(
        controller: _sessionController,
        child: MaterialApp.router(
          title: 'UA Production and Inventory System',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: _themeMode,
          routerConfig: _routerConfig,
          builder: (BuildContext context, Widget? child) {
            return AnimatedBuilder(
              animation: _sessionController,
              builder: (BuildContext context, _) {
                final bool showBlockingDialog =
                    _sessionController.isSwitchingWarehouse ||
                    _sessionController.isProductionSyncInProgress;
                final bool isSyncing =
                    _sessionController.isProductionSyncInProgress;
                final String blockingLabel = isSyncing
                    ? (_sessionController.productionSyncMessage ??
                          'Syncing production data...')
                    : _sessionController.switchingWarehouseLabel;

                return Stack(
                  children: <Widget>[
                    if (child != null) child,
                    if (showBlockingDialog)
                      Positioned.fill(
                        child: IgnorePointer(
                          ignoring: false,
                          child: ColoredBox(
                            color: Colors.black.withValues(alpha: 0.46),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 300,
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                    ),
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: context.shellPanelColor,
                                      borderRadius: BorderRadius.circular(28),
                                      border: Border.all(
                                        color: context.shellBorderColor,
                                      ),
                                      boxShadow: <BoxShadow>[
                                        BoxShadow(
                                          color: context
                                              .theme
                                              .colorScheme
                                              .shadow
                                              .withValues(alpha: 0.16),
                                          blurRadius: 24,
                                          offset: const Offset(0, 12),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Row(
                                          children: <Widget>[
                                            Container(
                                              width: 46,
                                              height: 46,
                                              decoration: BoxDecoration(
                                                color: context.shellAccentColor,
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                              child: Center(
                                                child: isSyncing
                                                    ? SizedBox(
                                                        width: 18,
                                                        height: 18,
                                                        child:
                                                            CircularProgressIndicator(
                                                              strokeWidth: 2.2,
                                                              color:
                                                                  context
                                                                      .isDarkMode
                                                                  ? AppColors
                                                                        .black
                                                                  : AppColors
                                                                        .white,
                                                            ),
                                                      )
                                                    : Icon(
                                                        Icons.warehouse_rounded,
                                                        color:
                                                            context.isDarkMode
                                                            ? AppColors.black
                                                            : AppColors.white,
                                                      ),
                                              ),
                                            ),
                                            const SizedBox(width: 14),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: <Widget>[
                                                  Text(
                                                    isSyncing
                                                        ? 'Syncing Device'
                                                        : 'Switching Warehouse',
                                                    style: context
                                                        .theme
                                                        .textTheme
                                                        .titleMedium
                                                        ?.copyWith(
                                                          color: context
                                                              .shellPrimaryTextColor,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    isSyncing
                                                        ? 'Please keep this screen open.'
                                                        : 'Loading the next workspace.',
                                                    style: context
                                                        .theme
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color: context
                                                              .shellMutedTextColor,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 16),
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          child: LinearProgressIndicator(
                                            minHeight: 8,
                                            backgroundColor:
                                                context.shellPanelMutedColor,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  context.shellAccentColor,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          blockingLabel,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color:
                                                    context.shellMutedTextColor,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
