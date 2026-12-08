# Play Console kontrol listesi — WhoBoom

Paket adı `com.nasrullah.whoboom`, görünen ad **WhoBoom**. Sürüm `pubspec.yaml` içindeki `version` alanındadır (`1.0.0+1`: sürüm adı `1.0.0`, `versionCode` `1`).

Bu liste koddaki davranışa göredir. Gizlilik politikası sayfasındaki genel metin (çerez, reklam ortağı, konum) kodla birebir değildir; formda kodu esas alın.

## Veri güvenliği formu

### Nerede duruyor

Asıl kayıt cihazdaki Hive kutularındadır (`HiveDatabaseService`): yargıç adı, e-posta, ülke, şifre özeti, yemin, hesap bayrakları, isteğe bağlı telefon alanı (kayıt ekranı telefon sormaz; modelde alan vardır), profil görseli yolu, davalar, yorumlar, deliller, albümler, arkadaşlıklar, ayarlar, haykırışlar, içerik şikayetleri (`content_reports_v1`).

Sohbet metni ve ekleri önce yerelde durur. Firebase yapılandırılmışsa `ChatServiceFirestore` mesajları Firestore'a, dosya ve sesi Storage'a yazar. Firebase yoksa bu adımlar hata verip yerel kayda düşer; `main.dart` Firebase'i başlatamazsa uygulamayı durdurmaz.

`SharedPreferences`: hatırlanan e-posta ve "beni hatırla". Şifre burada tutulmaz; açılışta `remembered_password` anahtarı silinir. Yıldız bakiyesi de bu depodadır (`UserStarBalanceStore`).

Konum, rehber, reklam kimliği ve analitik SDK'sı yok. `firebase_messaging` bağımlılığı kodda çağrılmıyor. Supabase bağımlılığı yok.

### Şifreleme ve özet

- Şifre `PasswordHasher` ile `whb1:<tuz>:<sha256>` olarak saklanır. Tuz kullanıcıya özeldir. Eski düz metin kayıtlar girişte doğrulanır ve başarılı girişte özetlenir.
- Hive kutuları şifreli açılmaz (AES yok). Cihazdaki dosya, işletim sisteminin uygulama alanı korumasına kalır.
- Ağ gidişi (Firebase, Play Billing, bağlantı açma) platformun HTTPS yolunu kullanır.
- Formda "aktarımda şifreli" için ağ yanıtı evet, "depoda şifreli" için yerel Hive yanıtı hayır denebilir. Şifre alanının kendisi özetlenmiştir; bu, tüm veritabanının şifrelenmesi değildir.

### Toplanan veri — önerilen yanıtlar

Play "toplama"yı cihaz dışına çıkma olarak sorar. Firebase kapalıyken hesap ve içerik cihazdan çıkmaz. Firebase açıksa aşağıdaki satırlar toplanmış sayılır.

| Veri | Cihazda | Cihaz dışında (Firebase açıksa) | Zorunlu mu |
| --- | --- | --- | --- |
| Ad (yargıç adı) | Hive | Hayır, sohbet belgesine yazılmıyorsa | Hesap için evet |
| E-posta | Hive | Şifre sıfırlama e-postası Firebase Auth ile | Hesap için evet |
| Telefon | Alan var, kayıt formu sormuyor | Hayır | Hayır |
| Şifre | Yalnızca tuzlu SHA-256 | Auth sıfırlama / güncelleme Firebase'e gider; düz şifre Hive'a yazılmaz | Hesap için evet |
| Kullanıcı içeriği (dava, haykır, yorum, delil, albüm) | Hive | Sohbet mesajı ve ekleri Firestore / Storage | Uygulama işlevi |
| Ses | Sesli mesaj, mikrofon izni | Storage `audio_messages/` | İsteğe bağlı |
| Fotoğraf / dosya | Galeri veya dosya seçici, yerel delil | Sohbet eki Storage | İsteğe bağlı |
| Satın alma | Yıldız bakiyesi ve işlenen sipariş kimliği yerelde | Ödeme Play Billing üzerinden; uygulama kart verisi tutmaz | İsteğe bağlı |
| Uygulama hataları | Son 50 kayıt `app_error_log` kutusunda, yalnızca debug ve admin ekranında | Hayır | Hayır |

Konum, kişiler, takvim, reklam kimliği, finansal kart bilgisi: toplanmıyor.

### Paylaşım

Üçüncü tarafla reklam veya analitik paylaşımı yok. Veri satışı yok. Firebase, uygulama işlevi için işlemcidir (sohbet, dosya, şifre sıfırlama). Formun "üçüncü taraflarla paylaşılıyor mu?" sorusuna, reklam ağı olmadığı için **hayır** denir. Firebase'i "hizmet sağlayıcı" olarak ayrıca belirtmek Console'un o yılki metnine bağlıdır; kod bir reklam ortağına veri göndermez.

### Hesap silme

Kullanıcı yolu: **Hesap ve Gizlilik** → **Hesabımı sil**. E-posta adresi yeniden yazılarak onaylanır (`hesap_gizlilik_ayarlari_page.dart`, anahtar `delete-account`).

`AccountDeletionService.deleteAccount` şunları siler:

- Kullanıcının Hive verisi (kayıt, davalar, deliller, arkadaşlıklar)
- Arkadaş kategorileri
- Yerel sohbet
- Hatırlanan e-posta, beni hatırla ve yıldız bakiyesi
- Firebase açıksa Firestore mesajları / konuşmalar ve Storage'da `chat_files/` ile `audio_messages/`

