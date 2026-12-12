import 'package:flutter/material.dart';

import '../../service/owner_controller.dart';
import '../../widgets/qd_widgets.dart';

class QueuesTab extends StatefulWidget {
  const QueuesTab({super.key, required this.controller});

  final OwnerController controller;

  @override
  State<QueuesTab> createState() => _QueuesTabState();
}

class _QueuesTabState extends State<QueuesTab> {
  late final TextEditingController _labelController =
      TextEditingController(text: widget.controller.counterLabel);

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  Future<void> _callNext(OwnerRoomQueue queue) async {
    final result = await widget.controller.callNext(queue.room.roomId);
    if (mounted) showSnack(context, result.message);
  }

  Future<void> _addService(OwnerRoomQueue queue) async {
    final nameController = TextEditingController();
    final minutesController = TextEditingController(text: '10');
    String? error;

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Add service to ${queue.room.roomName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'Service name'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: minutesController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Average duration (1-480 min)',
                  errorText: error,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
              onPressed: () {
                final minutes = int.tryParse(minutesController.text.trim());
                if (nameController.text.trim().isEmpty ||
                    minutes == null ||
                    minutes < 1 ||
                    minutes > 480) {
                  setDialogState(
                    () => error = 'Enter a name and a duration from 1 to 480',
                  );
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final name = nameController.text.trim();
    final minutes = int.tryParse(minutesController.text.trim()) ?? 0;
    nameController.dispose();
    minutesController.dispose();
    if (submitted != true || !mounted) return;

    final result = await widget.controller.addService(
      roomId: queue.room.roomId,
      name: name,
      minutes: minutes,
    );
    if (mounted) showSnack(context, result.message);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return RefreshIndicator(
      onRefresh: c.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _labelController,
            onChanged: (value) => c.counterLabel = value,
            decoration: const InputDecoration(
              labelText: 'Counter label (optional)',
              helperText: 'Sent with Call Next so customers know where to go.',
            ),
          ),
          const SizedBox(height: 16),
          for (final queue in c.queues) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            queue.room.roomName,
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Chip(label: Text('${queue.waitingCount} waiting')),
                      ],
                    ),
                    if (queue.error != null) ...[
                      const SizedBox(height: 8),
                      QdNotice(kind: QdNoticeKind.error, message: queue.error!),
                    ],
                    const SizedBox(height: 8),
                    if (queue.error == null && queue.waiting.isEmpty)
                      Text(
                        'No customers are waiting.',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    for (final ticket in queue.waiting)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: scheme.primaryContainer,
                          foregroundColor: scheme.onPrimaryContainer,
                          child: Text('${ticket.ticketNo}'),
                        ),
                        title: Text(ticket.displayName),
                        subtitle: Text('Ticket #${ticket.ticketNo}'),
                      ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: c.busy ||
                              (queue.error == null && queue.waiting.isEmpty)
                          ? null
                          : () => _callNext(queue),
                      icon: const Icon(Icons.campaign),
                      label: const Text('Call Next'),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: c.busy ? null : () => _addService(queue),
                        icon: const Icon(Icons.playlist_add),
                        label: const Text('Add service'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}
