import 'package:flutter/material.dart';

import '../service/owner_controller.dart';
import '../widgets/branch_qr_card.dart';
import 'owner_dashboard_screen.dart';


class SetupCompleteScreen extends StatelessWidget {
  const SetupCompleteScreen({
    super.key,
    required this.branchName,
    required this.joinCode,
    this.session,
  });

  final String branchName;
  final String joinCode;


  final OwnerSession? session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = this.session;

    return Scaffold(
      appBar: AppBar(title: const Text('Setup Complete')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.check_circle, size: 64, color: theme.colorScheme.primary),
                  const SizedBox(height: 12),
                  Text(
                    'Setup Complete!',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your business is ready. Share this QR code so customers can join the queue.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  BranchQrCard(title: branchName, joinCode: joinCode),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                    child: const Text('Go to Home'),
                  ),
                  if (session != null) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () {
                        final nav = Navigator.of(context);
                        nav.popUntil((r) => r.isFirst);
                        nav.push(
                          MaterialPageRoute(
                            builder: (_) => OwnerDashboardScreen(session: session),
                          ),
                        );
                      },
                      child: const Text('Open Owner Dashboard'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
