import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  static final RegExp _codePattern = RegExp(r'^\d{6}$');

  bool _hasScanned = false;
  String? _invalidMessage;

  void _onDetect(BarcodeCapture capture) {
    if (_hasScanned) return;
    for (final barcode in capture.barcodes) {
      final rawValue = barcode.rawValue?.trim() ?? '';
      if (rawValue.isEmpty) continue;
      if (_codePattern.hasMatch(rawValue)) {
        _hasScanned = true;
        Navigator.of(context).pop(rawValue);
        return;
      }
      if (_invalidMessage == null) {
        setState(() {
          _invalidMessage = 'That is not a QueueDrop branch code. Scan the 6-digit branch QR code.';
        });
      }
    }
  }

  Future<void> _enterCodeManually() async {
    final controller = TextEditingController();
    String? errorText;

    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Enter Queue Code'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            maxLength: 6,
            autofocus: true,
            decoration: InputDecoration(
              labelText: '6-digit queue code',
              hintText: 'e.g. 123456',
              errorText: errorText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final value = controller.text.trim();
                if (!_codePattern.hasMatch(value)) {
                  setDialogState(
                    () => errorText = 'Enter a valid 6-digit queue code',
                  );
                  return;
                }
                Navigator.pop(ctx, value);
              },
              style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );

    controller.dispose();
    if (code != null && mounted) {
      _hasScanned = true;
      Navigator.of(context).pop(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Branch QR Code')),
      body: Stack(
        children: [
          MobileScanner(onDetect: _onDetect),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                color: Colors.black54,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _invalidMessage ??
                          'Point your camera at the QueueDrop branch QR code.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _enterCodeManually,
                      child: const Text(
                        'Enter code manually',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
