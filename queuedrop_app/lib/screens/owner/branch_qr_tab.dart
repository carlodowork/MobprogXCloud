import 'package:flutter/material.dart';

import '../../models/branch.dart';
import '../../service/owner_controller.dart';
import '../../widgets/branch_qr_card.dart';
import '../../widgets/qd_widgets.dart';

class BranchQrTab extends StatelessWidget {
  const BranchQrTab({super.key, required this.controller});

  final OwnerController controller;

  String _roomsLabel(Branch branch) {
    final queues = controller.queues;
    final count = controller.branches.length == 1
        ? queues.length
        : queues.where((q) => q.room.branchId == branch.branchId).length;
    if (count == 0) return 'Customers choose a room after scanning.';
    final noun = count == 1 ? 'room' : 'rooms';
    return 'Shared by all $count $noun in this branch.';
  }

  @override
  Widget build(BuildContext context) {
    final branches = controller.branches;

    return RefreshIndicator(
      onRefresh: controller.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const QdNotice(
            message:
                'Customers scan this QR code to see the branch rooms, then pick a room and service. The code contains only the 6-digit branch join code.',
          ),
          const SizedBox(height: 14),
          if (branches.isEmpty)
            QdNotice(
              kind: QdNoticeKind.warning,
              title: 'Branch QR unavailable',
              message: controller.branchNotice ??
                  'The branch join code has not loaded yet. Pull down to refresh.',
            )
          else
            for (final branch in branches) ...[
              BranchQrCard(
                title: branch.name,
                subtitle: _roomsLabel(branch),
                joinCode: branch.joinCode,
              ),
              const SizedBox(height: 14),
            ],
        ],
      ),
    );
  }
}
