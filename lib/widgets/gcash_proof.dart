import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/app_colors.dart';

class GCashProofField extends StatelessWidget {
  const GCashProofField({
    super.key,
    required this.image,
    required this.picking,
    required this.onPick,
    required this.onRemove,
  });

  final Uint8List? image;
  final bool picking;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final bytes = image;
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: const BorderSide(color: Color(0xFFDCE8E2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'GCash payment screenshot *',
              style: TextStyle(fontWeight: FontWeight.w700, color: rrInk),
            ),
            const SizedBox(height: 5),
            const Text(
              'Make sure the amount and reference number are visible. The screenshot will be sent with your order.',
              style: TextStyle(fontSize: 13, height: 1.4, color: rrMuted),
            ),
            const SizedBox(height: 10),
            if (picking)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator(color: rrGreen)),
              )
            else ...[
              if (bytes != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.memory(
                      bytes,
                      width: 44,
                      height: 56,
                      fit: BoxFit.cover,
                    ),
                  ),
                  title: const Text('Preview screenshot'),
                  onTap: () => showGCashProof(context, Future.value(bytes)),
                  trailing: IconButton(
                    tooltip: 'Remove screenshot',
                    onPressed: onRemove,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: onPick,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(bytes == null ? 'Upload image' : 'Replace image'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> showGCashProof(BuildContext context, Future<Uint8List> image) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => Navigator.pop(ctx)),
          title: const Text('GCash screenshot'),
        ),
        body: SafeArea(
          child: FutureBuilder<Uint8List>(
            future: image,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(
                  child: Text(
                    'Could not load the screenshot. Please try again.',
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return InteractiveViewer(
                maxScale: 6,
                child: SizedBox.expand(
                  child: Image.memory(
                    snapshot.requireData,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Center(
                      child: Text('Unable to display this image.'),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}
