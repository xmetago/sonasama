# Firebase

Proje kimliği: `whoboom-b2c29`. Android uygulaması `lib/firebase_options.dart` içindeki `DefaultFirebaseOptions.android` ile açılır. `main.dart` bu seçenekleri yalnızca Android'de `Firebase.initializeApp` çağrısına verir. Başlatma başarısız olursa uygulama kapanmaz; kayıtlar Hive'da durur. iOS, web, macOS, Windows ve Linux henüz yapılandırılmadı.

`google-services` Gradle eklentisi kullanılmaz. `android/app/google-services.json` yalnızca yerelde durur ve `.gitignore` ile depoya girmez (`google-services.json`).

`firebase_options.dart` içindeki API anahtarı bir sır değildir. Firebase istemci kimliğidir; uygulama paketinin içine gömülür ve depoda kalabilir. Google Cloud Console'da bu anahtarı kısıtlayın: **API key** → uygulama kısıtlaması **Android uygulamaları**, paket adı `com.nasrullah.whoboom` ve uygulamanın SHA-1 parmak izi.

Anahtar deposu oluştuktan sonra (`docs/RELEASE_SIGNING.md`) release ve Play App Signing SHA-1 / SHA-256 parmak izlerini Firebase Console'da Android uygulamasına ekleyin. Debug imzası ile release imzası farklıdır; Play'in indirme anahtarı da ayrıdır. Eksik parmak izi, Auth ve Storage çağrılarını reddeder.
