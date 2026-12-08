import 'package:hive_flutter/hive_flutter.dart';

/// İşlenmiş tüketilebilir satın alma kimlikleri. Bellekte kalan küme
/// uygulama kapanınca silinirdi; aynı makbuz yeniden açılışta ikinci kez
/// yıldıza çevrilebilirdi.
class CreditedPurchaseStore {
  CreditedPurchaseStore._();

  static const String boxName = 'credited_purchase_ids_v1';

  static Future<Box<String>> _box() async {
    if (Hive.isBoxOpen(boxName)) {
      return Hive.box<String>(boxName);
    }
    return Hive.openBox<String>(boxName);
  }

  static Future<Set<String>> load() async {
    final box = await _box();
    return box.values.toSet();
  }

  static Future<void> remember(String purchaseKey) async {
    if (purchaseKey.isEmpty) return;
    final box = await _box();
    await box.put(purchaseKey, purchaseKey);
  }

  static Future<bool> contains(String purchaseKey) async {
    if (purchaseKey.isEmpty) return false;
    final box = await _box();
    return box.containsKey(purchaseKey);
  }
}
