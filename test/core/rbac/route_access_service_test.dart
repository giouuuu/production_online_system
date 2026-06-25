import 'package:flutter_test/flutter_test.dart';
import 'package:production_inventory_system/core/rbac/admin_route_access_dto.dart';
import 'package:production_inventory_system/core/rbac/route_access_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('RouteAccessService.getRouteAccess', () {
    test('maps successful RPC payload to typed access', () async {
      final RouteAccessService service = RouteAccessService(
        rpcInvoker: (_, {Map<String, dynamic>? params}) async =>
            <String, dynamic>{
              'can_view': true,
              'can_create': true,
              'can_update': false,
              'can_delete': false,
            },
        currentUserProvider: _fakeUser,
      );

      final AdminRouteAccessDto access = await service.getRouteAccess(
        routeLocation: '/auth/login',
        warehouseId: '3d7e3102-b94b-401d-ab7c-baf5dba14ee1',
        requiredActionPermissionKey: 'admin.users.assign_roles',
      );

      expect(access.canView, isTrue);
      expect(access.canCreate, isTrue);
      expect(access.canUpdate, isFalse);
      expect(access.canDelete, isFalse);
    });

    test('returns all-false when RPC fails', () async {
      final RouteAccessService service = RouteAccessService(
        rpcInvoker: (_, {Map<String, dynamic>? params}) async {
          throw Exception('rpc failed');
        },
        currentUserProvider: _fakeUser,
      );

      final AdminRouteAccessDto access = await service.getRouteAccess(
        routeLocation: '/auth/access-roles',
      );

      expect(access.canView, isFalse);
      expect(access.canCreate, isFalse);
      expect(access.canUpdate, isFalse);
      expect(access.canDelete, isFalse);
    });
  });

  group('RouteAccessService.resolveAllowedRouteAccess', () {
    test('resolves catalog and keeps only routes with can_view true', () async {
      final RouteAccessService service = RouteAccessService(
        rpcInvoker: (_, {Map<String, dynamic>? params}) async {
          final String route = params?['p_route_location'] as String;
          return <String, dynamic>{
            'can_view': route == '/production/orders' || route == '/auth/login',
            'can_create': false,
            'can_update': false,
            'can_delete': false,
          };
        },
        currentUserProvider: _fakeUser,
      );

      final Map<String, AdminRouteAccessDto> result = await service
          .resolveAllowedRouteAccess(
            warehouseId: '3d7e3102-b94b-401d-ab7c-baf5dba14ee1',
            force: true,
          );

      expect(result['/production/orders']?.canView, isTrue);
      expect(result['/auth/login']?.canView, isTrue);
      expect(result['/analytics/overview']?.canView, isFalse);
    });

    test(
      'recomputes when force=true (warehouse switch refresh behavior)',
      () async {
        int version = 1;
        final RouteAccessService service = RouteAccessService(
          rpcInvoker: (_, {Map<String, dynamic>? params}) async {
            return <String, dynamic>{
              'can_view': version == 1,
              'can_create': false,
              'can_update': false,
              'can_delete': false,
            };
          },
          currentUserProvider: _fakeUser,
        );

        final Map<String, AdminRouteAccessDto> first = await service
            .resolveAllowedRouteAccess(warehouseId: 'warehouse-a', force: true);
        version = 2;
        final Map<String, AdminRouteAccessDto> second = await service
            .resolveAllowedRouteAccess(warehouseId: 'warehouse-a', force: true);

        expect(first['/analytics/overview']?.canView, isTrue);
        expect(second['/analytics/overview']?.canView, isFalse);
      },
    );
  });
}

User _fakeUser() {
  return User.fromJson(<String, dynamic>{
    'id': '46f0efec-0749-48ff-80b8-1c5fa7d84f87',
    'aud': 'authenticated',
    'role': 'authenticated',
    'email': 'test@example.com',
    'created_at': '2026-01-01T00:00:00.000Z',
    'app_metadata': <String, dynamic>{},
    'user_metadata': <String, dynamic>{},
  })!;
}
