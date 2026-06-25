class ProductionOrderSummary {
  const ProductionOrderSummary({
    required this.id,
    required this.poNumber,
    required this.customerName,
    required this.priority,
    required this.status,
    required this.dueDate,
    required this.totalQuantity,
    required this.createdAt,
  });

  final String id;
  final String poNumber;
  final String customerName;
  final String priority;
  final String status;
  final DateTime dueDate;
  final int totalQuantity;
  final DateTime createdAt;

  factory ProductionOrderSummary.fromMap(Map<String, dynamic> map) {
    return ProductionOrderSummary(
      id: map['id'] as String,
      poNumber: map['po_number'] as String? ?? '',
      customerName: map['customer_name'] as String? ?? '',
      priority: map['priority'] as String? ?? 'Normal',
      status: map['status'] as String? ?? 'draft',
      dueDate: DateTime.parse(map['due_date'] as String),
      totalQuantity: map['total_quantity'] as int? ?? 0,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
