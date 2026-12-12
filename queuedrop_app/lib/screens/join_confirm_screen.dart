import 'package:flutter/material.dart';

import '../models/active_ticket_snapshot.dart';
import '../models/queue_room.dart';
import '../models/queue_service_item.dart';
import '../models/queue_ticket.dart';
import '../service/guest_session_manager.dart';
import '../service/queuedrop_api_service.dart';
import '../service/token_storage_service.dart';
import '../widgets/qd_widgets.dart';

class JoinConfirmScreen extends StatefulWidget {
  const JoinConfirmScreen({
    super.key,
    required this.room,
    required this.service,
    required this.apiService,
    this.branchName,
  });

  final String? branchName;
  final QueueRoom room;
  final QueueServiceItem service;
  final QueueDropApiService apiService;

  @override
  State<JoinConfirmScreen> createState() => _JoinConfirmScreenState();
}

class _JoinConfirmScreenState extends State<JoinConfirmScreen> {
  final _nicknameController = TextEditingController();
  final _storage = TokenStorageService();
  late final GuestSessionManager _sessions =
      GuestSessionManager(api: widget.apiService, storage: _storage);

  bool _submitted = false;
  bool _joining = false;

  @override
  void dispose() {
    _nicknameController.dispose();
    super.dispose();
  }

  String? get _nicknameError {
    final value = _nicknameController.text.trim();
    if (value.isEmpty) return 'Enter a name so the business can call you';
    if (value.length > 32) return 'Use 32 characters or fewer';
    return null;
  }

  Future<void> _saveAndFinish(QueueTicket ticket) async {
    await _storage.saveActiveTicket(
      ActiveTicketSnapshot.from(widget.room, ticket),
    );
    if (mounted) Navigator.pop(context, true);
  }

  Future<QueueTicket?> _findExistingTicket() async {
    try {
      final token = await _sessions.getToken();
      final ticket = await widget.apiService.getActiveTicket(
        roomId: widget.room.roomId,
        guestToken: token,
      );
      if (ticket != null && !ticket.isTerminal) return ticket;
    } on QueueDropApiException {
      return null;
    }
    return null;
  }

  Future<void> _join() async {
    if (_joining) return;
    setState(() => _submitted = true);
    if (_nicknameError != null) return;

    setState(() => _joining = true);
    try {
      final token = await _sessions.getToken();
      final ticket = await widget.apiService.joinQueue(
        roomId: widget.room.roomId,
        guestToken: token,
        nickname: _nicknameController.text.trim(),
        serviceId: widget.service.serviceId,
      );
      await _saveAndFinish(ticket);
    } on QueueDropApiException catch (e) {
      final uncertain = e.isConnectivityProblem || (e.statusCode ?? 0) >= 500;
      if (e.statusCode == 409 || uncertain) {
        final existing = await _findExistingTicket();
        if (existing != null) {
          if (!mounted) return;
          await showNotice(
            context,
            title: e.statusCode == 409 ? 'You already have a ticket' : 'You are in the queue',
            message: e.statusCode == 409
                ? 'This device already has an active ticket. Opening it now.'
                : 'Your ticket was created. Opening it now.',
          );
          await _saveAndFinish(existing);
          return;
        }
      }
      if (!mounted) return;
      await showNotice(
        context,
        title: e.statusCode == 409 ? 'Active ticket exists' : 'Unable to join',
        message: e.message,
      );
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final minutes = widget.service.averageDurationMinutes;

    return Scaffold(
      appBar: AppBar(title: const Text('Confirm')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'Join this queue?',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          if (widget.branchName != null) ...[
                            _SummaryRow(label: 'Branch', value: widget.branchName!),
                            const Divider(height: 24),
                          ],
                          _SummaryRow(label: 'Room', value: widget.room.roomName),
                          const Divider(height: 24),
                          _SummaryRow(label: 'Service', value: widget.service.name),
                          if (minutes != null) ...[
                            const Divider(height: 24),
                            _SummaryRow(label: 'Estimated time', value: 'About $minutes min'),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _nicknameController,
                    maxLength: 32,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Your name or nickname',
                      helperText: 'Shown to the business when you are called.',
                      errorText: _submitted ? _nicknameError : null,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'You can only hold one active ticket at a time on this device.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                children: [
                  FilledButton(
                    onPressed: _joining ? null : _join,
                    child: QdBusyLabel(busy: _joining, label: 'Confirm & Join Queue'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _joining ? null : () => Navigator.pop(context),
                    child: const Text('Back'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(label, style: TextStyle(color: scheme.onSurfaceVariant)),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
