import 'package:flutter_test/flutter_test.dart';
import 'package:production_inventory_system/core/rbac/admin_route_access_dto.dart';

void main() {
  group('AdminRouteAccessDto.fromJson', () {
    test('maps snake_case payload fields', () {
      final AdminRouteAccessDto access = AdminRouteAccessDto.fromJson(
        <String, dynamic>{
          'can_view': true,
          'can_create': false,
          'can_update': true,
          'can_delete': false,
        },
      );

      expect(access.canView, isTrue);
      expect(access.canCreate, isFalse);
      expect(access.canUpdate, isTrue);
      expect(access.canDelete, isFalse);
    });
  });
}
