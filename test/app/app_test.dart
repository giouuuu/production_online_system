import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:production_inventory_system/app/app.dart';
import 'package:production_inventory_system/app/config/app_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/core/rbac/admin_route_access_dto.dart';
import 'package:production_inventory_system/features/auth/0_data/models/auth_user_profile.dart';
import 'package:production_inventory_system/features/warehouse/0_data/models/warehouse_summary.dart';

void main() {
  final GetIt getIt = GetIt.instance;

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('app boots into the routed analytics shell', (
    WidgetTester tester,
  ) async {
    getIt.registerLazySingleton<AppSessionController>(
      _buildOnlineSessionController,
    );

    await tester.pumpWidget(const ProductionInventorySystemApp());
    await tester.pumpAndSettle();

    expect(find.text('Analytics'), findsWidgets);
    expect(find.text('Overview'), findsWidgets);
    expect(find.text('Central Warehouse'), findsOneWidget);
  });

  testWidgets('app shows offline banner for cached session restore', (
    WidgetTester tester,
  ) async {
    getIt.registerLazySingleton<AppSessionController>(
      _buildOfflineSessionController,
    );

    await tester.pumpWidget(const ProductionInventorySystemApp());
    await tester.pumpAndSettle();

    expect(find.textContaining('Offline mode is active'), findsOneWidget);
    expect(find.text('Central Warehouse'), findsOneWidget);
  });
}

AppSessionController _buildOnlineSessionController() {
  return _buildSessionController(isOfflineMode: false);
}

AppSessionController _buildOfflineSessionController() {
  return _buildSessionController(isOfflineMode: true);
}

AppSessionController _buildSessionController({required bool isOfflineMode}) {
  const WarehouseSummary warehouse = WarehouseSummary(
    id: 'wh-1',
    code: 'MAIN',
    name: 'Central Warehouse',
    isActive: true,
  );
  const AuthUserProfile profile = AuthUserProfile(
    id: 'user-1',
    email: 'taylor.admin@example.com',
    firstName: 'Taylor',
    middleName: null,
    lastName: 'Admin',
  );
  const AdminRouteAccessDto analyticsAccess = AdminRouteAccessDto(
    canView: true,
    canCreate: false,
    canUpdate: false,
    canDelete: false,
  );

  final AppSessionController controller = AppSessionController();
  controller.setUserProfile(profile);
  controller.setAvailableWarehouses(const <WarehouseSummary>[warehouse]);
  controller.setSelectedWarehouse(warehouse);
  controller.setRouteAccessByPath(const <String, AdminRouteAccessDto>{
    AppRoutePaths.analyticsOverview: analyticsAccess,
  });
  controller.setAllowedRouteLocations(const <String>{
    AppRoutePaths.analyticsOverview,
  });
  controller.setInitialLocation(AppRoutePaths.analyticsOverview);
  controller.setSessionStatus(
    accountId: profile.id,
    isOfflineMode: isOfflineMode,
    lastSyncAt: DateTime(2026, 6, 17, 8, 30),
  );
  return controller;
}
