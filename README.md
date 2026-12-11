# GrainCam

Daha iyi fotoğraf çekmen için yol gösteren kişisel bir kamera uygulaması (SwiftUI, AVFoundation, Vision, Core Image/Metal).

- **Kompozisyon rehberi:** Üçte bir, merkez, sol/sağ dikey, portre, alçak/yüksek ufuk ve üstten çekim şablonları. Uygulama konuyu (yüz ya da ana nesne) bulur, okla nereye taşıman gerektiğini gösterir; hizalanınca çizgiler yeşile döner ve telefon titrer.
- **Otomatik mod:** Yüz varsa portre, telefon masaya paralelse üstten çekim, değilse üçte bir şablonunu seçer.
- **Terazi:** Ufku düz tutman için eğim çizgisi; üstten çekimde su terazisi.
- **Film filtreleri:** Canlı önizlemede ve kaydedilen fotoğrafta aynı sonuç.

## Kurulum

```bash
brew install xcodegen
xcodegen          # GrainCam.xcodeproj dosyasını project.yml'den üretir
open GrainCam.xcodeproj
```

Dosya ekleyip silince `xcodegen` komutunu tekrar çalıştır. `.xcodeproj` üretilen bir dosya, asıl ayarlar `project.yml` içinde.

## iPhone'a ücretsiz yükleme

1. Xcode > Settings > Accounts bölümünden Apple ID ile giriş yap.
2. GrainCam target > Signing & Capabilities > Team olarak "Personal Team" seç. Bundle ID başkası tarafından alınmışsa değiştir.
3. iPhone'u kabloyla bağla. iPhone'da Ayarlar > Gizlilik ve Güvenlik > Geliştirici Modu'nu aç.
4. Xcode'da cihazını seçip Run (⌘R) yap.
5. İlk açılışta iPhone'da Ayarlar > Genel > VPN ve Aygıt Yönetimi bölümünden geliştiriciye güven.

Ücretsiz hesapla uygulama 7 gün sonra açılmaz. Tekrar Run yapmak yeterli.

## Yapı

- `Camera/` — capture session, fotoğraf kaydetme, Simulator test görüntüsü
- `Guide/` — kompozisyon şablonları, Vision ile konu bulma, terazi, rehber katmanı
- `Filters/` — LUT (üretilen veya `.cube`), preset'ler, filtre hattı (LUT → vignette → grain)
- `Views/` — Metal önizleme, SwiftUI arayüz
