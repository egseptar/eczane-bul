# Cepte Sağlık — Eczane ve hastane rehberi

Modern, kurumsal arayüzlü ve konum tabanlı Nöbetçi Eczane arama Flutter uygulaması.

---

## 🌟 Özellikler

- 📍 **Konum Tabanlı Arama:** Anlık konumunuza göre en yakın nöbetçi ve açık eczaneleri listeleme.
- 🗺️ **Google Maps Entegrasyonu:** Eczane konumlarını harita üzerinde görüntüleme ve yol tarifi alma.
- 🌙 **Karanlık Mod (Dark Mode) Desteği:** Şık, göz yormayan modern karanlık mod teması.
- 💊 **Detaylı Eczane Bilgileri:** Telefon, adres, mesafe ve çalışma saatleri detayları.
- ⚡ **Hızlı API Servisi:** NosyAPI & CollectAPI yedekli nöbetçi eczane veri entegrasyonu.

---

## 🚀 Başlangıç

Türkiye saatiyle her gün 09.00’dan 19.00’a kadar Yakındaki, diğer saatlerde Nöbetçi açılır. Yenileme ve sekme geçişleri kullanıcının seçimini korur. Saat kuralı nöbet veya açık olma bilgisi üretmez.

### Geliştirme ve doğrulama

Kilit dosyasıyla uyumlu Flutter 3.32.8, Android için JDK 17 ve sunucu testleri için Node.js 22 kullanın. Uygulama adı Cepte Sağlık, depo ve Dart paket adı Eczane Bul.

```sh
flutter pub get --enforce-lockfile
node --test server/worker.test.mjs
flutter test --no-pub --dart-define=CAPTURE_SCREENS=true
flutter analyze --no-pub
flutter build web --no-pub
flutter build apk --debug --no-pub
```

GitHub Actions içindeki **Uygulama kontrolleri** iş akışı push, pull request veya elle başlatma ile çalışır. **ekran-goruntuleri** çıktısı ilk açılış, ana ekran ve iki farklı genişlikte 112 ekranının PNG dosyalarını içerir. Yerel çıktı dizini `build/screens/`. Testler deneme kayıtları kullanır ve 112’yi aramaz. Gerçek cihazda konum, yönlendirme, harita ve erişilebilirlik kontrollerini ayrıca yapın.

### Canlı veriyi etkinleştirme

GitHub Actions için **Settings → Secrets and variables → Actions → Variables** altında `API_BASE_URL` depo değişkenine yayımlanmış sunucunun HTTPS kök adresini girin. Ardından iş akışını yeniden çalıştırıp yeni APK’yı yükleyin. Adres derleme sırasında uygulamaya eklenir. Buraya sağlayıcı anahtarı yazmayın. Adres verilmezse hastane ve eczane listeleri yerine harici Google Haritalar araması sunulur. Harita sonucu nöbeti doğrulamaz.

Anahtar olmadan uygulama arayüzü açılır. Veri kaynağı yokken örnek sonuç gösterilmez. Önce eski sürümlerde paylaşılmış anahtarları sağlayıcı konsollarından iptal edip yenileyin. Git geçmişinde kalmış olabilirler.

1. `server/worker.mjs` bir Cloudflare Worker modülüdür. `server/wrangler.toml` için kendi HTTPS alan adınızı ve rotanızı ayarlayın. Varsayılan herkese açık önizleme kapalıdır. Yayın öncesi erişim kontrolü, istek sınırı ve sağlayıcı kotaları tanımlayın. İstek adresleri konum içerebilir, erişim günlüklerinde sorgu dizelerini saklamayın.
2. Worker gizli değişkenlerinde Google Places Web Service (Legacy) için `GOOGLE_API_KEY`, nöbet sorgusu için `NOSY_API_KEY` veya `COLLECT_API_KEY` tanımlayın. İkisi de varsa önce NosyAPI denenir. Web istemcisi için `WEB_ORIGIN` değerine tam site kökenini yazın. CORS tek başına yetkilendirme sağlamaz.
3. Sunucuyu kendi hesabınızda yayımlayın. Flutter’a yalnızca HTTPS kök adresini verin. Örnekteki alan adını değiştirin.

```sh
flutter run --dart-define=API_BASE_URL=https://api.example.org
```

Mobil harita için ayrıca `--dart-define=MAPS_ENABLED=true` kullanın. Android’de Gradle işleminin ortamında `MAPS_API_KEY` tanımlayın. iOS’ta yerel `ios/Flutter/Maps.xcconfig` dosyasına `MAPS_API_KEY = ...` satırı ekleyin. Platformlara ayrı, paket ve imza kısıtlı SDK anahtarları verin. Android geliştirme kimliği `com.example.eczane_bul` ve reklam kimlikleri test amaçlıdır. Mağazaya göndermeden önce kendi kimliklerinizi ve imzalama ayarlarınızı kullanın.

Web sürümünde yerleşik harita kapalıdır. Cihaz adres çözümlemeyi desteklemiyorsa nöbet verisini il ve ilçe yazarak sorgulayın. Merkez doğrulanmadığında mesafe gösterilmez. Sunucu veya cihaz hatası durumunda gitmeden önce eczaneyi arayarak teyit edin.

Başlıklarda [Inter](https://github.com/google/fonts/tree/main/ofl/inter), metinlerde [Source Sans 3](https://github.com/google/fonts/tree/main/ofl/sourcesans3) yazı tipinden türetilen Cepte Sans (500, 600 ve 700) kullanılır. Menü → Görünüm varsayılan olarak sistem temasını izler. Açık veya Koyu seçimi cihazda saklanır. Lisansları `assets/fonts/OFL.txt` ve `assets/fonts/SourceSans3-OFL.txt` dosyalarındadır.

### Şikâyet rehberi

Rehberde arama ve seçim cihazda işlenir. Seçim hastane sorgusuna eklenmez. Hastaneler mesafeye göre listelenir. Branş, randevu ve acil servis kapasitesi doğrulanmamıştır. Rehber içeriğini yayımlamadan önce bir sağlık uzmanına inceletin.

## 📁 Proje Yapısı

```
lib/
├── app/          # Temel tema ve uygulama yapılandırması
├── core/         # API sabitleri, temalar ve yardımcı araçlar
├── data/         # Servisler ve veri kaynakları
├── features/     # Ekranlar ve UI bileşenleri
└── models/       # Veri modelleri
```

---

## 📄 Lisans
Bu proje MIT lisansı ile lisanslanmıştır.

