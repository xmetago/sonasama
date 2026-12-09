import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/firebase_options.dart';

void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('android options identify the whoboom project', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final options = DefaultFirebaseOptions.currentPlatform;
    expect(options.projectId, 'whoboom-b2c29');
    expect(options.appId, '1:444221142168:android:257fb5a091c80c6ef18ced');
    expect(options.messagingSenderId, '444221142168');
    expect(options.storageBucket, 'whoboom-b2c29.firebasestorage.app');
    expect(options.apiKey, isNotEmpty);
  });

  test('other platforms are not configured yet', () {
    for (final platform in <TargetPlatform>[
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.fuchsia,
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      expect(
        () => DefaultFirebaseOptions.currentPlatform,
        throwsA(
          isA<UnsupportedError>().having(
            (error) => error.message ?? '',
            'message',
            allOf(
              contains('henüz yapılandırılmadı'),
              contains('not configured for this platform yet'),
            ),
          ),
        ),
      );
    }
  });
}
