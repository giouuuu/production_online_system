class AppMenuSummary {
  const AppMenuSummary({
    required this.moduleLabel,
    required this.menuLabel,
    required this.routeLocation,
    required this.description,
    required this.sortOrder,
  });

  final String moduleLabel;
  final String menuLabel;
  final String routeLocation;
  final String description;
  final int sortOrder;

  factory AppMenuSummary.fromMap(Map<String, dynamic> map) {
    return AppMenuSummary(
      moduleLabel: map['module_label'] as String,
      menuLabel: map['menu_label'] as String,
      routeLocation: map['route_location'] as String,
      description: map['description'] as String,
      sortOrder: map['sort_order'] as int? ?? 0,
    );
  }
}
