import 'package:flutter/material.dart';

import '../models/active_ticket_snapshot.dart';
import '../service/guest_session_manager.dart';
import '../service/queuedrop_api_service.dart';
import '../service/token_storage_service.dart';
import '../widgets/qd_widgets.dart';
import 'customer_ticket_screen.dart';
import 'owner_register_screen.dart';
import 'qr_scanner_screen.dart';
import 'room_select_screen.dart';
import 'owner_login_screen.dart';

class RoleEntryScreen extends StatefulWidget {
  const RoleEntryScreen({
    super.key,
    required this.onToggleTheme,
    required this.isDarkMode,
    this.apiService,
  });

  final VoidCallback onToggleTheme;
  final bool isDarkMode;
  final QueueDropApiService? apiService;

  @override
  State<RoleEntryScreen> createState() => _RoleEntryScreenState();
}

class _RoleEntryScreenState extends State<RoleEntryScreen> {
  late final QueueDropApiService _api = widget.apiService ?? QueueDropApiService();
  final TokenStorageService _storage = TokenStorageService();
  late final GuestSessionManager _sessions =
      GuestSessionManager(api: _api, storage: _storage);

  bool _busy = false;
  ActiveTicketSnapshot? _snapshot;

  @override
  void initState() {
    super.initState();
    _recoverActiveTicket();
  }

  Future<void> _recoverActiveTicket() async {
    final saved = await _storage.getActiveTicket();
    if (!mounted) return;
    if (saved == null || saved.toTicket().isTerminal) {
      if (saved != null) await _storage.clearActiveTicket();
      if (mounted) setState(() => _snapshot = null);
      return;
    }
    setState(() => _snapshot = saved);

    try {
      final token = await _sessions.getToken();
      final ticket = await _api.getTicketDetails(
        ticketId: saved.ticketId,
        guestToken: token,
      );
      if (!mounted) return;
      if (ticket.isTerminal) {
        await _storage.clearActiveTicket();
        if (mounted) setState(() => _snapshot = null);
        return;
      }
      final updated = saved.withTicket(ticket);
      await _storage.saveActiveTicket(updated);
      if (mounted) setState(() => _snapshot = updated);
    } on QueueDropApiException catch (e) {
      if (e.statusCode == 404) {
        await _storage.clearActiveTicket();
        if (mounted) setState(() => _snapshot = null);
      }
    }
  }

  Future<void> _openMyQueue({bool justJoined = false}) async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerTicketScreen(
          room: snapshot.toRoom(),
          ticket: snapshot.toTicket(),
          apiService: _api,
          justJoined: justJoined,
        ),
      ),
    );
    if (mounted) _recoverActiveTicket();
  }

  Future<void> _openScanner() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (code == null || code.isEmpty || !mounted) return;
    await _startJoinFlow(code);
  }

  Future<void> _startJoinFlow(String code) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _sessions.getToken();
      final lookup = await _api.resolveBranchByCode(code);
      final rooms = lookup.activeRooms;
      if (!mounted) return;
      if (rooms.isEmpty) {
        await showNotice(
          context,
          title: 'No rooms available',
          message: '${lookup.branch.name} does not have any open queue rooms right now.',
        );
        return;
      }
      final joined = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => RoomSelectScreen(
            branch: lookup.branch,
            rooms: rooms,
            apiService: _api,
          ),
        ),
      );
      if (!mounted) return;
      await _recoverActiveTicket();
      if (joined == true && _snapshot != null && mounted) {
        await _openMyQueue(justJoined: true);
      }
    } on QueueDropApiException catch (e) {
      if (mounted) {
        await showNotice(context, title: 'Unable to open queue', message: e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final snapshot = _snapshot;

    return Scaffold(
      appBar: AppBar(
        title: const Text('QueueDrop'),
        actions: [
          IconButton(
            tooltip: widget.isDarkMode ? 'Switch to light mode' : 'Switch to dark mode',
            onPressed: widget.onToggleTheme,
            icon: Icon(widget.isDarkMode ? Icons.light_mode : Icons.dark_mode),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                children: [
                  const QdLogo(size: 96),
                  const SizedBox(height: 14),
                  const QdWordmark(),
                  const SizedBox(height: 8),
                  Text(
                    'A complementary queuing system for businesses, for easier management of customers.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant, height: 1.4),
                  ),
                  const SizedBox(height: 32),
                  if (snapshot != null) ...[
                    _HomeAction(
                      icon: Icons.confirmation_number_outlined,
                      title: 'View My Queue',
                      subtitle:
                          'Ticket #${snapshot.ticketNo} · ${snapshot.roomName} · ${snapshot.statusLabel}',
                      style: _ActionStyle.tonal,
                      onTap: _busy ? null : _openMyQueue,
                    ),
                    const SizedBox(height: 14),
                  ],
                  _HomeAction(
                    icon: Icons.storefront_outlined,
                    title: 'Register as an Owner',
                    style: _ActionStyle.filled,
                    onTap: _busy
                        ? null
                        : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const OwnerRegisterScreen(),
                              ),
                            ),
                  ),
                  const SizedBox(height: 14),
                  _HomeAction(
                    icon: Icons.badge_outlined,
                    title: 'Login as Owner',
                    style: _ActionStyle.outlined,
                    onTap: _busy
                        ? null
                        : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const OwnerLoginScreen(),
                              ),
                            ),
                  ),
                  const SizedBox(height: 14),
                  _HomeAction(
                    icon: Icons.qr_code_scanner,
                    title: 'Scan QR Code',
                    subtitle: '(Customer)',
                    style: _ActionStyle.tonal,
                    busy: _busy,
                    onTap: _busy ? null : _openScanner,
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

enum _ActionStyle { filled, outlined, tonal }

class _HomeAction extends StatelessWidget {
  const _HomeAction({
    required this.icon,
    required this.title,
    required this.style,
    required this.onTap,
    this.subtitle,
    this.busy = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final _ActionStyle style;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Color background;
    final Color foreground;
    BorderSide border = BorderSide.none;
    switch (style) {
      case _ActionStyle.filled:
        background = scheme.primary;
        foreground = scheme.onPrimary;
        break;
      case _ActionStyle.outlined:
        background = scheme.surface;
        foreground = scheme.primary;
        border = BorderSide(color: scheme.primary, width: 1.5);
        break;
      case _ActionStyle.tonal:
        background = scheme.primaryContainer;
        foreground = scheme.onPrimaryContainer;
        break;
    }

    return Semantics(
      button: true,
      enabled: onTap != null,
      label: subtitle == null ? title : '$title $subtitle',
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: border,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                children: [
                  busy
                      ? SizedBox(
                          width: 26,
                          height: 26,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: foreground,
                          ),
                        )
                      : Icon(icon, size: 28, color: foreground),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: foreground,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: foreground),
                          ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: foreground),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
