class ProductionItemTimelineEvent {
  const ProductionItemTimelineEvent({
    required this.id,
    required this.fromStageCode,
    required this.fromStageName,
    required this.toStageCode,
    required this.toStageName,
    required this.eventType,
    required this.eventResult,
    required this.reason,
    required this.createdAt,
  });

  final String id;
  final String? fromStageCode;
  final String? fromStageName;
  final String? toStageCode;
  final String? toStageName;
  final String eventType;
  final String? eventResult;
  final String? reason;
  final DateTime? createdAt;
}
