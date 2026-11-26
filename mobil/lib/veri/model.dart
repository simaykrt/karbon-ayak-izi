/// Uygulamanın veri modeli: tesisler, aylık tüketim kayıtları ve kullanıcılar.
///
/// Emisyon = tüketim miktarı × emisyon faktörü. Tüm emisyonlar kg CO2e'dir.
library;

import 'faktorler.dart';
import 'kullanici.dart';

double _sayi(dynamic v) => v is num ? v.toDouble() : 0;

/// Bir tesisin bir aylık emisyon sonucu, girilen tüketimlerden hesaplanır.
class AySonucu {
  AySonucu({required this.toplam, required this.kapsamlar, required this.kaynaklar});

  factory AySonucu.hesapla(Map<String, double> tuketim) {
    final kapsamlar = [0.0, 0.0, 0.0];
    final sonuc = <String, double>{};
    tuketim.forEach((anahtar, miktar) {
      final k = kaynakHaritasi[anahtar];
      if (k == null || miktar <= 0) return;
      final kg = miktar * k.faktor;
      sonuc[anahtar] = kg;
      kapsamlar[k.kapsam - 1] += kg;
    });
    return AySonucu(toplam: kapsamlar.reduce((a, b) => a + b), kapsamlar: kapsamlar, kaynaklar: sonuc);
  }

  final double toplam;

  /// [Kapsam 1, Kapsam 2, Kapsam 3]
  final List<double> kapsamlar;

  /// kaynak anahtarı -> kg CO2e
  final Map<String, double> kaynaklar;
}

class Hedef {
  Hedef({required this.bazYili, required this.hedefYili, required this.yuzde});

  factory Hedef.fromJson(Map<String, dynamic> j) =>
      Hedef(bazYili: j['bazYili'] as int, hedefYili: j['hedefYili'] as int, yuzde: _sayi(j['yuzde']));

  Map<String, dynamic> toJson() => {'bazYili': bazYili, 'hedefYili': hedefYili, 'yuzde': yuzde};

  final int bazYili;
  final int hedefYili;
  final double yuzde;
}

class Tesis {
  Tesis({
    required this.id,
    required this.ad,
    this.tur = 'Fabrika',
    this.sehir = '',
    this.calisan = 0,
    this.hedef,
    Map<String, Map<String, double>>? kayitlar,
  }) : kayitlar = kayitlar ?? {};

  factory Tesis.fromJson(Map<String, dynamic> j) => Tesis(
        id: j['id'] as String,
        ad: j['ad'] as String,
        tur: j['tur'] as String? ?? '',
        sehir: j['sehir'] as String? ?? '',
        calisan: _sayi(j['calisan']).round(),
        hedef: j['hedef'] == null ? null : Hedef.fromJson(j['hedef'] as Map<String, dynamic>),
        kayitlar: ((j['kayitlar'] as Map<String, dynamic>?) ?? {})
            .map((ay, v) => MapEntry(ay, (v as Map<String, dynamic>).map((k, m) => MapEntry(k, _sayi(m))))),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'ad': ad,
        'tur': tur,
        'sehir': sehir,
        'calisan': calisan,
        'hedef': hedef?.toJson(),
        'kayitlar': kayitlar,
      };

  final String id;
  String ad;
  String tur;
  String sehir;
  int calisan;
  Hedef? hedef;

  /// Ay anahtarı (ör. 2025-03) -> kaynak anahtarı -> tüketim miktarı
  final Map<String, Map<String, double>> kayitlar;

  Map<String, AySonucu>? _aylar;

  /// Ay anahtarı -> o ayın emisyon sonucu (kayıtlar değişince yeniden hesaplanır)
  Map<String, AySonucu> get aylar => _aylar ??= kayitlar.map((ay, t) => MapEntry(ay, AySonucu.hesapla(t)));

  void kayitKaydet(String ay, Map<String, double> tuketim) {
    kayitlar[ay] = Map.of(tuketim)..removeWhere((_, v) => v <= 0);
    _aylar = null;
  }

  void kayitSil(String ay) {
    kayitlar.remove(ay);
    _aylar = null;
  }
}

/// Cihazda saklanan bütün veriler.
class Veritabani {
  Veritabani({required this.tesisler, required this.kullanicilar});

  factory Veritabani.fromJson(Map<String, dynamic> j) => Veritabani(
        tesisler: (j['tesisler'] as List).map((t) => Tesis.fromJson(t as Map<String, dynamic>)).toList(),
        kullanicilar: (j['kullanicilar'] as List).map((k) => Kullanici.fromJson(k as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() => {
        'surum': 2,
        'tesisler': [for (final t in tesisler) t.toJson()],
        'kullanicilar': [for (final k in kullanicilar) k.toJson()],
      };

  final List<Tesis> tesisler;
  final List<Kullanici> kullanicilar;

  /// Verisi olan yıllar, yeniden eskiye
  List<int> get yillar {
    final s = <int>{};
    for (final t in tesisler) {
      for (final k in t.kayitlar.keys) {
        s.add(int.parse(k.substring(0, 4)));
      }
    }
    return s.toList()..sort((a, b) => b.compareTo(a));
  }
}
