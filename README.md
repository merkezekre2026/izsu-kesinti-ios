# İzsu Su Kesinti (iOS)

İzmir'deki su kesintilerini [izsu.gov.tr](https://izsu.gov.tr/bilgi-merkezi/ariza-ve-bakim-bilgisi-sorgulama) üzerinden okuyup gösteren iPhone uygulaması. İZSU'nun resmî uygulaması değildir.

## Neler var

- **Bugün:** takip ettiğin yerde suyun ne zaman geleceği. Arkadaki su, tahmini bitiş saatine doğru yükselir.
- **Saat çizelgesi:** bütün kesintiler tek bir zaman ekseninde.
- **Kesintiler:** arıza ve planlı çalışmalar; ilçe, mahalle veya sokağa göre arama ve filtre.
- **Harita:** ilçe bazında etkilenen mahalle sayısı.
- **Takip:** 30 ilçe ve 1299 mahalle arasından seçim.
- **Bildirimler:** yeni kesinti, planlı kesintiden 1 saat önce ve tahmini bitişte.
- **Widget** (ana ekran ve kilit ekranı) ve **Canlı Etkinlik** (Dynamic Island).
- Çevrimdışıyken son alınan bilgi, koyu görünüm, Dynamic Type, VoiceOver etiketleri, "Hareketi Azalt" desteği.

## Çalıştırma

Xcode 16 veya üstü gerekir. Uygulama iOS 17+ çalışır.

1. `IzsuKesinti.xcodeproj` dosyasını aç.
2. Gerçek cihazda çalıştıracaksan iki hedefte de (`IzsuKesinti`, `IzsuWidgetExtension`) *Signing & Capabilities* altından takımını seç. Gerekirse `com.izsukesinti.app` kimliğini kendine ait bir kimlikle değiştir (widget kimliği bunun `.widget` eklenmiş hâli olmalı).
3. Çalıştır.

## Yapı

| Yol | İçerik |
| --- | --- |
| `IzsuKit` | Veri: sayfa okuma, modeller, takip eşleştirme, ilçe/mahalle rehberi |
| `App` | SwiftUI ekranları, bildirimler, canlı etkinlik |
| `Widget` | Widget ve canlı etkinlik görünümleri |
| `Shared` | Uygulama ile widget'ın ortak renk, su ve zaman kodu |

```bash
swift test --package-path IzsuKit
```

## Veri nereden geliyor

İZSU'nun herkese açık bir kesinti API'si belgelenmiş değil. Uygulama, "Arıza ve Bakım Bilgisi Sorgulama" sayfasının veri akışını (`RSC: 1` başlığıyla, olmazsa HTML) okur. Site yapısı değişirse uygulama "kesinti yok" demez, sayfanın okunamadığını söyler; düzeltilecek yer `IzsuKit/Sources/IzsuKit/OutageParser.swift`.

## Sınırlar

- Saatler İZSU'nun tahminidir. Süresi dolup listede kalan arızalarda uygulama suyun geldiğini iddia etmez.
- Sunucu olmadığı için anlık bildirim yoktur: yeni kesintiler, iOS'un arka planda yenilemeye izin verdiği aralıklarla fark edilir.
- Haritadaki işaretler kesinti noktasını değil ilçe merkezini gösterir.

## Teşekkür

İlçe ve mahalle listesi [turkiyeapi](https://github.com/ubeydeozdmr/turkiye-api) veri setinden alınmıştır. İlçe merkezi koordinatları yaklaşıktır.

## Ekran görüntüleri

GitHub Actions iş akışı (`.github/workflows/ios.yml`) uygulamayı macOS'ta derler, simülatörde sabit bir örnek veriyle (30.12.2026, 16:30) açar ve görüntüleri `docs/screenshots` klasörüne kaydeder.
