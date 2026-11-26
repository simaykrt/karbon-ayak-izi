# Karbon Ayak İzi – Flutter uygulaması

Şirket ve fabrikaların karbon ayak izini hesaplayan uygulamanın kaynak kodu. Aynı kod Android'de, iPhone'da ve tarayıcıda çalışır.

Kullanıcı giriş yapar, rolüne göre ekranlar açılır. Personel ve sistem yöneticisi aylık tüketimleri girer; uygulama emisyonu hesaplar, yılları ve tesisleri karşılaştırır. Roller, ekranlar ve demo hesaplar için depo kökündeki [README.md](../README.md) dosyasına bakın.

## Çalıştırma

**Tarayıcı / iPhone (kurulumsuz):** https://simaykrt.github.io/karbon-ayak-izi/ adresini açın. iPhone'da Safari'de **Paylaş → Ana Ekrana Ekle** ile uygulama gibi kullanılır. Kod değişince bu sürüm depo kökünde `bash scripts/web-derle.sh` ile yeniden üretilir.

**Android:** GitHub'da **Actions → Mobil uygulama (APK)** sayfasındaki son başarılı çalışmanın altında `karbon-ayak-izi-apk` dosyası bulunur. Zip'in içindeki `app-release.apk` telefona kurulur ("bilinmeyen kaynaklara izin ver" gerekebilir).

**iPhone (gerçek iOS uygulaması):** iOS uygulaması yalnızca Mac'te derlenebilir:
1. Mac'e [Flutter](https://docs.flutter.dev/get-started/install/macos) ve App Store'dan Xcode kurulur.
2. `mobil` klasöründe `open ios/Runner.xcworkspace` ile proje Xcode'da açılır. **Signing & Capabilities** bölümünde Apple kimliği seçilir.
3. iPhone kabloyla bağlanır ve `flutter run --release` çalıştırılır. Ücretsiz Apple kimliğiyle yüklenen uygulama 7 gün çalışır.

**Bilgisayarda deneme:** `flutter run -d chrome`

## Testler

```bash
flutter test
```

## Klasör yapısı

```
lib/
  main.dart                       Tema ve açılış (FutureBuilder ile veri ve oturum yükleme)
  veri/
    faktorler.dart                Emisyon kaynakları ve faktörleri
    model.dart                    Tesisler, aylık kayıtlar, emisyon hesabı
    kullanici.dart                Roller, kullanıcı modeli, şifre özeti ve giriş kontrolü
    ozet.dart                     Yıllık toplamlar, karşılaştırmalar, hedef hesabı
    veritabani.dart               SQLite tabloları ve SQL işlemleri
    durum.dart                    Veritabanı işlemleri, oturum, görünen tesisler
  ekranlar/
    giris_ekrani.dart             Giriş formu
    ana_sayfa.dart                Rolüne göre sekmeler, yan menü, önizleme şeridi
    ozet_ekrani.dart
    veri_girisi_ekrani.dart       Aylık tüketim formu
    karsilastirma_ekrani.dart
    tesisler_ekrani.dart          Tesis ızgarası
    tesis_detay_ekrani.dart       Tek tesisin özeti
    tesis_formu.dart              Tesis ekleme / düzenleme
    kullanicilar_ekrani.dart      Kullanıcı listesi ve önizleme
    kullanici_formu.dart          Kullanıcı ekleme / düzenleme
  bilesenler/
    ortak.dart                    Renkler, sayı biçimi, logo, seçiciler
assets/ornek_veri.json            İlk açılışta yüklenen örnek veriler
test/                             Birim ve arayüz testleri
```

Her dosyanın ayrıntılı açıklaması için [KOD_REHBERI.md](KOD_REHBERI.md) dosyasına bakın.
