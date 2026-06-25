class WarehouseRoleSummary {
  const WarehouseRoleSummary({
    required this.id,
    required this.roleKey,
    required this.name,
    required this.description,
    required this.isActive,
  });

  final String id;
  final String roleKey;
  final String name;
  final String? description;
  final bool isActive;

  factory WarehouseRoleSummary.fromMap(Map<String, dynamic> map) {
    return WarehouseRoleSummary(
      id: map['id'] as String,
      roleKey: map['role_key'] as String,
      name: map['name'] as String,
      description: map['description'] as String?,
      isActive: map['is_active'] as bool? ?? true,
    );
  }
}
