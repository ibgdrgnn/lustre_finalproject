import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

Future<Uint8List?> pickGCashProof() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1440,
    maxHeight: 1920,
    requestFullMetadata: false,
  );
  if (file == null) return null;
  return compute(_prepareScreenshot, await file.readAsBytes());
}

Uint8List _prepareScreenshot(Uint8List bytes) {
  final decoded = img.decodeImage(bytes, frame: 0);
  if (decoded == null) throw const FormatException('Invalid image');
  final image = img.bakeOrientation(decoded)
    ..exif = img.ExifData()
    ..iccProfile = null;
  // Leave room for Firestore document metadata while preserving small text.
  for (final quality in [92, 78, 60]) {
    final jpg = img.encodeJpg(image, quality: quality);
    if (jpg.length <= 900 * 1024) return jpg;
  }
  throw const FormatException('Screenshot too large');
}

DocumentReference<Map<String, dynamic>> gcashProofRef(
  DocumentReference<Map<String, dynamic>> order,
) => order.collection('paymentProofs').doc('gcash');

Future<Uint8List> loadGCashProof(
  DocumentReference<Map<String, dynamic>> order,
) async {
  final snapshot = await gcashProofRef(order).get();
  final image = snapshot.data()?['image'];
  if (image is! Blob) throw const FormatException('Missing payment image');
  return image.bytes;
}
