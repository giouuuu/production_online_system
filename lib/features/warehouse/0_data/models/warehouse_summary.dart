class WarehouseSummary {
  const WarehouseSummary({
    required this.id,
    required this.code,
    required this.name,
    required this.isActive,
    this.membershipStatus = 'active',
  });

  final String id;
  final String code;
  final String name;
  final bool isActive;
  final String membershipStatus;

  bool get isInvited => membershipStatus == 'invited';
  bool get canEnter => membershipStatus == 'active';

  factory WarehouseSummary.fromMap(Map<String, dynamic> map) {
    return WarehouseSummary(
      id: map['id'] as String,
      code: map['code'] as String,
      name: map['name'] as String,
      isActive: map['is_active'] as bool? ?? true,
      membershipStatus: map['membership_status'] as String? ?? 'active',
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'code': code,
      'name': name,
      'is_active': isActive,
      'membership_status': membershipStatus,
    };
  }
}
