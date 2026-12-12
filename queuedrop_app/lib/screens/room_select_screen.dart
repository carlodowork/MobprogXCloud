import 'package:flutter/material.dart';

import '../models/branch.dart';
import '../models/queue_room.dart';
import '../service/queuedrop_api_service.dart';
import '../widgets/qd_widgets.dart';
import 'join_confirm_screen.dart';
import 'service_select_screen.dart';


class RoomSelectScreen extends StatefulWidget {
  const RoomSelectScreen({
    super.key,
    required this.branch,
    required this.rooms,
    required this.apiService,
  });

  final Branch branch;
  final List<QueueRoom> rooms;
  final QueueDropApiService apiService;

  @override
  State<RoomSelectScreen> createState() => _RoomSelectScreenState();
}

class _RoomSelectScreenState extends State<RoomSelectScreen> {
  String? _loadingRoomId;

  Future<void> _openRoom(QueueRoom room) async {
    if (_loadingRoomId != null) return;
    setState(() => _loadingRoomId = room.roomId);
    try {
      final services = (await widget.apiService.getRoomServices(room.roomId))
          .where((s) => s.active && s.serviceId.isNotEmpty)
          .toList();
      if (!mounted) return;
      if (services.isEmpty) {
        await showNotice(
          context,
          title: 'No services available',
          message: '${room.roomName} does not have any active services right now.',
        );
        return;
      }
      // One service: skip the service list and go straight to confirmation.
      final joined = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => services.length == 1
              ? JoinConfirmScreen(
                  room: room,
                  service: services.first,
                  apiService: widget.apiService,
                  branchName: widget.branch.name,
                )
              : ServiceSelectScreen(
                  room: room,
                  services: services,
                  apiService: widget.apiService,
                  branchName: widget.branch.name,
                ),
        ),
      );
      if (joined == true && mounted) Navigator.pop(context, true);
    } on QueueDropApiException catch (e) {
      if (mounted) {
        await showNotice(context, title: 'Unable to open room', message: e.message);
      }
    } finally {
      if (mounted) setState(() => _loadingRoomId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Choose a room')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              widget.branch.name,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Each room has its own queue. Pick the one you want to join.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            for (final room in widget.rooms)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _RoomTile(
                  room: room,
                  loading: _loadingRoomId == room.roomId,
                  enabled: _loadingRoomId == null,
                  onTap: () => _openRoom(room),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RoomTile extends StatelessWidget {
  const _RoomTile({
    required this.room,
    required this.loading,
    required this.enabled,
    required this.onTap,
  });

  final QueueRoom room;
  final bool loading;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final waiting = room.waitingCount;

    return Semantics(
      button: true,
      enabled: enabled,
      label: room.roomName,
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: enabled ? onTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(Icons.meeting_room_outlined, color: scheme.primary),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          room.roomName,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        if (waiting > 0)
                          Text(
                            '$waiting waiting',
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                  loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
