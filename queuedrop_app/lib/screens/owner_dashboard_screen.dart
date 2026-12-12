import 'package:flutter/material.dart';

import '../service/owner_controller.dart';
import '../service/token_storage_service.dart';
import '../widgets/qd_widgets.dart';
import 'owner_setup_screen.dart';
import 'owner/branch_qr_tab.dart';
import 'owner/handling_tab.dart';
import 'owner/queues_tab.dart';
import 'owner/summary_tab.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key, required this.session});

  final OwnerSession session;

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  static const _titles = [
    'Branch QR Code',
    'Queues',
    'Customer Handling',
    'Daily Summary',
  ];

  late final OwnerController _controller;
  int _index = 1;

  @override
  void initState() {
    super.initState();
    _controller = OwnerController(session: widget.session)..load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _signOut() async {
    await TokenStorageService().clearOwnerToken();
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Widget _tab() {
    switch (_index) {
      case 0:
        return BranchQrTab(controller: _controller);
      case 1:
        return QueuesTab(controller: _controller);
      case 2:
        return HandlingTab(controller: _controller);
      default:
        return SummaryTab(controller: _controller);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final c = _controller;
        final Widget body;
        if (c.loading && c.queues.isEmpty) {
          body = const Center(child: CircularProgressIndicator());
        } else if (c.needsOnboarding || c.roleRequired) {
          body = QdEmptyState(
            icon: Icons.storefront_outlined,
            title: 'Finish setting up your business',
            message: c.needsOnboarding
                ? 'Your account does not have a registered business yet. Set up your business, branch and rooms to get your branch QR code.'
                : 'This account is not activated as a business owner yet. If you have not finished setting up your business, do it now. Otherwise sign out and log in with your owner account.',
            actionLabel: 'Set up business',
            onAction: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => OwnerSetupScreen(session: widget.session),
                ),
              );
              if (mounted) c.load();
            },
          );
        } else if (c.queues.isEmpty) {
          body = c.error != null
              ? QdEmptyState(
                  icon: Icons.cloud_off,
                  title: 'Could not load your rooms',
                  message: c.error!,
                  actionLabel: 'Retry',
                  onAction: c.load,
                )
              : QdEmptyState(
                  icon: Icons.meeting_room_outlined,
                  title: 'No rooms yet',
                  message:
                      'Your branch does not have any rooms yet. Add rooms from the setup screen to start taking customers.',
                  actionLabel: 'Refresh',
                  onAction: c.load,
                );
        } else {
          body = _tab();
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(_titles[_index]),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: c.loading || c.busy ? null : c.load,
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: 'Sign out',
                onPressed: _signOut,
                icon: const Icon(Icons.logout),
              ),
            ],
            bottom: c.loading || c.busy
                ? const PreferredSize(
                    preferredSize: Size.fromHeight(3),
                    child: LinearProgressIndicator(minHeight: 3),
                  )
                : null,
          ),
          body: Column(
            children: [
              if (c.sessionExpired)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: QdNotice(
                    kind: QdNoticeKind.error,
                    title: 'Session expired',
                    message: 'Sign in again to keep managing your queues.',
                    actionLabel: 'Sign in again',
                    onAction: _signOut,
                  ),
                ),
              Expanded(child: body),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (value) => setState(() => _index = value),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.qr_code_2),
                label: 'Branch QR',
              ),
              NavigationDestination(
                icon: Icon(Icons.format_list_numbered),
                label: 'Queues',
              ),
              NavigationDestination(
                icon: Icon(Icons.support_agent),
                label: 'Handling',
              ),
              NavigationDestination(
                icon: Icon(Icons.bar_chart),
                label: 'Summary',
              ),
            ],
          ),
        );
      },
    );
  }
}
