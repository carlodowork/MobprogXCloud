import 'json_helpers.dart';

class QueueRoom {
  const QueueRoom({
    required this.roomId,
    required this.roomName,
    this.branchId = '',
    this.status = 'active',
    this.nowServing,
    this.waitingCount = 0,
  });

  final String roomId;
  final String roomName;
  final String branchId;
  final String status;
  final dynamic nowServing;
  final int waitingCount;

  factory QueueRoom.fromJson(Map<String, dynamic> raw) {
    final json = unwrap(raw, 'room');
    return QueueRoom(
      roomId: asString(json['roomId']) ?? asString(json['id']) ?? '',
      roomName: asString(json['roomName']) ?? asString(json['name']) ?? 'Queue',
      branchId: asString(json['branchId']) ?? '',
      status: asString(json['status']) ?? asString(json['roomStatus']) ?? 'active',
      nowServing: json['nowServing'],
      waitingCount: asInt(json['waitingCount']) ?? 0,
    );
  }

  QueueRoom mergedWith(QueueRoom other) {
    return QueueRoom(
      roomId: roomId,
      roomName: roomName,
      branchId: branchId.isNotEmpty ? branchId : other.branchId,
      status: status,
      nowServing: other.nowServing ?? nowServing,
      waitingCount: waitingCount != 0 ? waitingCount : other.waitingCount,
    );
  }

  static const Set<String> _closedStatuses = {
    'inactive',
    'closed',
    'archived',
    'deleted',
    'disabled',
  };

  /// Rooms never carry their own join code; the branch does.
  bool get isJoinable => !_closedStatuses.contains(status.toLowerCase());
}
