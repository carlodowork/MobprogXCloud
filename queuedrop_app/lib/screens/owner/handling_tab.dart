import 'package:flutter/material.dart';

import '../../models/queue_ticket.dart';
import '../../service/owner_controller.dart';
import '../../widgets/qd_widgets.dart';

class HandlingTab extends StatelessWidget {
  const HandlingTab({super.key, required this.controller});

  final OwnerController controller;

  Future<void> _run(
    BuildContext context,
    Future<ActionResult> Function() action,
  ) async {
    final result = await action();
    if (context.mounted) showSnack(context, result.message);
  }

  Future<void> _complete(BuildContext context, QueueTicket ticket) async {
    final ok = await confirmAction(
      context,
      title: 'Mark as completed?',
      message: 'Ticket #${ticket.ticketNo} (${ticket.displayName}) will be completed and removed from the queue.',
      confirmLabel: 'Completed',
    );
    if (ok && context.mounted) {
      await _run(context, () => controller.complete(ticket));
    }
  }

  Future<void> _noShow(BuildContext context, QueueTicket ticket) async {
    final ok = await confirmAction(
      context,
      title: 'Mark as no-show?',
      message: 'Ticket #${ticket.ticketNo} (${ticket.displayName}) did not arrive. This cannot be undone.',
      confirmLabel: 'No-Show',
      destructive: true,
    );
    if (ok && context.mounted) {
      await _run(context, () => controller.noShow(ticket));
    }
  }

  Future<void> _leaveInfo(BuildContext context) {
    return showNotice(
      context,
      title: 'Leaving is a customer action',
      message:
          'Leaving the queue is a customer action that uses the customer\'s own session. The owner app cannot do it for them, so it is not available here.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return RefreshIndicator(
      onRefresh: controller.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          for (final queue in controller.queues) ...[
            Text(
              queue.room.roomName,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (queue.error != null)
              QdNotice(kind: QdNoticeKind.error, message: queue.error!)
            else if (queue.active.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'No customer is being called or served in this room.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
            for (final ticket in queue.active)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '#${ticket.ticketNo}  ${ticket.displayName}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Chip(label: Text(ticket.statusLabel)),
                          ],
                        ),
                        if (ticket.stationLabel != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Counter: ${ticket.stationLabel}',
                              style: TextStyle(color: scheme.onSurfaceVariant),
                            ),
                          ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (ticket.isCalled)
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(140, 48),
                                ),
                                onPressed: controller.busy
                                    ? null
                                    : () => _run(
                                          context,
                                          () => controller.startServing(ticket),
                                        ),
                                icon: const Icon(Icons.play_arrow),
                                label: const Text('Start Serving'),
                              ),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(140, 48),
                              ),
                              onPressed: controller.busy
                                  ? null
                                  : () => _complete(context, ticket),
                              icon: const Icon(Icons.check),
                              label: const Text('Completed'),
                            ),
                            if (ticket.isCalled)
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: scheme.error,
                                  side: BorderSide(color: scheme.error),
                                ),
                                onPressed: controller.busy
                                    ? null
                                    : () => _noShow(context, ticket),
                                icon: const Icon(Icons.person_off),
                                label: const Text('No-Show'),
                              ),
                            OutlinedButton.icon(
                              onPressed: () => _leaveInfo(context),
                              icon: const Icon(Icons.exit_to_app),
                              label: const Text('Leave'),
                            ),
                          ],
                        ),
                      ],
                    ),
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
