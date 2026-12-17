import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'RefillRonda Firebase is currently configured for Android.',
      );
    }
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    throw UnsupportedError(
      'RefillRonda Firebase is currently configured for Android.',
    );
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDFfm8013OY5O76TKx2O-ylIyhTVu3z8PM',
    appId: '1:32300409893:android:a29e1dbcffb744f9624bcc',
    messagingSenderId: '32300409893',
    projectId: 'refillronda',
    storageBucket: 'refillronda.firebasestorage.app',
  );
}
