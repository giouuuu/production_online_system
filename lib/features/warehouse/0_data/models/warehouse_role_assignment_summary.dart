class WarehouseRoleAssignmentSummary {
  const WarehouseRoleAssignmentSummary({
    required this.assignmentId,
    required this.userId,
    required this.displayName,
    required this.isActive,
  });

  final String assignmentId;
  final String userId;
  final String displayName;
  final bool isActive;

  factory WarehouseRoleAssignmentSummary.fromMap(
    Map<String, dynamic> map, {
    required String displayName,
  }) {
    return WarehouseRoleAssignmentSummary(
      assignmentId: map['id'] as String,
      userId: map['user_id'] as String,
      displayName: displayName,
      isActive: map['is_active'] as bool? ?? true,
    );
  }
}
