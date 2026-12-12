import 'branch.dart';
import 'json_helpers.dart';
import 'queue_room.dart';


class BranchLookup {
  const BranchLookup({required this.branch, required this.rooms});

  final Branch branch;
  final List<QueueRoom> rooms;


  List<QueueRoom> get activeRooms =>
      rooms.where((room) => room.isJoinable).toList();

  factory BranchLookup.fromJson(Map<String, dynamic> raw, {String joinCode = ''}) {
    final branchJson = raw['branch'] is Map
        ? Map<String, dynamic>.from(raw['branch'] as Map)
        : raw;
    final parsed = Branch.fromJson(branchJson);

    final branch = Branch(
      branchId: parsed.branchId.isNotEmpty
          ? parsed.branchId
          : asString(raw['branchId']) ?? '',
      name: parsed.name,
      joinCode: parsed.joinCode.isNotEmpty ? parsed.joinCode : joinCode,
    );

    final rawRooms = raw['rooms'] is List
        ? raw['rooms'] as List
        : raw['items'] is List
            ? raw['items'] as List
            : null;

    final List<QueueRoom> rooms;
    if (rawRooms != null) {
      rooms = rawRooms
          .whereType<Map>()
          .map((item) => QueueRoom.fromJson(Map<String, dynamic>.from(item)))
          .where((room) => room.roomId.isNotEmpty)
          .toList();
    } else {

      final legacy = QueueRoom.fromJson(raw);
      rooms = legacy.roomId.isEmpty ? const [] : [legacy];
    }
    return BranchLookup(branch: branch, rooms: rooms);
  }
}
