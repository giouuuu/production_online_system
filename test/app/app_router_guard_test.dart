import 'package:flutter_test/flutter_test.dart';
import 'package:production_inventory_system/app/config/app_router.dart';

void main() {
  test('resolveAccessibleShellLocation falls back when no allowed routes', () {
    final String route = AppRouter.resolveAccessibleShellLocation(
      <String>{},
      fallback: AppRoutePaths.authForbidden,
    );

    expect(route, AppRoutePaths.authForbidden);
  });
}
