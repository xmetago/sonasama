import 'hive_database_service.dart';

/// Haykır başarı puanı. Kayıt haykır kutusunda `user_points_` önekiyle durur;
/// haykır listesi bu anahtarı zaten ayıklar. Puan ekranı buradan okur.
class HaykirPointsStore {
  HaykirPointsStore._();

  static String keyFor(String email) =>
      'user_points_${email.trim().toLowerCase()}';

  static int totalFor(String email) {
    if (email.trim().isEmpty) return 0;
    try {
      final box = HiveDatabaseService.getHaykirBox();
      final existing = box.get(keyFor(email));
      if (existing is! Map) return 0;
      return int.tryParse(existing['totalPoints']?.toString() ?? '') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<int> add({
    required String email,
    required int points,
    required String reason,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty || points == 0) return totalFor(email);
    final box = HiveDatabaseService.getHaykirBox();
    final storageKey = keyFor(normalized);
    final existing = box.get(storageKey);
    var current = 0;
    final history = <Map<String, dynamic>>[];
    if (existing is Map) {
      current = int.tryParse(existing['totalPoints']?.toString() ?? '') ?? 0;
      final rawHistory = existing['history'];
      if (rawHistory is List) {
        for (final item in rawHistory) {
          if (item is Map) {
            history.add(Map<String, dynamic>.from(item));
          }
        }
      }
    }
    final next = current + points;
    history.add({
      'points': points.toString(),
      'reason': reason,
      'date': DateTime.now().toIso8601String(),
    });
    await box.put(storageKey, {
      'totalPoints': next.toString(),
      'history': history,
      'lastUpdated': DateTime.now().toIso8601String(),
    });
    return next;
  }
}
