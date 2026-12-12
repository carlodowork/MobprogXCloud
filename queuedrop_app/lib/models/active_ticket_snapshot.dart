import 'dart:convert';

import 'json_helpers.dart';
import 'queue_room.dart';
import 'queue_ticket.dart';

class ActiveTicketSnapshot {
  const ActiveTicketSnapshot({
    required this.roomId,
    required this.roomName,
    required this.ticketId,
    required this.ticketNo,
    required this.status,
    this.nickname = '',
    this.serviceId,
  });

  final String roomId;
  final String roomName;
  final String ticketId;
  final int ticketNo;
  final String status;
  final String nickname;
  final String? serviceId;

  factory ActiveTicketSnapshot.from(QueueRoom room, QueueTicket ticket) {
    return ActiveTicketSnapshot(
      roomId: room.roomId,
      roomName: room.roomName,
      ticketId: ticket.ticketId,
      ticketNo: ticket.ticketNo,
      status: ticket.status,
      nickname: ticket.nickname,
      serviceId: ticket.serviceId,
    );
  }

  ActiveTicketSnapshot withTicket(QueueTicket ticket) {
    return ActiveTicketSnapshot(
      roomId: roomId,
      roomName: roomName,
      ticketId: ticketId,
      ticketNo: ticket.ticketNo > 0 ? ticket.ticketNo : ticketNo,
      status: ticket.status,
      nickname: ticket.nickname.isNotEmpty ? ticket.nickname : nickname,
      serviceId: ticket.serviceId ?? serviceId,
    );
  }

  QueueRoom toRoom() =>
      QueueRoom(roomId: roomId, roomName: roomName);

  QueueTicket toTicket() => QueueTicket(
        ticketId: ticketId,
        ticketNo: ticketNo,
        status: status,
        nickname: nickname,
        serviceId: serviceId,
      );

  String get statusLabel => toTicket().statusLabel;

  String encode() => json.encode({
        'roomId': roomId,
        'roomName': roomName,
        'ticketId': ticketId,
        'ticketNo': ticketNo,
        'status': status,
        'nickname': nickname,
        'serviceId': serviceId,
      });

  static ActiveTicketSnapshot? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = json.decode(raw);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);
      final roomId = asString(map['roomId']);
      final ticketId = asString(map['ticketId']);
      if (roomId == null || ticketId == null) return null;
      return ActiveTicketSnapshot(
        roomId: roomId,
        roomName: asString(map['roomName']) ?? 'Queue',
        ticketId: ticketId,
        ticketNo: asInt(map['ticketNo']) ?? 0,
        status: asString(map['status']) ?? 'unknown',
        nickname: asString(map['nickname']) ?? '',
        serviceId: asString(map['serviceId']),
      );
    } on FormatException {
      return null;
    }
  }
}
