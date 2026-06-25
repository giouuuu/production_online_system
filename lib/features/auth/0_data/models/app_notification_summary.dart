class AppNotificationSummary {
  const AppNotificationSummary({
    required this.id,
    required this.title,
    required this.message,
    required this.status,
    required this.notificationType,
    this.warehouseId,
    this.warehouseName,
    this.warehouseCode,
    this.warehouseRoleId,
    this.warehouseRoleName,
  });

  final String id;
  final String title;
  final String message;
  final String status;
  final String notificationType;
  final String? warehouseId;
  final String? warehouseName;
  final String? warehouseCode;
  final String? warehouseRoleId;
  final String? warehouseRoleName;

  bool get isPendingWarehouseInvite =>
      notificationType == 'warehouse_invite' && status == 'unread';
}
