import 'branch.dart';
import 'json_helpers.dart';
import 'queue_room.dart';
import 'queue_service_item.dart';


class OwnerRoom {
  const OwnerRoom({required this.room, this.services = const []});

  final QueueRoom room;
  final List<QueueServiceItem> services;
}

class OwnerProfile {
  const OwnerProfile({
    required this.businessName,
    required this.branch,
    required this.rooms,
  });

  final String businessName;
  final Branch? branch;
  final List<OwnerRoom> rooms;

  List<QueueRoom> get queueRooms => rooms.map((r) => r.room).toList();

  factory OwnerProfile.fromJson(Map<String, dynamic> json) {
    final business =
        json['business'] is Map ? Map<String, dynamic>.from(json['business'] as Map) : const <String, dynamic>{};

    final rawRooms = <Map<String, dynamic>>[];
    if (json['rooms'] is List) {
      for (final item in json['rooms'] as List) {
        if (item is Map) rawRooms.add(Map<String, dynamic>.from(item));
      }
    } else if (json['room'] is Map && (json['room'] as Map).isNotEmpty) {
      final legacy = Map<String, dynamic>.from(json['room'] as Map);
      if (legacy['services'] is! List && json['services'] is List) {
        legacy['services'] = json['services'];
      }
      rawRooms.add(legacy);
    }

    final rooms = <OwnerRoom>[];
    for (final raw in rawRooms) {
      final room = QueueRoom.fromJson(raw);
      if (room.roomId.isEmpty) continue;
      final services = <QueueServiceItem>[];
      if (raw['services'] is List) {
        for (final s in raw['services'] as List) {
          if (s is Map) services.add(QueueServiceItem.fromJson(Map<String, dynamic>.from(s)));
        }
      }
      rooms.add(OwnerRoom(room: room, services: services));
    }

    Branch? branch;
    if (json['branch'] is Map) {
      final parsed = Branch.fromJson(Map<String, dynamic>.from(json['branch'] as Map));
      var joinCode = parsed.joinCode;
      // Legacy fallback: older responses only carried the code on the room.
      if (joinCode.isEmpty && rawRooms.isNotEmpty) {
        joinCode = asString(rawRooms.first['joinCode']) ?? '';
      }
      branch = Branch(branchId: parsed.branchId, name: parsed.name, joinCode: joinCode);
    }

    return OwnerProfile(
      businessName: asString(business['businessName']) ?? '',
      branch: branch,
      rooms: rooms,
    );
  }
}

class OnboardingResult {
  const OnboardingResult({
    required this.branchName,
    required this.joinCode,
    required this.requiresTokenRefresh,
  });

  final String branchName;
  final String joinCode;
  final bool requiresTokenRefresh;

  factory OnboardingResult.fromJson(Map<String, dynamic> json) {
    final business =
        json['business'] is Map ? Map<String, dynamic>.from(json['business'] as Map) : const <String, dynamic>{};
    final branch =
        json['branch'] is Map ? Map<String, dynamic>.from(json['branch'] as Map) : const <String, dynamic>{};
    final code = json['joinCode'] ?? business['joinCode'] ?? branch['joinCode'];
    return OnboardingResult(
      branchName: asString(branch['name']) ??
          asString(branch['branchName']) ??
          asString(business['branchName']) ??
          'Branch',
      joinCode: code is num ? code.toInt().toString().padLeft(6, '0') : (asString(code) ?? ''),
      requiresTokenRefresh: asBool(json['requiresTokenRefresh']) ?? false,
    );
  }
}
