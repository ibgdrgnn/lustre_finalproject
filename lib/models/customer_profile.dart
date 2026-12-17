import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

typedef AddressPreference = ({Map<String, String> details, bool primary});

class CustomerProfile {
  const CustomerProfile({
    required this.name,
    this.preferredName = '',
    this.phone = '',
    this.photo,
    this.photoUrl,
    this.address = '',
    this.addressDetails = const {},
    this.isPrimaryAddress = true,
  });

  final String name, preferredName, phone;
  final Uint8List? photo;
  final String? photoUrl;
  final String address;
  final Map<String, String> addressDetails;
  final bool isPrimaryAddress;
  String get checkoutAddress => isPrimaryAddress ? address.trim() : '';

  factory CustomerProfile.fromMap(
    Map<String, dynamic> data, {
    String fallbackName = '',
  }) {
    final image = data['profilePhoto'];
    final details = data['addressDetails'];
    final name = (data['displayName'] as String? ?? '').trim();
    return CustomerProfile(
      name: name.isEmpty ? fallbackName : name,
      preferredName: (data['preferredName'] as String? ?? '').trim(),
      phone: data['phoneNumber'] as String? ?? '',
      photo: image is Blob ? image.bytes : null,
      photoUrl: data['profilePhotoUrl'] as String?,
      addressDetails: details is Map
          ? {
              for (final e in details.entries)
                if (e.key is String && e.value is String)
                  e.key as String: e.value as String,
            }
          : {},
      address: data['address'] is String
          ? (data['address'] as String).trim()
          : '',
      isPrimaryAddress: data['isPrimaryAddress'] != false,
    );
  }

  Map<String, dynamic> toMap() => {
    'displayName': name.trim(),
    'preferredName': preferredName.trim(),
    'phoneNumber': phone,
    'profilePhoto': photo == null ? null : Blob(photo!),
    'address': address.trim(),
    'addressDetails': addressDetails,
    'isPrimaryAddress': address.trim().isNotEmpty && isPrimaryAddress,
  };

  static String? normalizePhone(String input) {
    if (input.trim().isEmpty) return '';
    final digits = input.replaceAll(RegExp(r'[\s()-]'), '');
    final match = RegExp(r'^(?:\+?63|0)?(9\d{9})$').firstMatch(digits);
    return match == null ? null : '+63${match[1]}';
  }
}
