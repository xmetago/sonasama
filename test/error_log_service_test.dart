import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:its19/services/error_log_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('whoboom-error-log-');
    try {
      Hive.init(dir.path);
    } catch (_) {
      // Aynı süreçte ikinci kez init çağrılırsa Hive zaten hazırdır.
    }
    await ErrorLogService.initialize();
    await ErrorLogService.clear();
  });

  tearDown(() async {
    await Hive.close();
    if (dir.existsSync()) {
      dir.deleteSync(recursive: true);
    }
  });

  test('son 50 hatayı saklar ve temizler', () async {
    for (var i = 0; i < 60; i++) {
      ErrorLogService.record('hata $i', StackTrace.empty, source: 'test');
    }
    await ErrorLogService.flush();

    final entries = await ErrorLogService.recent();
    expect(entries, hasLength(ErrorLogService.maxEntries));
    expect(entries.first['message'], 'hata 59');
    expect(entries.last['message'], 'hata 10');
    expect(entries.first['source'], 'test');
    expect(entries.first['timestamp'], isA<String>());

    await ErrorLogService.clear();
    expect(await ErrorLogService.recent(), isEmpty);
  });
}
