# Release imzalama

Play Store paketi debug anahtarıyla yüklenemez. Upload anahtarını bir kez üretin; `key.properties` ve anahtar dosyası git dışında kalır.

## 1. Anahtar deposu

Proje kökünden:

```bash
keytool -genkeypair -v -keystore android/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Komut depo parolasını, anahtar parolasını ve sertifika bilgilerini sorar. `android/upload-keystore.jks` dosyasını yedekleyin. Kaybederseniz aynı imzayla güncelleme yayınlayamazsınız.

## 2. key.properties

`android/key.properties` dosyasını oluşturun. `storeFile` yolu `android/app` klasörüne göredir.

```properties
storeFile=../upload-keystore.jks
storePassword=DEPO_PAROLASI
keyAlias=upload
keyPassword=ANAHTAR_PAROLASI
```

Bu dosya ve `*.jks` / `*.keystore` uzantıları `.gitignore` içindedir. Parolaları depoya yazmayın.

## 3. Derleme

`key.properties` varsa release derlemesi bu anahtarla imzalanır. Dosya yoksa Gradle uyarı basar ve yerel `flutter run --release` debug imzasıyla çalışmaya devam eder. Play Console'a ancak upload anahtarıyla imzalanmış AAB yüklenir.

Play App Signing'i Console'da açık tutun. Google, indirme anahtarını ayrıca yönetir; sizin sakladığınız upload anahtarıdır.

Anahtar oluştuktan sonra upload sertifikasının ve Play App Signing indirme sertifikasının SHA-1 / SHA-256 parmak izlerini Firebase projesine (`whoboom-b2c29`) ekleyin. Ayrıntı: `docs/FIREBASE.md`.
