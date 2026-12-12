import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import 'qd_widgets.dart';

class BranchQrCard extends StatelessWidget {
  const BranchQrCard({
    super.key,
    required this.title,
    required this.joinCode,
    this.subtitle,
    this.qrSize = 220,
    this.showShare = true,
  });

  final String title;
  final String joinCode;
  final String? subtitle;
  final double qrSize;
  final bool showShare;

  bool get _valid => RegExp(r'^\d{6}$').hasMatch(joinCode);


  Future<void> _shareImage(BuildContext context) async {
    try {
      const size = 1024.0;
      const pad = 64.0;
      final painter = QrPainter(data: joinCode, version: QrVersions.auto);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, size, size),
        Paint()..color = Colors.white,
      );
      canvas.translate(pad, pad);
      painter.paint(canvas, const Size(size - 2 * pad, size - 2 * pad));
      final image =
          await recorder.endRecording().toImage(size.toInt(), size.toInt());
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('QR image could not be created.');

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/queuedrop_branch_qr_$joinCode.png');
      await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: '$title - scan to join the queue (code $joinCode)',
        ),
      );
    } catch (_) {
      if (context.mounted) {
        showSnack(context, 'Could not share the QR image. Try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 16),
            if (_valid) ...[
              Semantics(
                label: 'Branch QR code for join code $joinCode',
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: QrImageView(
                    data: joinCode,
                    version: QrVersions.auto,
                    size: qrSize,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                joinCode.split('').join(' '),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 10),
              if (showShare) ...[
                FilledButton.icon(
                  onPressed: () => _shareImage(context),
                  icon: const Icon(Icons.ios_share),
                  label: const Text('Share / Save QR'),
                ),
                const SizedBox(height: 8),
              ],
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: joinCode));
                  if (context.mounted) showSnack(context, 'Join code copied.');
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copy join code'),
              ),
            ] else
              const QdNotice(
                kind: QdNoticeKind.warning,
                title: 'Join code unavailable',
                message:
                    'The server did not return a valid 6-digit join code for this branch, so no QR code can be shown.',
              ),
          ],
        ),
      ),
    );
  }
}
