import 'package:flutter/foundation.dart';

import '../utils/app_logger.dart';
import 'haykir_points_store.dart';
import 'hive_database_service.dart';

/// Kod yorumundaki üretim eşiği: `normalde 6.859`.
const double kHaykirMinDestekProduction = 6.859;

/// Debug derlemesinde tek destek yeter; kuralı yerelde denemek için.
const double kHaykirMinDestekDebug = 1.0;

double haykirMinDestek({bool? debugMode}) {
  final debug = debugMode ?? kDebugMode;
  return debug ? kHaykirMinDestekDebug : kHaykirMinDestekProduction;
}

/// 19 günü dolan haykırın puanını bir kez yazar.
///
/// Aynı haykırın iki kartı aynı anda kurulursa ikinci çağrı kilitten döner.
/// `scoringApplied` puan yazılmadan önce kaydedilir; çökme olursa puan
/// yinelenmez.
class HaykirScoring {
  HaykirScoring._();

  static final Set<String> inFlight = <String>{};

  static Future<bool> apply({
    required String haykirId,
    required int destek,
    required int kinaMa,
    required String authorEmail,
    bool? debugMode,
  }) async {
    if (haykirId.isEmpty) return false;
    if (!inFlight.add(haykirId)) return false;
    try {
      final haykirData = HiveDatabaseService.getHaykir(haykirId);
      if (haykirData == null) return false;
      if (haykirData['scoringApplied'] == 'true' ||
          haykirData['scoringApplied'] == true) {
        return false;
      }

      final author = authorEmail.trim().isNotEmpty
          ? authorEmail.trim()
          : (haykirData['authorEmail']?.toString() ??
              haykirData['userEmail']?.toString() ??
              '');
      if (author.isEmpty) {
        appLog('Haykır başlatan kişi bulunamadı: $haykirId');
        return false;
      }

      final minDestek = haykirMinDestek(debugMode: debugMode);
      final destekDouble = destek.toDouble();
      var isSuccess = false;
      var points = 0;
      var reason = '';
      if (destekDouble >= minDestek && destekDouble > kinaMa) {
        isSuccess = true;
        points = 19;
        reason = 'Haykır başarılı (destek > kınama)';
      } else if (destekDouble >= minDestek) {
        isSuccess = false;
        points = -19;
        reason = 'Haykır başarısız (destek < kınama)';
      } else {
        isSuccess = false;
        appLog('Haykır başarısız: destek ($destek) < eşik ($minDestek)');
      }

      await HiveDatabaseService.updateHaykir(haykirId, {
        'scoringApplied': 'true',
        'scoringDate': DateTime.now().toIso8601String(),
        'finalDestek': destek.toString(),
        'finalKinaMa': kinaMa.toString(),
        'isSuccess': isSuccess.toString(),
      });

      if (points != 0) {
        await HaykirPointsStore.add(
          email: author,
          points: points,
          reason: reason,
        );
      }
      return true;
    } catch (e) {
      appLog('Haykır puanlama kontrolü hatası: $e');
      return false;
    } finally {
      inFlight.remove(haykirId);
    }
  }
}
