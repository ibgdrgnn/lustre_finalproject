import 'dart:io';

import 'package:cloudinary_public/cloudinary_public.dart';
import 'package:image_picker/image_picker.dart';

class PhotoUploadFailure implements Exception {}

class CloudinaryService {
  static const cloudName = 'chpfnou2';
  static const uploadPreset = 'refillronda';

  late final CloudinaryPublic _client = CloudinaryPublic(
    cloudName,
    uploadPreset,
    cache: false,
  );

  final ImagePicker _picker = ImagePicker();

  Future<String> uploadProfilePhoto(List<int> bytes) =>
      uploadPhoto(bytes, folder: 'profile_photos');

  Future<String> uploadPhoto(List<int> bytes, {required String folder}) {
    if (bytes.isEmpty) throw PhotoUploadFailure();
    return _send(
      CloudinaryFile.fromBytesData(
        bytes,
        identifier: 'image.jpg',
        folder: folder,
        resourceType: CloudinaryResourceType.Image,
      ),
    );
  }

  Future<String> _send(CloudinaryFile file) async {
    try {
      final response = await _client
          .uploadFile(file)
          .timeout(const Duration(seconds: 45));
      if (!response.secureUrl.startsWith('https://'))
        throw PhotoUploadFailure();
      return response.secureUrl;
    } catch (_) {
      throw PhotoUploadFailure();
    }
  }

  /// Pick an image from gallery or camera.
  Future<XFile?> pickImage({ImageSource source = ImageSource.gallery}) async {
    return _picker.pickImage(
      source: source,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 85,
    );
  }

  /// Upload an image [File] directly to Cloudinary using unsigned upload.
  Future<String> uploadImageFile(File file, {String folder = 'products'}) =>
      _send(
        CloudinaryFile.fromFile(
          file.path,
          folder: folder,
          resourceType: CloudinaryResourceType.Image,
        ),
      );

  /// Normalizes a path, public ID, or URL into a full Cloudinary delivery URL.
  String resolveImageUrl(String pathOrUrl) {
    final trimmed = pathOrUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('assets/')) {
      return trimmed;
    }
    // Public ID stored in Cloudinary
    return 'https://res.cloudinary.com/$cloudName/image/upload/$trimmed';
  }
}
