class WarehouseRoleMenuAccess {
  const WarehouseRoleMenuAccess({
    required this.routeLocation,
    required this.canAccess,
  });

  final String routeLocation;
  final bool canAccess;

  factory WarehouseRoleMenuAccess.fromMap(Map<String, dynamic> map) {
    return WarehouseRoleMenuAccess(
      routeLocation: map['route_location'] as String,
      canAccess: map['can_access'] as bool? ?? true,
    );
  }
}
