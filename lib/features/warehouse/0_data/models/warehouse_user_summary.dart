class WarehouseUserSummary {
  const WarehouseUserSummary({
    required this.userId,
    required this.displayName,
    required this.email,
    required this.status,
    required this.roleNames,
    required this.warehouseRoleIds,
    required this.roleSources,
    this.joinedAt,
  });

  final String userId;
  final String displayName;
  final String email;
  final String status;
  final List<String> roleNames;
  final List<String> warehouseRoleIds;
  final List<String> roleSources;
  final DateTime? joinedAt;

  String get rolesLabel =>
      roleNames.isEmpty ? 'No roles assigned' : roleNames.join(', ');

  String get warehouseRoleIdsLabel =>
      warehouseRoleIds.isEmpty ? 'None' : warehouseRoleIds.join(', ');

  String get roleSourcesLabel =>
      roleSources.isEmpty ? 'warehouse role' : roleSources.join(', ');
}
