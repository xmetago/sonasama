import 'package:hive_flutter/hive_flutter.dart';

import '../utils/app_logger.dart';

/// Son uygulama hatalarını Hive'da tutar. Yeni paket gerektirmez.
///
/// En fazla [maxEntries] kayıt kalır. Kutu açılmadan gelen hatalar
/// [appLog] ile yazılır; kutu hazırsa ayrıca saklanır.
class ErrorLogService {
  ErrorLogService._();

  static const String boxName = 'app_error_log';
  static const int maxEntries = 50;
  static const String _key = 'entries';

  static Box<dynamic>? _box;
  static Future<void> _queue = Future<void>.value();
  static String? _lastSignature;
  static DateTime? _lastAt;

  static Future<void> initialize() async {
    await _open();
  }

  /// Kuyruktaki yazmalar bitene kadar bekler. Testler bunu kullanır.
  static Future<void> flush() => _queue;

  static void record(
    Object error,
    StackTrace stack, {
    required String source,
  }) {
    final message = error.toString();
    final stackText = stack.toString();
    appLog('[$source] $message');
    if (stackText.isNotEmpty) {
      appLog(stackText);
    }
    final signature = '$message\n${_clip(stackText, 180)}';
    final now = DateTime.now();
    if (_lastSignature == signature &&
        _lastAt != null &&
        now.difference(_lastAt!) < const Duration(milliseconds: 200)) {
      return;
    }
    _lastSignature = signature;
    _lastAt = now;
    final entry = <String, dynamic>{
      'timestamp': now.toIso8601String(),
      'source': source,
      'message': _clip(message, 500),
      'stack': _clip(stackText, 2000),
    };
    _queue = _queue.then((_) => _append(entry)).catchError((Object failure) {
      appLog('Hata kaydı yazılamadı: $failure');
    });
  }

  static Future<List<Map<String, dynamic>>> recent() async {
    try {
      final box = await _open();
      final list = _read(box);
      return list.reversed.toList();
    } catch (e) {
      appLog('Hata günlüğü okunamadı: $e');
      return <Map<String, dynamic>>[];
    }
  }

  static Future<void> clear() async {
    await flush();
    try {
      final box = await _open();
      await box.put(_key, <Map<String, dynamic>>[]);
    } catch (e) {
      appLog('Hata günlüğü temizlenemedi: $e');
    }
  }

  static Future<void> _append(Map<String, dynamic> entry) async {
    final box = await _open();
    final list = _read(box);
    list.add(entry);
    while (list.length > maxEntries) {
      list.removeAt(0);
    }
    await box.put(_key, list);
  }

  static List<Map<String, dynamic>> _read(Box<dynamic> box) {
    final raw = box.get(_key);
    if (raw is! List) return <Map<String, dynamic>>[];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<Box<dynamic>> _open() async {
    final current = _box;
    if (current != null && current.isOpen) return current;
    if (Hive.isBoxOpen(boxName)) {
      _box = Hive.box<dynamic>(boxName);
      return _box!;
    }
    _box = await Hive.openBox<dynamic>(boxName);
    return _box!;
  }

  static String _clip(String value, int max) {
    if (value.length <= max) return value;
    return value.substring(0, max);
  }
}
