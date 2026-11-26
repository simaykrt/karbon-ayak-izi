/// SQLite veritabanı: tesisler, aylık tüketim kayıtları, kullanıcılar ve
/// kullanıcı–tesis atamaları dört tabloda tutulur.
///
/// Telefonda sqflite, tarayıcıda SQLite'ın WebAssembly sürümü kullanılır
/// (bkz. veritabani_fabrika_*.dart).
library;

import 'package:sqflite_common/sqlite_api.dart';

import 'kullanici.dart';
import 'model.dart';
import 'veritabani_fabrika_mobil.dart' if (dart.library.js_interop) 'veritabani_fabrika_web.dart';

/// Tabloları oluşturan SQL komutları
const tabloKomutlari = [
  '''
  CREATE TABLE tesisler (
    id          TEXT PRIMARY KEY,
    ad          TEXT NOT NULL,
    tur         TEXT NOT NULL DEFAULT '',
    sehir       TEXT NOT NULL DEFAULT '',
    calisan     INTEGER NOT NULL DEFAULT 0,
    hedef_baz   INTEGER,
    hedef_yil   INTEGER,
    hedef_yuzde REAL
  )''',
  '''
  CREATE TABLE kayitlar (
    tesis_id TEXT NOT NULL REFERENCES tesisler(id) ON DELETE CASCADE,
    ay       TEXT NOT NULL,
    kaynak   TEXT NOT NULL,
    miktar   REAL NOT NULL CHECK (miktar > 0),
    PRIMARY KEY (tesis_id, ay, kaynak)
  )''',
  '''
  CREATE TABLE kullanicilar (
    id          TEXT PRIMARY KEY,
    ad_soyad    TEXT NOT NULL,
    eposta      TEXT NOT NULL UNIQUE,
    rol         TEXT NOT NULL,
    aktif       INTEGER NOT NULL DEFAULT 1,
    sifre_ozeti TEXT NOT NULL
  )''',
  '''
  CREATE TABLE kullanici_tesis (
    kullanici_id TEXT NOT NULL REFERENCES kullanicilar(id) ON DELETE CASCADE,
    tesis_id     TEXT NOT NULL REFERENCES tesisler(id) ON DELETE CASCADE,
    PRIMARY KEY (kullanici_id, tesis_id)
  )''',
];

class KarbonVeritabani {
  /// [fabrika] ve [yol] verilmezse platformun varsayılanı kullanılır
  /// (testlerde bellek içi veritabanı verilir).
  KarbonVeritabani({DatabaseFactory? fabrika, this.yol = 'karbon_ayak_izi.db'}) : _fabrika = fabrika;

  final DatabaseFactory? _fabrika;
  final String yol;
  late Database _db;

