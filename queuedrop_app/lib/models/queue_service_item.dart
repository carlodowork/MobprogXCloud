import 'json_helpers.dart';

class QueueServiceItem {
  const QueueServiceItem({
    required this.serviceId,
    required this.name,
    this.averageDurationMinutes,
    this.active = true,
  });

  final String serviceId;
  final String name;
  final int? averageDurationMinutes;
  final bool active;

  factory QueueServiceItem.fromJson(Map<String, dynamic> json) {
    return QueueServiceItem(
      serviceId: asString(json['serviceId']) ?? asString(json['id']) ?? '',
      name: asString(json['name']) ?? 'Service',
      averageDurationMinutes: asInt(json['averageDurationMinutes']),
      active: asBool(json['active']) ?? true,
    );
  }
}
