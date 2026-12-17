import '../core/validation.dart';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/app_colors.dart';
import '../models/bottle_record.dart';

/// Camera QR scanner for staff to scan a customer's bottle return pass.
class BottleQrScannerScreen extends StatefulWidget {
  const BottleQrScannerScreen({super.key});

  @override
  State<BottleQrScannerScreen> createState() => _BottleQrScannerScreenState();
}

class _BottleQrScannerScreenState extends State<BottleQrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool _handled = false;
  bool _manualEntry = false;
  bool _invalidCode = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (!mounted ||
        _handled ||
        _manualEntry ||
        ModalRoute.of(context)?.isCurrent != true)
      return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim() ?? '';
      if (!raw.toLowerCase().startsWith(BottleRecord.qrPrefix) ||
          raw.length == BottleRecord.qrPrefix.length) {
        if (!_invalidCode) setState(() => _invalidCode = true);
        continue;
      }
      _handled = true;
      Navigator.of(context).pop(raw);
      return;
    }
  }

  Future<void> _enterManually() async {
    if (_manualEntry || _handled) return;
    _manualEntry = true;
    var entered = '';
    final form = GlobalKey<FormState>();
    void submit(BuildContext ctx) {
      if (InputCheck.validate(form.currentState!))
        Navigator.pop(ctx, entered.trim());
    }

    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter Bottle ID'),
        content: Form(
          key: form,
          child: TextFormField(
            validator: (v) => InputCheck.text(v, max: 256),
            autovalidateMode: AutovalidateMode.onUserInteraction,
            onChanged: (value) => entered = value,
            autocorrect: false,
            enableSuggestions: false,
            onFieldSubmitted: (_) => submit(ctx),
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Bottle ID / Return code',
              hintText: 'Paste or type bottle code',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: rrGreen),
            onPressed: () => submit(ctx),
            child: const Text('Lookup'),
          ),
        ],
      ),
    );
    _manualEntry = false;
    if (code != null && code.isNotEmpty && mounted && !_handled) {
      _handled = true;
      Navigator.of(context).pop(code);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: const Text('Scan Bottle Return QR'),
      actions: [
        IconButton(
          tooltip: 'Toggle flashlight',
          onPressed: _controller.toggleTorch,
          icon: const Icon(Icons.flashlight_on_outlined),
        ),
      ],
    ),
    body: Stack(
      children: [
        MobileScanner(controller: _controller, onDetect: _onDetect),
        Center(
          child: Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: rrMint, width: 3),
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 28,
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _invalidCode
                        ? 'Use a RefillRonda bottle QR or enter the bottle ID below.'
                        : 'Point the camera at the bottle return pass.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _enterManually,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  icon: const Icon(Icons.keyboard_outlined, size: 18),
                  label: const Text('Enter code manually'),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
