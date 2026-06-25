class RouteAccess {
  const RouteAccess({
    required this.canView,
    required this.canCreate,
    required this.canUpdate,
    required this.canDelete,
  });

  const RouteAccess.none()
    : canView = false,
      canCreate = false,
      canUpdate = false,
      canDelete = false;

  final bool canView;
  final bool canCreate;
  final bool canUpdate;
  final bool canDelete;

  RouteAccess merge(RouteAccess other) {
    return RouteAccess(
      canView: canView || other.canView,
      canCreate: canCreate || other.canCreate,
      canUpdate: canUpdate || other.canUpdate,
      canDelete: canDelete || other.canDelete,
    );
  }

  factory RouteAccess.fromCapabilityMap(Map<String, dynamic> map) {
    return RouteAccess(
      canView: map['can_view'] as bool? ?? map['canAccess'] as bool? ?? false,
      canCreate: map['can_create'] as bool? ?? false,
      canUpdate: map['can_update'] as bool? ?? false,
      canDelete: map['can_delete'] as bool? ?? false,
    );
  }
}

class RouteAccessDeniedException implements Exception {
  const RouteAccessDeniedException(this.message);

  final String message;

  @override
  String toString() => message;
}
