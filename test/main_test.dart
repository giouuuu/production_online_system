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

  testWidgets('app widget boots with a primed session', (
    WidgetTester tester,
  ) async {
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

    final AppSessionController controller = AppSessionController()
      ..setUserProfile(profile)
      ..setAvailableWarehouses(const <WarehouseSummary>[warehouse])
      ..setSelectedWarehouse(warehouse)
      ..setRouteAccessByPath(const <String, AdminRouteAccessDto>{
        AppRoutePaths.analyticsOverview: AdminRouteAccessDto(
          canView: true,
          canCreate: false,
          canUpdate: false,
          canDelete: false,
        ),
      })
      ..setAllowedRouteLocations(const <String>{
        AppRoutePaths.analyticsOverview,
      })
      ..setInitialLocation(AppRoutePaths.analyticsOverview)
      ..setSessionStatus(
        accountId: profile.id,
        isOfflineMode: false,
        lastSyncAt: DateTime(2026, 6, 17, 8, 30),
      );

    getIt.registerLazySingleton<AppSessionController>(() => controller);

    await tester.pumpWidget(const ProductionInventorySystemApp());
    await tester.pumpAndSettle();

    expect(find.text('Analytics'), findsWidgets);
    expect(find.text('Central Warehouse'), findsOneWidget);
  });
}
