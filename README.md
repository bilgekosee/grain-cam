# GrainCam

Daha iyi fotoğraf çekmen için yol gösteren kişisel bir kamera uygulaması (SwiftUI, AVFoundation, Vision, Core Image/Metal).

- **Sahne modları:** Manzara, Kişi, Portre, Yemek, İçecek ve Bina için fotoğrafçılık kurallarına göre rehber. Örn. manzarada ufku üçte bir çizgisine koyar; kişi bakış yönünün önünde boşluk bırakacak şekilde dikey çizgiye alınır ve ufuk başından geçerse uyarır; portrede gözler üst çizgide; yemek için üstten ya da 45°, içecek için L kompozisyonu; binada telefonun dik tutulmasını ister. Okla nereye taşıman gerektiğini gösterir; hizalanınca çizgiler yeşile döner ve telefon titrer.
- **Otomatik mod:** Sahneyi Apple Vision ile tanır (yüz, vücut, yemek, içecek, gökyüzü, bina...) ve uygun sahne modunu kendisi seçer. Üçte bir, merkez ve sol/sağ dikey şablonları elle de seçilebilir.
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
