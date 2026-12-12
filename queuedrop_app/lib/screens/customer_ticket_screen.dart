import 'dart:async';

import 'package:flutter/material.dart';

import '../models/active_ticket_snapshot.dart';
import '../models/queue_room.dart';
import '../models/queue_ticket.dart';
import '../service/guest_session_manager.dart';
import '../service/queuedrop_api_service.dart';
import '../service/token_storage_service.dart';
import '../widgets/qd_widgets.dart';

class CustomerTicketScreen extends StatefulWidget {
  const CustomerTicketScreen({
    super.key,
    required this.room,
    required this.ticket,
    this.apiService,
    this.justJoined = false,
  });

  /// Show the "You've Joined the Queue!" confirmation banner.
  final bool justJoined;

  final QueueRoom room;
  final QueueTicket ticket;
  final QueueDropApiService? apiService;

  @override
  State<CustomerTicketScreen> createState() => _CustomerTicketScreenState();
}

class _CustomerTicketScreenState extends State<CustomerTicketScreen> {
  late final QueueDropApiService _api = widget.apiService ?? QueueDropApiService();
  final TokenStorageService _storage = TokenStorageService();
  late final GuestSessionManager _sessions =
      GuestSessionManager(api: _api, storage: _storage);

  late QueueRoom _room;
  late QueueTicket _ticket;
  Timer? _timer;
  bool _refreshing = false;
  bool _leaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _room = widget.room;
    _ticket = widget.ticket;
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_refreshing || _leaving || _ticket.isTerminal) return;
    _refreshing = true;
    try {
      var token = await _sessions.getToken();
      QueueTicket updated;
      try {
        updated = await _api.getTicketDetails(
          ticketId: _ticket.ticketId,
          guestToken: token,
        );
      } on QueueDropApiException catch (e) {
        if (e.statusCode != 401) rethrow;
        token = await _sessions.getToken(forceNew: true);
        updated = await _api.getTicketDetails(
          ticketId: _ticket.ticketId,
          guestToken: token,
        );
      }

      var room = _room;
      try {
        room = _room.mergedWith(await _api.getPublicRoom(_room.roomId));
      } on QueueDropApiException {
        room = _room;
      }

      if (!mounted) return;
      final merged = QueueTicket(
        ticketId: _ticket.ticketId,
        ticketNo: updated.ticketNo > 0 ? updated.ticketNo : _ticket.ticketNo,
        status: updated.status,
        nickname: updated.nickname.isNotEmpty ? updated.nickname : _ticket.nickname,
        queuePosition: updated.queuePosition,
        snoozeUsed: updated.snoozeUsed,
        stationLabel: updated.stationLabel,
        serviceId: updated.serviceId ?? _ticket.serviceId,
        serviceName: updated.serviceName ?? _ticket.serviceName,
        peopleAhead: updated.peopleAhead ?? _ticket.peopleAhead,
      );
      setState(() {
        _ticket = merged;
        _room = room;
        _error = null;
      });

      if (merged.isTerminal) {
        _timer?.cancel();
        await _storage.clearActiveTicket();
      } else {
        await _storage.saveActiveTicket(ActiveTicketSnapshot.from(room, merged));
      }
    } on QueueDropApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 404) {
        _timer?.cancel();
        await _storage.clearActiveTicket();
        if (mounted) {
          setState(() => _error = 'This ticket no longer exists on the server.');
        }
      } else {
        setState(() => _error = e.message);
      }
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _leave() async {
    final confirmed = await confirmAction(
      context,
      title: 'Leave queue?',
      message: 'Your place in line will be given up and this ticket will be cancelled.',
      confirmLabel: 'Leave queue',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _leaving = true);
    try {
      final token = await _sessions.getToken();
      await _api.leaveQueue(ticketId: _ticket.ticketId, guestToken: token);
      await _storage.clearActiveTicket();
      if (!mounted) return;
      Navigator.pop(context);
    } on QueueDropApiException catch (e) {
      if (!mounted) return;
      showSnack(context, e.message);
      setState(() => _leaving = false);
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ticket = _ticket;

    return Scaffold(
      appBar: AppBar(
        title: Text(_room.roomName),
        actions: [
          IconButton(
            tooltip: 'Refresh status',
            onPressed: _refreshing ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_error != null) ...[
                  QdNotice(
                    kind: QdNoticeKind.warning,
                    title: 'Showing last known status',
                    message: _error!,
                    actionLabel: 'Try again',
                    onAction: _refresh,
                  ),
                  const SizedBox(height: 14),
                ],
                if (widget.justJoined && !ticket.isTerminal) ...[
                  Icon(Icons.check_circle, size: 56, color: scheme.primary),
                  const SizedBox(height: 8),
                  Text(
                    "You've Joined the Queue!",
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                ],
                if (ticket.isCalled)
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      'It is your turn. Please proceed to ${ticket.stationLabel ?? 'the counter'}.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.onPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Text(
                          'YOUR TICKET',
                          style: TextStyle(
                            fontSize: 12,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '#${ticket.ticketNo}',
                          style: TextStyle(
                            fontSize: 64,
                            fontWeight: FontWeight.w800,
                            color: scheme.primary,
                          ),
                        ),
                        Text(
                          ticket.displayName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (ticket.serviceName != null)
                          Text(
                            ticket.serviceName!,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        if (ticket.isWaiting && ticket.peopleAhead != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            ticket.peopleAhead == 0
                                ? "You're next in the queue."
                                : 'You are behind ${ticket.peopleAhead} ${ticket.peopleAhead == 1 ? 'person' : 'people'} in the queue.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                        const SizedBox(height: 12),
                        Chip(label: Text(ticket.statusLabel)),
                        const Divider(height: 32),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _Stat(
                              label: 'NOW SERVING',
                              value: '${_room.nowServing ?? '--'}',
                            ),
                            if (ticket.queuePosition > 0)
                              _Stat(
                                label: 'YOUR POSITION',
                                value: '${ticket.queuePosition}',
                              ),
                            _Stat(
                              label: 'WAITING',
                              value: '${_room.waitingCount}',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                if (ticket.isTerminal) ...[
                  QdNotice(
                    message:
                        'This ticket is ${ticket.statusLabel.toLowerCase()}. Scan a branch QR code to join again.',
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Back to Home'),
                  ),
                ] else ...[
                  if (ticket.isWaiting)
                    OutlinedButton.icon(
                      onPressed: _leaving ? null : _leave,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.error,
                        side: BorderSide(color: scheme.error),
                      ),
                      icon: const Icon(Icons.exit_to_app),
                      label: const Text('Leave Queue'),
                    ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Back to Home'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}
