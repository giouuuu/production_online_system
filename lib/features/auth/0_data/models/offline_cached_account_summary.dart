class OfflineCachedAccountSummary {
  const OfflineCachedAccountSummary({
    required this.accountId,
    required this.displayName,
    required this.initials,
    required this.email,
    required this.lastSyncedAt,
    required this.selectedWarehouseName,
    required this.hasSelectedWarehouse,
    required this.hasPin,
  });

  final String accountId;
  final String displayName;
  final String initials;
  final String? email;
  final DateTime? lastSyncedAt;
  final String? selectedWarehouseName;
  final bool hasSelectedWarehouse;
  final bool hasPin;
}
