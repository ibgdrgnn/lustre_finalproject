import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../models/bottle_record.dart';
import '../models/refill_order.dart';

Future<void> showBottleQrPass(BuildContext context, BottleRecord bottle) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Bottle return pass',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: rrInk,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${bottle.productName} · ${bottle.size}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (bottle.orderId.isNotEmpty)
                Text(
                  RefillOrder.displayId(bottle.orderId),
                  style: const TextStyle(color: rrMuted),
                ),
              const SizedBox(height: 6),
              // Give the QR painter a bounded square and a clear white margin.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 272),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: QrImageView(
                    data: bottle.qrData,
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.all(28),
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                    semanticsLabel: 'Return QR for bottle ${bottle.shortCode}',
                    errorStateBuilder: (_, _) => const Center(
                      child: Text(
                        'QR unavailable. Use the bottle ID below.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                'Code ${bottle.shortCode}',
                style: const TextStyle(
                  color: rrGreen,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (bottle.shortCode != bottle.id) ...[
                const SizedBox(height: 8),
                const Text(
                  'Full bottle ID',
                  style: TextStyle(color: rrMuted, fontSize: 12),
                ),
                SelectableText(
                  bottle.id,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: rrInk,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Deposit ${peso(bottle.deposit.toDouble())} · Due ${bottle.returnDue}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              const Text(
                'Shop staff can scan this code or enter the bottle ID to confirm the return.',
                textAlign: TextAlign.center,
                style: TextStyle(color: rrMuted, fontSize: 13),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: rrGreen),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
