import 'json_helpers.dart';

class QueueTicket {
  const QueueTicket({
    required this.ticketId,
    required this.ticketNo,
    required this.status,
    this.nickname = '',
    this.queuePosition = 0,
    this.snoozeUsed = false,
    this.stationLabel,
    this.serviceId,
    this.serviceName,
    this.peopleAhead,
  });

  static const Set<String> terminalStatuses = {
    'cancelled',
    'completed',
    'no_show',
  };

  final String ticketId;
  final int ticketNo;
  final String status;
  final String nickname;
  final int queuePosition;
  final bool snoozeUsed;
  final String? stationLabel;
  final String? serviceId;
  final String? serviceName;
  final int? peopleAhead;

  bool get isTerminal => terminalStatuses.contains(status);
  bool get isWaiting => status == 'waiting';
  bool get isCalled => status == 'called';
  bool get isServing => status == 'serving';

  String get displayName => nickname.isEmpty ? 'Guest' : nickname;

  String get statusLabel {
    switch (status) {
      case 'waiting':
        return 'Waiting';
      case 'called':
        return 'Called';
      case 'serving':
        return 'Being served';
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      case 'no_show':
        return 'No-show';
      case 'unknown':
        return 'Unknown';
      default:
        final words = status.replaceAll('_', ' ');
        return words.isEmpty
            ? 'Unknown'
            : words[0].toUpperCase() + words.substring(1);
    }
  }

  factory QueueTicket.fromJson(Map<String, dynamic> raw) {
    final data = unwrap(raw, 'ticket');
    return QueueTicket(
      ticketId: asString(data['ticketId']) ?? asString(data['id']) ?? '',
      ticketNo: asInt(data['ticketNo']) ?? 0,
      status: (asString(data['status']) ?? 'unknown').toLowerCase(),
      nickname: asString(data['nickname']) ?? '',
      queuePosition: asInt(data['queuePosition']) ?? 0,
      snoozeUsed: asBool(data['snoozeUsed']) ?? false,
      stationLabel: asString(data['stationLabel']),
      serviceId: asString(data['serviceId']),
      serviceName: asString(data['serviceName']),
      peopleAhead: asInt(data['peopleAhead']),
    );
  }
}
