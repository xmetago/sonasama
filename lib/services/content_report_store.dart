import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

/// Kullanıcı içeriği şikayetleri. Admin sayfası bu listeyi gösterir.
class ContentReportStore {
  ContentReportStore._();

  static const String boxName = 'content_reports_v1';
  static const String _key = 'reports';
  static const List<String> reasons = <String>[
    'Spam',
    'Taciz/nefret',
    'Uygunsuz içerik',
    'Diğer',
  ];

  static Future<Box<dynamic>> _box() async {
    if (Hive.isBoxOpen(boxName)) return Hive.box<dynamic>(boxName);
    return Hive.openBox<dynamic>(boxName);
  }

  static Future<void> add({
    required String contentType,
    required String contentId,
    required String reason,
    String? reporterEmail,
    String? authorEmail,
    String? summary,
  }) async {
    final box = await _box();
    final list = _read(box);
    list.insert(0, <String, dynamic>{
      'id': const Uuid().v4(),
      'contentType': contentType,
      'contentId': contentId,
      'reason': reason,
      'reporterEmail': reporterEmail ?? '',
      'authorEmail': authorEmail ?? '',
      'summary': summary ?? '',
      'createdAt': DateTime.now().toIso8601String(),
    });
    await box.put(_key, list);
  }

  static Future<List<Map<String, dynamic>>> all() async {
    final box = await _box();
    return _read(box);
  }

  static List<Map<String, dynamic>> _read(Box<dynamic> box) {
    final raw = box.get(_key);
    if (raw is! List) return <Map<String, dynamic>>[];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}
