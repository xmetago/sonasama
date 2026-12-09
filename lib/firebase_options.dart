// Firebase yapılandırması. Yalnızca Android değerleri tanımlı.
// Diğer platformlar henüz eklenmedi; google-services Gradle eklentisi kullanılmaz.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Varsayılan [FirebaseOptions].
///
/// Örnek:
/// ```dart
/// import 'firebase_options.dart';
/// // ...
/// await Firebase.initializeApp(
///   options: DefaultFirebaseOptions.currentPlatform,
/// );
/// ```
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'Firebase bu platform için henüz yapılandırılmadı (web). '
        'Firebase is not configured for this platform yet.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'Firebase bu platform için henüz yapılandırılmadı (iOS). '
          'Firebase is not configured for this platform yet.',
        );
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'Firebase bu platform için henüz yapılandırılmadı (macOS). '
          'Firebase is not configured for this platform yet.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'Firebase bu platform için henüz yapılandırılmadı (windows). '
          'Firebase is not configured for this platform yet.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'Firebase bu platform için henüz yapılandırılmadı (linux). '
          'Firebase is not configured for this platform yet.',
        );
      case TargetPlatform.fuchsia:
        throw UnsupportedError(
          'Firebase bu platform için henüz yapılandırılmadı (fuchsia). '
          'Firebase is not configured for this platform yet.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAEcXOGFUWrg6cn0PHvqL8tcYUJE5Hz0ow',
    appId: '1:444221142168:android:257fb5a091c80c6ef18ced',
    messagingSenderId: '444221142168',
    projectId: 'whoboom-b2c29',
    storageBucket: 'whoboom-b2c29.firebasestorage.app',
  );
}
