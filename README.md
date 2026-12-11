<p align="center">
  <img src="GrainCam/Resources/Assets.xcassets/Logo.imageset/Logo.png" width="120" alt="GrainCam logosu">
</p>

<h1 align="center">GrainCam</h1>

<p align="center">
  Daha iyi kadraj için yol gösteren, film tadında filtreleri olan kişisel bir iPhone kamerası.
</p>

<p align="center">
  <img alt="iOS 17+" src="https://img.shields.io/badge/iOS-17%2B-black">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-5-orange">
  <img alt="SwiftUI" src="https://img.shields.io/badge/SwiftUI-AVFoundation%20%C2%B7%20Vision%20%C2%B7%20Metal-blue">
  <img alt="Gizlilik" src="https://img.shields.io/badge/internet-yok-brightgreen">
</p>

<p align="center">
  <img src="docs/images/camera.png" width="250" alt="Manzara modunda kamera">
  &nbsp;
  <img src="docs/images/filters.png" width="250" alt="Filtre seçici">
  &nbsp;
  <img src="docs/images/settings.png" width="250" alt="Ayarlar ekranı">
</p>

<p align="center"><sub>Görüntüler Simülatör'deki test deseniyle alındı.</sub></p>

## Neler yapıyor

### Kompozisyon rehberi
GrainCam'in asıl işi, deklanşöre basmadan önce kadrajı düzeltmene yardım etmek.

| Mod | Ne söyler |
|---|---|
| **Otomatik** | Sahneyi Apple Vision ile tanır (yüz, vücut, yemek, içecek, gökyüzü, bina) ve uygun modu kendisi seçer. |
| **Manzara** | Ufku üçte bir çizgilerinden birine koyar; ön plan güzelse üst çizgiye, gökyüzü güzelse alt çizgiye. |
| **Kişi** | Kişiyi dikey çizgiye alır, baktığı yönde boşluk bırakır; ufuk başından geçerse ya da ayaklar kesilirse uyarır. |
| **Portre** | Gözleri üst çizgiye hizalar; başın üstü kesilirse ya da üstünde çok boşluk kalırsa uyarır. |
| **Yemek** | Tabakları tam üstten, katlı yemekleri 45° açıyla çekmeni söyler. |
| **İçecek** | Bardağı alt köşeye alır ve üstünde boşluk bırakır; köpük desenini tam üstten çekmeni söyler. |
| **Bina** | Dikey çizgilerin eğilmemesi için telefonu dik tutmanı ister. |

Ekranda bir ok, telefonu nereye taşıman gerektiğini gösterir. Hizalandığında çizgiler yeşile döner ve telefon hafifçe titrer. Üçte bir, merkez ve sol/sağ dikey şablonları elle de seçilebilir. Terazi, ufku düz tutmana, üstten çekimde de telefonu yere paralel tutmana yardım eder.

Rehber yalnızca önizlemenin üstünde görünür, kaydedilen fotoğrafa asla girmez.

### Film filtreleri
Önizlemede ve kaydedilen fotoğrafta birebir aynı sonucu veren 31 filtre. Hepsi, insanların telefonla düzenleme için paylaştığı ayar tariflerinden (pozlama, kontrast, sıcaklık, ton, solgunluk...) uyarlandı. İsimler ve görünümler bize ait.

> Natural · Diner · Pink Haze · Instant · Old Cam · Vintage · Flash · Beige · Coffee · 90s · Beach · Moody · Pastel · Lilac · Autumn · Noir · Bloom · Winter · Dreamy · Golden Hour · Cozy · Dusk · Tide · Sunny · Greenery · Ember · Digicam · Night Out · Vivid · Old Photo

Önizlemede sağa-sola kaydırarak filtre değiştirirsin. Gren her fotoğrafta aynı, sakin bir dokuda; çözünürlükle birlikte ölçeklenir, böylece 12 MP fotoğraf da önizlemedeki gibi görünür.

### Ayarlar
- **Gren:** Kapalı, Hafif, Normal, Güçlü.
- **İpuçlarını göster:** Kapatınca çizgiler ve uyarılar kalır, ipucu yazıları gizlenir.
- **Son filtre ve kılavuzu hatırla:** Uygulama kaldığın yerden açılır.
- **Filtresiz orijinali de kaydet:** Filtreli fotoğrafın yanına düz bir kopya da kaydeder.

### Gizlilik
İnternet bağlantısı, hesap, analiz ya da üçüncü taraf kütüphane yok. Fotoğraf arşivine yalnızca ekleme izni istenir; mevcut fotoğraflarını göremez.

## Kurulum

Gerekenler: Xcode 16+, [XcodeGen](https://github.com/yonaskolb/XcodeGen), iOS 17 ve üstü bir iPhone.

```bash
brew install xcodegen
xcodegen
open GrainCam.xcodeproj
```

`GrainCam.xcodeproj` üretilen bir dosyadır ve repoda yoktur; asıl ayarlar `project.yml` içinde. Dosya ekleyip silince `xcodegen` komutunu tekrar çalıştır.

Simülatörde kamera olmadığı için uygulama bir test deseni gösterir. Filtreleri telefonsuz denemek için bu yeterli.

### iPhone'a ücretsiz yükleme

1. Xcode > Settings > Accounts bölümünden Apple ID ile giriş yap.
2. GrainCam target > Signing & Capabilities > Team olarak "Personal Team" seç. Bundle ID başkası tarafından alınmışsa değiştir.
3. iPhone'u kabloyla bağla ve iPhone'da Ayarlar > Gizlilik ve Güvenlik > Geliştirici Modu'nu aç.
4. Xcode'da cihazını seçip Run (⌘R) yap.
5. İlk açılışta iPhone'da Ayarlar > Genel > VPN ve Aygıt Yönetimi bölümünden geliştiriciye güven.

Ücretsiz hesapla imzalanan uygulama 7 gün sonra açılmaz; tekrar Run yapmak yeterli, fotoğrafların ve ayarların silinmez.

## Nasıl çalışıyor

```
Kamera karesi ──► FilterPipeline ──► Metal önizleme
                  (LUT → vinyet → gren)       │
                        │                     └─ Kompozisyon rehberi (üst katman)
Deklanşör ─────────────►┘──► Display P3 JPEG ──► Fotoğraflar
```

| Klasör | İçerik |
|---|---|
| `App/` | Giriş noktası, kullanıcı ayarları |
| `Camera/` | Capture session, fotoğraf kaydetme, Simülatör test deseni |
| `Guide/` | Vision ile sahne ve konu bulma, sahne kuralları, terazi, rehber katmanı |
| `Filters/` | Renk tabloları (LUT), ayar tarifleri, filtreler, filtre hattı |
| `Views/` | Metal önizleme, SwiftUI arayüz, ayarlar |

Her filtrenin renk tablosu ilk kullanımda üretilir; açılışta seçili filtre önce, kalanlar arka planda hazırlanır. Kendi `.cube` dosyanla filtre eklemek için dosyayı `GrainCam/Resources/LUTs` klasörüne koy ve `FilmPreset.all` listesine ekle.

## Katkı

Kod değiştirmeden önce [AGENTS.md](AGENTS.md) dosyasını oku: önizleme ile kaydın aynı kalması, iş parçacıkları, kare yolunun hızlı kalması ve gizlilik kuralları orada.
