# Kod Rehberi

Bu rehber uygulamanın nasıl çalıştığını dosya dosya anlatır. Sonunda ders notundaki konuların uygulamada nerede kullanıldığı ve sunumda sorulabilecek sorular var.

## 1. Genel yapı

Uygulamanın tamamı Flutter ile yazıldı. Aynı kod Android'de (APK), iPhone'da ve tarayıcıda çalışır. Giriş, veri girişi, hesaplama, karşılaştırma, tesis ve kullanıcı yönetimi bu tek uygulamadadır.

Veriler cihazdaki bir **SQLite veritabanında** saklanır. İlk açılışta veritabanı boşsa `assets/ornek_veri.json` dosyasındaki örnek veriler (8 tesis, 2023'ten bugüne aylık tüketimler, 7 kullanıcı) veritabanına yazılır.

Katmanlar:

```
Ekranlar (ekranlar/)              →  Kullanıcının gördüğü arayüz ve formlar
Durum (veri/durum.dart)           →  Veritabanını kullanır; oturumu ve seçimleri tutar
Veritabanı (veri/veritabani.dart)  →  SQLite tabloları ve SQL işlemleri
Özetleme (veri/ozet.dart)         →  Yıllık toplamlar ve karşılaştırmalar
Model (veri/model.dart,           →  Tesisler, aylık kayıtlar, emisyon hesabı, kullanıcılar
       veri/kullanici.dart)
Faktörler (veri/faktorler.dart)   →  Emisyon kaynakları ve faktörleri
```

### Roller

| Rol | Sekmeler | Gördüğü tesisler |
|---|---|---|
| Sistem yöneticisi | Özet, Veri Girişi, Karşılaştırma, Tesisler, Kullanıcılar | Tümü |
| Personel | Özet, Veri Girişi, Karşılaştırma | Atandığı tesisler |
| Genel müdür | Özet, Karşılaştırma, Tesisler | Tümü |
| Tesis müdürü | Özet, Karşılaştırma | Kendi tesisi |

## 2. Dosyalar

### `lib/veri/faktorler.dart` – Emisyon faktörleri
`Kaynak` sınıfı bir emisyon kaynağını anlatır: anahtar, ad, birim, kapsam (1, 2, 3), grup ve faktör (kg CO2e / birim). `kaynaklar` listesi `const` olarak tanımlıdır; `kaynakHaritasi` anahtardan kaynağa hızlı erişim için bir `Map`'tir.

### `lib/veri/model.dart` – Veri modeli
- `Tesis`: ad, tür, şehir, çalışan sayısı, isteğe bağlı azaltım hedefi ve `kayitlar`. `kayitlar` bir iç içe `Map`'tir: ay anahtarı (`2026-03`) → kaynak anahtarı → tüketim miktarı.
- `AySonucu.hesapla(tuketim)`: Her kaynak için **emisyon = miktar × faktör** hesaplar; sonuçları kapsamlara ve kaynaklara göre toplar.
- `Tesis.aylar`: Kayıtlardan hesaplanan aylık sonuçlar. Sonuç bir kez hesaplanıp saklanır (`??=`); kayıt eklenince ya da silinince yeniden hesaplanır.
- `Veritabani`: bütün tesisler ve kullanıcılar. Her sınıfta `fromJson` (**factory constructor**) ve `toJson` var; veri bu ikisiyle cihaza yazılır ve geri okunur.

### `lib/veri/kullanici.dart` – Roller ve kullanıcılar
- `Rol` alanları olan bir **enum**'dur: kayıtlı verideki adı (`anahtar`) ve ekranda görünen adı (`ad`). `tumTesisler` getter'ı rolün bütün tesisleri görüp göremeyeceğini söyler.
- `Kullanici` sınıfının alanları `final`'dır. Düzenleme için `kopya()` metodu, değiştirilen alanlarla yeni bir nesne üretir.
- `sifreOzeti()`: Şifre açık metin olarak saklanmaz; `karbon-ayak-izi|eposta|şifre` metninin SHA-256 özeti (`crypto` paketi) tutulur.
- `girisDogrula()`: E-posta ve şifreyi kontrol eder, pasif hesabı içeri almaz. Dönüş tipi bir **record**: `(kullanici:, hata:)`.

### `lib/veri/veritabani.dart` – SQLite veritabanı
Dört tablo vardır:

| Tablo | Sütunlar | Not |
|---|---|---|
| `tesisler` | id, ad, tur, sehir, calisan, hedef_baz, hedef_yil, hedef_yuzde | `id` birincil anahtar |
| `kayitlar` | tesis_id, ay, kaynak, miktar | Birincil anahtar (tesis_id, ay, kaynak); `miktar > 0` kontrolü |
| `kullanicilar` | id, ad_soyad, eposta, rol, aktif, sifre_ozeti | `eposta` UNIQUE |
| `kullanici_tesis` | kullanici_id, tesis_id | Çoktan çoğa ilişki tablosu |

- `kayitlar.tesis_id` ve `kullanici_tesis` sütunları yabancı anahtardır (`REFERENCES ... ON DELETE CASCADE`); tesis silinince kayıtları ve atamaları da silinir. SQLite'ta yabancı anahtarlar varsayılan olarak kapalı olduğu için açılışta `PRAGMA foreign_keys = ON` çalıştırılır.
- `ac()` veritabanını açar, ilk açılışta `CREATE TABLE` komutlarıyla tabloları oluşturur.
- `hepsiniOku()` dört tabloyu `SELECT` ile okuyup uygulamanın nesnelerine çevirir.
- `kayitKaydet`, `tesisKaydet`, `kullaniciKaydet`, `...Sil` metotları `INSERT`, `UPDATE`, `DELETE` işlemleri yapar. Birden çok satırı değiştiren işlemler **transaction** içinde yapılır; ya hepsi yazılır ya hiçbiri.
- Telefonda `sqflite`, tarayıcıda SQLite'ın WebAssembly sürümü (`sqflite_common_ffi_web`, `web/sqlite3.wasm`) kullanılır. Hangisinin kullanılacağı **koşullu import** ile seçilir (`veritabani_fabrika_mobil.dart` / `veritabani_fabrika_web.dart`).

### `lib/veri/durum.dart` – Uygulama durumu
- `UygulamaDurumu`, `ChangeNotifier`'dan türer. Veri, oturum ya da seçim değişince `notifyListeners()` çağrılır ve ekranlar yeniden çizilir.
- `baslat()`: Veritabanını açar (boşsa örnek verileri yazar), bütün veriyi okur, "beni hatırla" ile kalan oturumu `shared_preferences`'tan geri getirir.
- `kayitKaydet`, `kayitSil`, `tesisKaydet`, `tesisSil`, `kullaniciKaydet`, `kullaniciSil`: Önce veritabanına yazar, sonra bellekteki nesneleri günceller ve ekranları yeniler.
- `kullaniciKaydet` kuralları denetler: aynı e-posta iki kez kullanılamaz, tesis müdürüne tek tesis, personele en az bir tesis atanır, en az bir aktif sistem yöneticisi kalır.
- `oturum`: giriş yapan kullanıcı. `gorunen`: ekranları gösterilen kullanıcı. Sistem yöneticisi başka bir kullanıcının ekranlarını önizlerken `gorunen` o kullanıcı olur.
- `gorunurTesisler`: görünen kullanıcının görebileceği tesisler. Bütün ekranlar tesis listesini buradan alır; personel başka tesislerin verisini hiçbir ekranda göremez, başka tesise veri giremez.
- `DurumKapsami`, bir `InheritedNotifier`'dır; ekranlar durumu `DurumKapsami.of(context)` ile okur.

### `lib/veri/ozet.dart` – Özetleme
- `yilOzeti(tesisler, yil)`: 12 aylık döküm ve yıl toplamı.
- `ayniAylarKarsilastir(a, b)`: İki yılı **sadece ikisinde de verisi olan aylar** üzerinden karşılaştırır.
- `hedefDurumu(tesis, yil)`: Baz yılından hedef yılına doğrusal azalma varsayar, yıl sonu tahminini buna göre değerlendirir.

### `lib/main.dart` – Başlangıç
- Tema: beyaz üst çubuk ve altında yeşil çizgi, ince çizgili beyaz kartlar, yeşil ana renk.
- `Baslangic` **FutureBuilder** kullanır: veriler yüklenirken logo görünür; sonra oturum varsa ana sayfa, yoksa giriş ekranı açılır.

### `lib/ekranlar/giris_ekrani.dart`
`Form` ve iki `TextFormField` (e-posta, şifre); `validator` boş alanları işaretler. Göz düğmesi `obscureText`'i değiştirir, "Beni hatırla" bir `Checkbox`'tır. Başarılı girişte `Navigator.pushReplacement` ile ana sayfa açılır.

### `lib/ekranlar/ana_sayfa.dart`
- `_sekmeler(rol)` rolüne göre sekmeleri bir `switch` ifadesiyle belirler.
- `drawer`: kullanıcı bilgisi, (yönetici için) örnek verileri geri yükleme, hakkında, çıkış.
- Ekranlar `IndexedStack` içinde tutulur; sekme değişince seçimler kaybolmaz.

### `lib/ekranlar/veri_girisi_ekrani.dart`
Tesis, ay ve yıl `DropdownButtonFormField` ile seçilir. Kaynaklar üç `ExpansionTile` içinde kapsamlara göre gruplanır; her kaynak için birim gösteren bir `TextFormField` var. `validator` sayı olmayan ve negatif değerleri reddeder. Yazdıkça (`onChanged` + `setState`) kapsam ve ay toplamı anında güncellenir. **Kaydet** veriyi cihaza yazar ve `SnackBar` ile bilgi verir; kayıtlı bir ay için **Kaydı sil** düğmesi `AlertDialog` ile onay ister.

### `lib/ekranlar/tesisler_ekrani.dart`, `tesis_detay_ekrani.dart`, `tesis_formu.dart`
Tesisler `GridView.builder` ile ızgara şeklinde dizilir. Karta dokununca detay sayfası açılır; detay sayfası Özet ekranını o tesis için yeniden kullanır. Sistem yöneticisi `FloatingActionButton` ile yeni tesis ekler, detay sayfasındaki kalem simgesiyle tesisi düzenler veya siler. Silinen tesis kullanıcıların atamalarından da çıkarılır.

### `lib/ekranlar/kullanicilar_ekrani.dart`, `kullanici_formu.dart`
Arama `TextField`'ı, role göre süzen `ChoiceChip`'ler ve `ListView.separated` ile kullanıcı listesi. Kullanıcıya dokununca `showModalBottomSheet` açılır: **Düzenle** ve **Bu kullanıcının ekranlarını aç**. Formda ad, e-posta, şifre, rol (`DropdownButtonFormField`), tesisler (`FilterChip`) ve aktiflik (`SwitchListTile`) var. E-posta değişirse yeni şifre istenir, çünkü şifre özeti e-postayı da içerir.

### `lib/ekranlar/ozet_ekrani.dart` ve `karsilastirma_ekrani.dart`
Özet: toplam emisyon, kapsam çubukları, `fl_chart` ile yığılmış sütun grafik, en büyük 5 kaynak, hedef kartı. Karşılaştırma: `SegmentedButton` ile Yıllık, Aylık ve Tesisler görünümleri.

### `lib/bilesenler/ortak.dart`
Renkler, Türkçe sayı biçimi (`12.345,6`), artış/azalış etiketi, logo, rol renkli avatar, tesis/yıl seçicisi.

### Testler (`test/`)
- `ozet_test.dart`: örnek verinin okunması, emisyon = miktar × faktör, eski web sürümüyle aynı sonuç (2026: 28.753,43 t), yıllık toplamlar, karşılaştırma, hedef, sayı biçimi.
- `veritabani_test.dart`: tabloların oluşması, örnek verilerin yazılıp aynen okunması, ON DELETE CASCADE, UNIQUE e-posta, SQL ile toplam sorgusu.
- `kullanici_test.dart`: şifre özeti, demo hesaplarla giriş, rollere göre tesisler, kayıt ekleme/silme ve veritabanına yazma, kullanıcı kuralları, tesis silme. İki arayüz testi: giriş ekranından genel müdür girişi ve personelin veri girip kaydetmesi.

## 3. Ders notundaki konular uygulamada nerede?

| Konu | Nerede |
|---|---|
| Cross-platform, PWA | Aynı kod Android (APK), iOS ve web (`uygulama/`, ana ekrana eklenebilir) |
| `String?`, `??`, `??=`, List, Map | `model.dart`, `durum.dart` |
| Class, constructor, `required`, `final`/`const` | `Kaynak`, `Tesis`, `Kullanici` |
| JSON ↔ nesne | `fromJson` / `toJson` metotları |
| `extends`, `@override` | Bütün ekranlar, `UygulamaDurumu extends ChangeNotifier` |
| StatelessWidget / StatefulWidget, `setState` | `OzetEkrani` (stateless); `VeriGirisiEkrani`, `TesisFormu`, `KullaniciFormu` (stateful) |
| Scaffold: `appBar`, `drawer`, `bottomNavigationBar`, `floatingActionButton` | `ana_sayfa.dart`, `tesisler_ekrani.dart`, `kullanicilar_ekrani.dart` |
| Column, Row, Stack | Tüm ekranlar; `IndexedStack` ana sayfada |
| ListView, GridView | Kullanıcılar listesi, veri girişi formu, Tesisler ızgarası |
| Form, TextFormField, validator | Giriş, veri girişi, tesis ve kullanıcı formları |
| Checkbox, Switch, Dropdown, Chip | Giriş, kullanıcı formu, veri girişi |
| Navigator, dialog, SnackBar | Giriş → ana sayfa, tesis → detay → form, silme onayları |
| async/await, Future | `durum.dart` (`baslat`, kaydetme metotları) |
| FutureBuilder | `main.dart` açılış ekranı |
| Veritabanı | SQLite: `CREATE TABLE`, `SELECT`, `INSERT`, `UPDATE`, `DELETE`, transaction, yabancı anahtar |
| Yerel ayar saklama | `shared_preferences` (beni hatırla) |

## 4. Emisyon nasıl hesaplanıyor?

```
Emisyon (kg CO2e) = Tüketim miktarı × Emisyon faktörü
```
Örnek: 1.000 kWh şebeke elektriği × 0,442 = 442 kg CO2e.

- **Kapsam 1:** Doğrudan emisyonlar (doğal gaz, araç yakıtı, soğutucu gaz)
- **Kapsam 2:** Satın alınan enerji (elektrik, ısı)
- **Kapsam 3:** Diğer dolaylı emisyonlar (su, atık, iş seyahati, nakliye)

## 5. Sunumda sorulabilecek sorular

**Veritabanınız nedir, nerede?**
SQLite. Dört tablomuz var: tesisler, kayitlar, kullanicilar ve kullanici_tesis. Telefonda sqflite paketiyle cihazın kendi SQLite'ı, tarayıcıda SQLite'ın WebAssembly sürümü kullanılıyor; tarayıcıda veritabanı dosyası IndexedDB'de duruyor. Veritabanı cihazda olduğu için bir cihazda girilen veri başka cihazda görünmez; ortak kullanım için Firebase gibi bir sunucu veritabanı gerekir.

**Tablolar arasındaki ilişki nasıl?**
`kayitlar` ve `kullanici_tesis` tabloları `tesisler` tablosuna yabancı anahtarla bağlı. Bir kullanıcı birden çok tesise, bir tesis birden çok kullanıcıya atanabildiği için (çoktan çoğa) ayrı bir `kullanici_tesis` tablosu var.

**Personel başka bir tesise veri girebilir mi?**
Hayır. Veri girişi ekranındaki tesis listesi `gorunurTesisler`'den gelir; personel yalnızca kendisine atanan tesisleri görür ve seçebilir.

**Bu giriş sistemi güvenli mi?**
Şifreler SHA-256 özeti olarak saklanıyor, ama kontrol cihazda yapıldığı için gerçek bir güvenlik sağlamaz; ekranları rollere ayırmak için kullanılıyor. Gerçek kullanımda sunucu taraflı kimlik doğrulama (ör. Firebase Authentication) gerekir.

**Sistem yöneticisi diğer rollerin ekranlarını nasıl görüyor?**
Kullanıcılar ekranında bir kullanıcıyı seçip "Bu kullanıcının ekranlarını aç" deyince `gorunen` kullanıcı değişir; ana sayfa onun rolüne ve tesislerine göre çizilir.

**State management olarak ne kullandınız?**
Flutter'ın kendi `ChangeNotifier` ve `InheritedNotifier` sınıflarını. Uygulama küçük olduğu için ek paket gerekmedi.

**Hangi paketleri kullandınız?**
`sqflite` ve `sqflite_common_ffi_web` (SQLite veritabanı), `fl_chart` (grafikler), `shared_preferences` (beni hatırla), `crypto` (şifre özeti). Testlerde `sqflite_common_ffi` ile bellek içi veritabanı kullanılır.

**iPhone'da çalışır mı?**
Evet. Flutter aynı koddan Android ve iOS uygulaması üretir; iOS derlemesi Mac'te Xcode ile yapılır. Tarayıcı sürümü Safari'de doğrudan açılır.
