# WhoBoom markası

Uygulama ikonu düz, marka yeşili (`#34DFAE`, `SeyirTokens.brand`) zemin üzerinde kalın beyaz **W** monogramıdır. Bu dosyalar yer tutucudur; tasarımcı ikonu geldiğinde aynı dosya adlarının üzerine konur.

## Yeniden üretmek

Pillow kurulu bir Python yeter. Yeni bir pub paketi eklenmez.

```bash
python tool/branding/render_app_icon.py
```

Betik şunları yazar:

| Çıktı | Ne işe yarar |
| --- | --- |
| `assets/branding/app_icon_1024.png` | Köşeleri yuvarlak 1024 ana ikon |
| `assets/branding/play_store_icon_512.png` | Play Store 512 ikon. Köşe şeffaflığı yok; mağaza maskeyi kendisi uygular |
| `assets/branding/feature_graphic.png` | 1024×500 özellik grafiği: yeşil zemin, ikon ve "WhoBoom" |
| `android/app/src/main/res/mipmap-*/ic_launcher.png` | mdpi 48, hdpi 72, xhdpi 96, xxhdpi 144, xxxhdpi 192 |
| `android/app/src/main/res/mipmap-*/ic_launcher_foreground.png` | Uyarlanabilir ikon ön planı (108 dp tuval, güvenli alan) |
| `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` | Arka plan rengi `#34DFAE`, ön plan yukarıdaki PNG |
| `android/app/src/main/res/values/colors.xml` | `ic_launcher_background` |
| `android/app/src/main/res/drawable*/splash_icon.png` | Açılışta ortalanan beyaz W |
| `android/app/src/main/res/drawable/launch_background.xml` ve `drawable-v21` | Marka rengi zemin + ortada ikon |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/` | `Contents.json` içindeki boyutların PNG'leri. iOS maskesi için tam dolu, köşesi kesilmemiş kare |

`AndroidManifest.xml` yuvarlak ikon (`ic_launcher_round`) istemiyor. O dosya üretilmez.

Yazı için betik sırayla `lib/fonts/cocon_regular.otf`, Inter Bold ve DejaVu Sans Bold arar.

## Tasarımcı ikonuyla değiştirmek

1. Aynı piksel boyutlarında PNG üretin. Android ön planında önemli çizim, 108 dp tuvalin ortadaki yaklaşık 66 dp alanının içinde kalsın; dışı maskeyle kırpılabilir.
2. Play ikonu 512×512, şeffaflıksız ve tam dolu olsun.
3. Özellik grafiği 1024×500 kalsın.
4. Dosyaları yukarıdaki yollara koyun. XML renk hâlâ `#34DFAE` ise `ic_launcher.xml` değişmez.
5. Açılış zemini marka rengi kalsın; ortadaki görseli `splash_icon.png` olarak density klasörlerine koyun.

Betiği tasarımcı dosyalarının üzerine çalıştırmayın; monogramı geri yazar.
