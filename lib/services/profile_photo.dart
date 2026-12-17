import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

Future<Uint8List?> pickProfilePhoto() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 512,
    maxHeight: 512,
    requestFullMetadata: false,
  );
  if (file == null) return null;
  return compute(_thumbnail, await file.readAsBytes());
}

Uint8List _thumbnail(Uint8List bytes) {
  final source = img.decodeImage(bytes, frame: 0);
  if (source == null) throw const FormatException('Invalid photo');
  final photo = img.copyResizeCropSquare(img.bakeOrientation(source), size: 256)
    ..exif = img.ExifData()
    ..iccProfile = null;
  return img.encodeJpg(photo, quality: 82);
}
