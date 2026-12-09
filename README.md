# Karbon Ayak İzi

Şirket, fabrika ve diğer kurumların karbon ayak izini hesaplayan bir **Flutter** uygulaması. Tesislerin aylık tüketimleri girilir; uygulama emisyonları **aylık ve yıllık** olarak hesaplar, yılları ve tesisleri **karşılaştırır**.

Hesaplamalar **GHG Protocol** (Sera Gazı Protokolü) yaklaşımına göre **Kapsam 1, 2 ve 3** olarak ayrılır.

**Uygulamayı açın:** https://simaykrt.github.io/karbon-ayak-izi/

Aynı uygulama telefonda da çalışır:
- **iPhone:** Linki Safari'de açın; **Paylaş → Ana Ekrana Ekle** ile uygulama gibi kullanılabilir.
- **Android:** APK dosyası GitHub Actions'ta üretilir (**Actions → Mobil uygulama (APK) → Artifacts**).

Uygulamanın kodu [mobil/](mobil/) klasöründedir. Ayrıntılar için [mobil/README.md](mobil/README.md) ve [mobil/KOD_REHBERI.md](mobil/KOD_REHBERI.md) dosyalarına bakın.

## Ekranlar

| Ekran | Ne yapar? |
|---|---|
| **Giriş** | E-posta ve şifreyle giriş, "beni hatırla" |
| **Özet** | Seçili tesis ve yılın toplam emisyonu, geçen yıla göre değişim, kapsamlar, aylık grafik, en büyük 5 kaynak, azaltım hedefi |
| **Veri Girişi** | Tesis ve ay seçilerek tüketim miktarları (elektrik, doğal gaz, yakıtlar, su, atık, seyahat, nakliye…) girilir; emisyon anında hesaplanır |
| **Karşılaştırma** | İki yılın aylık karşılaştırması, kaynak bazında farklar, tesislerin karşılaştırması |
| **Tesisler** | Tesis kartları ve detay sayfası; sistem yöneticisi tesis ekler, düzenler, siler |
| **Kullanıcılar** | Sistem yöneticisi kullanıcı ekler, düzenler, siler, rol ve tesis atar; her kullanıcının ekranlarını önizler |

## Roller ve demo hesaplar

| Rol | Ekranlar | Tesisler |
|---|---|---|
| **Sistem yöneticisi** | Özet, Veri Girişi, Karşılaştırma, Tesisler, Kullanıcılar | Tümü |
| **Personel** | Özet, Veri Girişi, Karşılaştırma | Kendisine atananlar |
| **Genel müdür** | Özet, Karşılaştırma, Tesisler | Tümü |
| **Tesis müdürü** | Özet, Karşılaştırma | Yalnızca kendi tesisi |

Demo hesapların hepsinin şifresi `123456`:

| Rol | E-posta | Tesisler |
|---|---|---|
| Sistem yöneticisi | yonetici@karbon.com | Tümü |
| Genel müdür | genelmudur@karbon.com | Tümü |
| Tesis müdürü | gebze.mudur@karbon.com | Gebze Üretim Tesisi |
| Tesis müdürü | antalya.mudur@karbon.com | Antalya Sahil Oteli |
| Personel | personel.marmara@karbon.com | Gebze, Bursa, İstanbul |
| Personel | personel.ege@karbon.com | İzmir, Antalya |
| Personel | personel.anadolu@karbon.com | Konya, Mersin, Ankara |

Uygulama ilk açılışta sekiz örnek tesisin 2023'ten bugüne aylık verileriyle gelir. Sistem yöneticisi menüden **Örnek verileri geri yükle** ile başlangıç hâline dönebilir.

## Veritabanı

Veriler **SQLite** veritabanında, dört tabloda saklanır:

| Tablo | İçerik |
|---|---|
| `tesisler` | Tesis adı, türü, şehri, çalışan sayısı, azaltım hedefi |
| `kayitlar` | Her tesisin her ayki tüketimleri (tesis, ay, kaynak, miktar) |
| `kullanicilar` | Ad soyad, e-posta (benzersiz), rol, aktiflik, şifre özeti |
| `kullanici_tesis` | Hangi kullanıcının hangi tesislere atandığı |

Tesis silinince kayıtları ve atamaları yabancı anahtarlarla (`ON DELETE CASCADE`) birlikte silinir. Telefonda `sqflite` paketi, tarayıcıda SQLite'ın WebAssembly sürümü (`sqflite_common_ffi_web`) kullanılır. Kod: [mobil/lib/veri/veritabani.dart](mobil/lib/veri/veritabani.dart).

> Veritabanı kullanılan cihazdadır (telefonda ya da tarayıcıda); sunucu yoktur, cihazlar arasında paylaşılmaz. Şifreler açık metin değil SHA-256 özeti olarak tutulur, ama sunucu olmadığı için bu giriş sistemi gerçek bir güvenlik sağlamaz; ekranları rollere göre ayırmak için kullanılır. Gerçek kullanımda sunucu taraflı bir veritabanı ve kimlik doğrulama (ör. Firebase) gerekir.

## Hesaplama yöntemi

```
Emisyon (kg CO₂e) = Tüketim miktarı × Emisyon faktörü
```

| Kapsam | Kaynaklar |
|---|---|
| **Kapsam 1** – doğrudan | Doğal gaz, kömür, fuel-oil, LPG, motorin, şirket araçlarının yakıtı, soğutucu gaz dolumları |
| **Kapsam 2** – satın alınan enerji | Şebeke elektriği, yenilenebilir elektrik (faktör 0), satın alınan ısı/buhar |
| **Kapsam 3** – diğer dolaylı | Su, atık, kâğıt, iş seyahatleri, çalışan ulaşımı, karayolu ve deniz yolu nakliye |

- Faktörler DEFRA/DESNZ dönüşüm faktörleri ve IPCC AR5 değerleri esas alınarak belirlenmiş **yaklaşık** değerlerdir ([mobil/lib/veri/faktorler.dart](mobil/lib/veri/faktorler.dart)).
- Yıllar karşılaştırılırken yüzde değişim **yalnızca iki yılda da verisi olan aylar** üzerinden hesaplanır; henüz bitmemiş bir yıl tam yılla haksız şekilde kıyaslanmaz.

## Proje yapısı

```
mobil/                  Flutter uygulaması (kaynak kod, testler)
uygulama/               Uygulamanın tarayıcı sürümü (scripts/web-derle.sh ile üretilir)
index.html              Site adresini uygulama/ klasörüne yönlendirir
scripts/web-derle.sh    Tarayıcı sürümünü derler
.github/workflows/      Android APK'sını otomatik üreten iş akışı
```

## Testler

```bash
cd mobil
flutter test
```

## Ekip ve görev dağılımı

Beykent Üniversitesi, Mobil Uygulama Programlama dersi final projesi. Danışman: Dr. Öğr. Üyesi Fuat CANDAN.

| Öğrenci | Numara | Görevi |
|---|---|---|
| Simay Kurt | 2203022071 | Proje yönetimi, planlama ve teknik konular |
| Berfin Süer | 2203022067 | Tasarım |
| Umut Hüseyin Seven | 2303022050 | Veritabanı |

Geliştirme sürecinde yapay zekâ aracı (Claude, Anthropic) kod ve belge hazırlamada yardımcı olarak kullanılmıştır.

## Lisans

MIT
