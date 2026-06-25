class AdminRouteAccessDto {
  const AdminRouteAccessDto({
    required this.canView,
    required this.canCreate,
    required this.canUpdate,
    required this.canDelete,
  });

  const AdminRouteAccessDto.none()
    : canView = false,
      canCreate = false,
      canUpdate = false,
      canDelete = false;

  final bool canView;
  final bool canCreate;
  final bool canUpdate;
  final bool canDelete;

  factory AdminRouteAccessDto.fromJson(Map<String, dynamic> json) {
    return AdminRouteAccessDto(
      canView: _boolValue(json['can_view']),
      canCreate: _boolValue(json['can_create']),
      canUpdate: _boolValue(json['can_update']),
      canDelete: _boolValue(json['can_delete']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'can_view': canView,
      'can_create': canCreate,
      'can_update': canUpdate,
      'can_delete': canDelete,
    };
  }

  static bool _boolValue(dynamic value) => value is bool ? value : false;
}
