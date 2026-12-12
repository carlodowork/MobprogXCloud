import 'package:flutter/material.dart';

import '../../service/owner_controller.dart';
import '../../widgets/qd_widgets.dart';

class SummaryTab extends StatelessWidget {
  const SummaryTab({super.key, required this.controller});

  final OwnerController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final queues = controller.queues.where((q) => q.error == null).toList();

    final waiting = queues.fold<int>(0, (sum, q) => sum + q.countStatus('waiting'));
    final active = queues.fold<int>(
      0,
      (sum, q) => sum + q.countStatus('called') + q.countStatus('serving'),
    );
    final completed =
        queues.fold<int>(0, (sum, q) => sum + q.countStatus('completed'));
    final noShow = queues.fold<int>(0, (sum, q) => sum + q.countStatus('no_show'));
    final cancelled =
        queues.fold<int>(0, (sum, q) => sum + q.countStatus('cancelled'));

    return RefreshIndicator(
      onRefresh: controller.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const QdNotice(
            title: 'Based on tickets returned by the server',
            message:
                'These counts come from the ticket lists currently returned for your rooms. They are not a confirmed full-day report, because no daily summary endpoint is documented.',
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _Tile(label: 'Waiting', value: waiting),
              _Tile(label: 'Called / serving', value: active),
              _Tile(label: 'Completed', value: completed),
              _Tile(label: 'No-show', value: noShow),
              _Tile(label: 'Cancelled', value: cancelled),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'By room',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          for (final queue in controller.queues)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        queue.room.roomName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (queue.error != null)
                        Text(queue.error!, style: TextStyle(color: scheme.error))
                      else ...[
                        _Row('Waiting', '${queue.countStatus('waiting')}'),
                        _Row(
                          'Called / serving',
                          '${queue.countStatus('called') + queue.countStatus('serving')}',
                        ),
                        _Row('Completed', '${queue.countStatus('completed')}'),
                        _Row('No-show', '${queue.countStatus('no_show')}'),
                        _Row('Cancelled', '${queue.countStatus('cancelled')}'),
                      ],
                      _Row('Average queue time', 'Not available'),
                    ],
                  ),
                ),
              ),
            ),
          Text(
            'Average queue time needs ticket timestamps or a summary endpoint, and neither is documented yet.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 150,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: scheme.onPrimaryContainer,
            ),
          ),
          Text(label, style: TextStyle(color: scheme.onPrimaryContainer)),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
