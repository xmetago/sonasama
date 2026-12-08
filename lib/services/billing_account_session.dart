/// Satın alma servisi ile çıkış arasındaki ince bağ.
///
/// [PlayBillingService] yüklenince kendi temizleyicisini buraya yazar.
/// Kimlik katmanı mağaza eklentisini doğrudan import etmez.
class BillingAccountSession {
  BillingAccountSession._();

  static void Function()? onLogout;

  static void clear() {
    onLogout?.call();
  }
}