`AccountDeletionService.webAccountDeletionUrl` boştur. Play, uygulama dışı bir silme adresi istiyorsa bu sabiti doldurun. `deleteAuthUserIfPresent` yerel kaydı siler; Firebase Auth `user.delete()` henüz bağlı değildir. Bunu formda "uygulama içi silme var, Auth kullanıcısı ayrıca silinmiyor" diye not edin.

### Reklam ve uygulama içi satın alma

- Reklam SDK'sı yok. Admin panelindeki reklam kataloğu Hive'dadır; kullanıcı akışında `getAllActiveReklamlar` çağrısı yok. **Reklam içeriyor mu: Hayır.** Katalog ileride gösterilirse bu yanıt değişir.
- Uygulama içi ürün: tüketilebilir yıldızlar, Play Billing (`in_app_purchase`). SKU'lar `PlayBillingService.kStarProducts`: `whoboom_stars_small` 50, `whoboom_stars_medium` 150, `whoboom_stars_large` 500. Ayrıntı: `docs/play_billing_yildiz_setup.md`.

## İçerik derecelendirme

Anket notları, kodun bugünkü haline göre:

- Uygulama sosyal bir mahkeme oyunudur. Kullanıcılar dava, haykırış, yorum, delil, albüm, sohbet metni, görsel ve ses paylaşır. **Kullanıcı içeriği: evet.** Kullanıcılar birbirine içerik gönderir.
- Şikayet: haykır, dava ve yorum menüsünde **Şikayet et** (`ContentReportMenuButton`). Gerekçeler: Spam, Taciz/nefret, Uygunsuz içerik, Diğer. Kayıt yerelde durur ve admin sayfasında **İçerik şikayetleri** listelenir. Aynı menüden **Kullanıcıyı engelle** vardır. Ayrı bir moderasyon ekibi veya sunucu kuyruğu yoktur.
- Konum paylaşımı yok. Serbest internet erişimi var (`INTERNET`).
- Dijital satın alma var (yıldız).
- Şiddet, kumar veya gerçek para ödülü vaat eden bir akış yok. Ceza metinleri oyun içi metindir.
- Gizlilik metni 13 yaş altını yasaklar. Kodda yaş doğrulaması yoktur. Hedef kitle: çocuklar için tasarlanmadı; önerilen yaş grubu 13+. "Çocuklara yönelik" sorusuna hayır.

## İzinler

`android/app/src/main/AndroidManifest.xml`:

| İzin | Neden |
| --- | --- |
| `INTERNET` | Firebase, Play Billing, bağlantı açma |
| `ACCESS_NETWORK_STATE` | Ağ durumu |
| `POST_NOTIFICATIONS` | Dava ve haykır sonrası yerel bildirim. İzin, ilk içerikten sonra açıklama diyaloğuyla istenir |
| `VIBRATE` | Bildirim |
| `RECORD_AUDIO` | Sesli mesaj (`AudioMessageService`, `Permission.microphone`) |

Debug ve profile manifestleri yalnızca geliştirme `INTERNET` satırını yineler.

Eklentiler derlemede galeri veya dosya erişim izni ekleyebilir (`image_picker`, `file_picker`). Bunlar delil, albüm, profil ve sohbet eki içindir. Konum izni yok.

## Mağaza metni

Kısa açıklama (80 karakter sınırı):

```text
Haykır, dava aç, delil sun ve arkadaşlarınla hüküm ver.
```

Tam açıklama:

```text
WhoBoom, arkadaşlarınla oynanan bir mahkeme oyunudur.

Haykırışını paylaş, dava aç, delil ekle ve hüküm ver. Yorum yaz, davete katıl, sesli mesaj gönder. Beğenmediğin içeriği şikayet et veya kullanıcıyı engelle.

Yıldızlar uygulama içinden, Google Play üzerinden alınır. Hesabını istediğin zaman Hesap ve Gizlilik ayarlarından silebilirsin.

WhoBoom 13 yaş altı için değildir.
```

## Yayın adımları

1. `pubspec.yaml` içinde `version` değerinin `+` sonrasını (versionCode) her Play yüklemesinde bir artırın. Sürüm adını kullanıcıya görünen numaraya göre güncelleyin. Gradle sürümleri bu dosyadan gelir; `android/app/build.gradle.kts` içindeki SDK / AGP / Kotlin satırlarını elle değiştirmeyin.
2. İmza: `docs/RELEASE_SIGNING.md`. `android/key.properties` yoksa release derlemesi debug anahtarıyla biter ve Play kabul etmez.
3. Kontrol (Windows): `powershell -File tool/release_check.ps1`  
   Bu komut `flutter analyze`, `flutter test` ve `flutter build appbundle --release` çalıştırır.
4. Paket: `build/app/outputs/bundle/release/app-release.aab`
5. Play Console'da iç teste yükleyin. Yıldız SKU'ları etkin olsun. Data safety, içerik derecesi ve hedef kitle formlarını bu dosyadaki yanıtlara göre doldurun.
6. Hesap silme URL'si istenirse `AccountDeletionService.webAccountDeletionUrl` doldurulmadan formu kapatmayın.

Bilinen test notu: `chat list light` ile, Play Billing olmayan ortamda `hediye light` daha önce de düşebiliyor. Yayın kararında bu iki adı ayrıca doğrulayın.
