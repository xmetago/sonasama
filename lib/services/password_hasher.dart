import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Hesap şifresini düz metin olarak saklamaz.
///
/// Kayıt biçimi: `whb1:<tuz>:<sha256>`. Tuz her kullanıcı için ayrıdır.
/// Eski düz metin kayıtlar [verify] ile hâlâ doğrulanır; başarılı girişte
/// çağıran taraf [hashPassword] ile kalıcı kaydı günceller.
class PasswordHasher {
  PasswordHasher._();

  static const String scheme = 'whb1';

  static bool isHashed(String stored) {
    final parts = stored.split(':');
    return parts.length == 3 &&
        parts[0] == scheme &&
        parts[1].isNotEmpty &&
        parts[2].length == 64;
  }

  static String hashPassword(String password, {String? salt}) {
    final usedSalt = (salt == null || salt.isEmpty) ? _newSalt() : salt;
    final digest = sha256.convert(utf8.encode('$usedSalt:$password'));
    return '$scheme:$usedSalt:$digest';
  }

  /// Düz metin eski kayıtlar ve tuzlu özet aynı kapıdan geçer.
  static bool verify(String stored, String password) {
    if (isHashed(stored)) {
      final salt = stored.split(':')[1];
      return hashPassword(password, salt: salt) == stored;
    }
    return stored == password;
  }

  static String _newSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64Url.encode(bytes);
  }
}