  /// Veritabanını açar; ilk açılışta tabloları oluşturur.
  Future<void> ac() async {
    _db = await (_fabrika ?? veritabaniFabrikasi()).openDatabase(
      yol,
      options: OpenDatabaseOptions(
        version: 1,
        // Yabancı anahtarlar (ON DELETE CASCADE) SQLite'ta varsayılan olarak kapalıdır.
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          for (final komut in tabloKomutlari) {
            await db.execute(komut);
          }
        },
      ),
    );
  }

  Future<void> kapat() => _db.close();

  /// İlk açılışta veritabanı boş mu? (Boşsa örnek veriler yazılır.)
  Future<bool> bosMu() async {
    final sonuc = await _db.rawQuery('SELECT COUNT(*) AS sayi FROM kullanicilar');
    return sonuc.first['sayi'] == 0;
  }

  // ------------------------------------------------------------ okuma

  /// Bütün tabloları okuyup uygulamanın kullandığı nesnelere çevirir.
  Future<VeriSeti> hepsiniOku() async {
    final tesisler = <String, Tesis>{};
    for (final r in await _db.query('tesisler', orderBy: 'rowid')) {
      final t = Tesis(
        id: r['id']! as String,
        ad: r['ad']! as String,
        tur: r['tur']! as String,
        sehir: r['sehir']! as String,
        calisan: r['calisan']! as int,
        hedef: r['hedef_yil'] == null
            ? null
            : Hedef(
                bazYili: r['hedef_baz']! as int,
                hedefYili: r['hedef_yil']! as int,
                yuzde: (r['hedef_yuzde']! as num).toDouble(),
              ),
      );
      tesisler[t.id] = t;
    }
    for (final r in await _db.query('kayitlar')) {
      final t = tesisler[r['tesis_id']]!;
      (t.kayitlar[r['ay']! as String] ??= {})[r['kaynak']! as String] = (r['miktar']! as num).toDouble();
    }

    final atamalar = <String, List<String>>{};
    for (final r in await _db.query('kullanici_tesis')) {
      (atamalar[r['kullanici_id']! as String] ??= []).add(r['tesis_id']! as String);
    }
    final kullanicilar = [
      for (final r in await _db.query('kullanicilar', orderBy: 'rowid'))
        Kullanici(
          id: r['id']! as String,
          adSoyad: r['ad_soyad']! as String,
          eposta: r['eposta']! as String,
          rol: Rol.anahtardan(r['rol']! as String) ?? Rol.personel,
          tesisler: atamalar[r['id']] ?? [],
          aktif: r['aktif'] == 1,
          sifreOzeti: r['sifre_ozeti']! as String,
        ),
    ];
    return VeriSeti(tesisler: tesisler.values.toList(), kullanicilar: kullanicilar);
  }

  // ------------------------------------------------------------ yazma

  /// Tüm tabloları boşaltıp verilen veriyi yazar (örnek verilerin yüklenmesi).
  Future<void> hepsiniYaz(VeriSeti veri) => _db.transaction((tx) async {
        await tx.delete('kullanici_tesis');
        await tx.delete('kayitlar');
        await tx.delete('kullanicilar');
        await tx.delete('tesisler');
        final toplu = tx.batch();
        for (final t in veri.tesisler) {
          toplu.insert('tesisler', _tesisSatiri(t));
          t.kayitlar.forEach((ay, tuketim) {
            tuketim.forEach((kaynak, miktar) {
              if (miktar > 0) {
                toplu.insert('kayitlar', {'tesis_id': t.id, 'ay': ay, 'kaynak': kaynak, 'miktar': miktar});
              }
            });
          });
        }
        for (final k in veri.kullanicilar) {
          toplu.insert('kullanicilar', _kullaniciSatiri(k));
          for (final tid in k.tesisler) {
            toplu.insert('kullanici_tesis', {'kullanici_id': k.id, 'tesis_id': tid});
          }
        }
        await toplu.commit(noResult: true);
      });

  /// Bir tesisin bir aylık kaydını yazar (eski satırlar silinip yenileri eklenir).
  Future<void> kayitKaydet(String tesisId, String ay, Map<String, double> tuketim) => _db.transaction((tx) async {
        await tx.delete('kayitlar', where: 'tesis_id = ? AND ay = ?', whereArgs: [tesisId, ay]);
        for (final e in tuketim.entries) {
          if (e.value > 0) {
            await tx.insert('kayitlar', {'tesis_id': tesisId, 'ay': ay, 'kaynak': e.key, 'miktar': e.value});
          }
        }
      });

  Future<void> kayitSil(String tesisId, String ay) =>
      _db.delete('kayitlar', where: 'tesis_id = ? AND ay = ?', whereArgs: [tesisId, ay]);

  /// Yeni tesis ekler ya da var olanı günceller.
  Future<void> tesisKaydet(Tesis t) async {
    final degisen = await _db.update('tesisler', _tesisSatiri(t), where: 'id = ?', whereArgs: [t.id]);
    if (degisen == 0) await _db.insert('tesisler', _tesisSatiri(t));
  }

  /// Tesisi siler; kayıtları ve kullanıcı atamaları ON DELETE CASCADE ile silinir.
  Future<void> tesisSil(String id) => _db.delete('tesisler', where: 'id = ?', whereArgs: [id]);

  /// Yeni kullanıcı ekler ya da var olanı günceller; tesis atamalarını yeniler.
  Future<void> kullaniciKaydet(Kullanici k) => _db.transaction((tx) async {
        final degisen = await tx.update('kullanicilar', _kullaniciSatiri(k), where: 'id = ?', whereArgs: [k.id]);
        if (degisen == 0) await tx.insert('kullanicilar', _kullaniciSatiri(k));
        await tx.delete('kullanici_tesis', where: 'kullanici_id = ?', whereArgs: [k.id]);
        for (final tid in k.tesisler) {
          await tx.insert('kullanici_tesis', {'kullanici_id': k.id, 'tesis_id': tid});
        }
      });

  Future<void> kullaniciSil(String id) => _db.delete('kullanicilar', where: 'id = ?', whereArgs: [id]);

  /// Doğrudan SQL sorgusu (testlerde ve denetimde kullanılır).
  Future<List<Map<String, Object?>>> ham(String sql, [List<Object?>? argumanlar]) => _db.rawQuery(sql, argumanlar);

  Map<String, Object?> _tesisSatiri(Tesis t) => {
        'id': t.id,
        'ad': t.ad,
        'tur': t.tur,
        'sehir': t.sehir,
        'calisan': t.calisan,
        'hedef_baz': t.hedef?.bazYili,
        'hedef_yil': t.hedef?.hedefYili,
        'hedef_yuzde': t.hedef?.yuzde,
      };

  Map<String, Object?> _kullaniciSatiri(Kullanici k) => {
        'id': k.id,
        'ad_soyad': k.adSoyad,
        'eposta': k.eposta.toLowerCase(),
        'rol': k.rol.anahtar,
        'aktif': k.aktif ? 1 : 0,
        'sifre_ozeti': k.sifreOzeti,
      };
}
