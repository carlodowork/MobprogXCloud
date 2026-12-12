import 'package:flutter/material.dart';

import '../models/queue_room.dart';
import '../models/queue_service_item.dart';
import '../service/queuedrop_api_service.dart';
import 'join_confirm_screen.dart';

class ServiceSelectScreen extends StatefulWidget {
  const ServiceSelectScreen({
    super.key,
    required this.room,
    required this.services,
    required this.apiService,
    this.branchName,
  });

  final String? branchName;
  final QueueRoom room;
  final List<QueueServiceItem> services;
  final QueueDropApiService apiService;

  @override
  State<ServiceSelectScreen> createState() => _ServiceSelectScreenState();
}

class _ServiceSelectScreenState extends State<ServiceSelectScreen> {
  QueueServiceItem? _selected;

  @override
  void initState() {
    super.initState();
    if (widget.services.length == 1) _selected = widget.services.first;
  }

  Future<void> _continue() async {
    final service = _selected;
    if (service == null) return;
    final joined = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => JoinConfirmScreen(
          room: widget.room,
          service: service,
          apiService: widget.apiService,
          branchName: widget.branchName,
        ),
      ),
    );
    if (joined == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(widget.room.roomName)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'Select a service',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Choose what you need help with at ${widget.room.roomName}.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  for (final service in widget.services)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ServiceTile(
                        service: service,
                        selected: _selected?.serviceId == service.serviceId,
                        onTap: () => setState(() => _selected = service),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: FilledButton(
                onPressed: _selected == null ? null : _continue,
                child: const Text('Continue'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    required this.service,
    required this.selected,
    required this.onTap,
  });

  final QueueServiceItem service;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final minutes = service.averageDurationMinutes;

    return Semantics(
      button: true,
      selected: selected,
      label: service.name,
      child: Material(
        color: selected ? scheme.primaryContainer : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          service.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (minutes != null)
                          Text(
                            'About $minutes min',
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
