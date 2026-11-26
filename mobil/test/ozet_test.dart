import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:karbon_mobil/bilesenler/ortak.dart';
import 'package:karbon_mobil/veri/model.dart';
import 'package:karbon_mobil/veri/ozet.dart';

void main() {
  final veri =
      Veritabani.fromJson(jsonDecode(File('assets/ornek_veri.json').readAsStringSync()) as Map<String, dynamic>);
  final sonYil = veri.yillar.first;

  test('örnek veri okunur', () {
    expect(veri.tesisler, hasLength(8));
    expect(veri.kullanicilar, hasLength(7));
    expect(sonYil, 2026);
  });

  test('emisyon = tüketim × faktör', () {
    final a = AySonucu.hesapla({'electricity': 1000, 'natural_gas': 100, 'water': 10});
    expect(a.kaynaklar['electricity'], closeTo(442, 1e-9));
    expect(a.kapsamlar, [closeTo(202, 1e-9), closeTo(442, 1e-9), closeTo(3.8, 1e-9)]);
    expect(a.toplam, closeTo(647.8, 1e-9));
  });

  test('sonuçlar eski web uygulamasının hesabıyla aynıdır', () {
    // Web uygulamasında 2026 yılı, tüm tesisler: 28.753,43 t CO2e
    expect(yilOzeti(veri.tesisler, 2026).toplam.toplam / 1000, closeTo(28753.43, 0.05));
  });

  test('yıllık toplam, ayların ve kapsamların toplamına eşittir', () {
    final ozet = yilOzeti(veri.tesisler, sonYil);
    final aylarToplami = ozet.aylar.fold<double>(0, (s, a) => s + a.toplam);
    expect(ozet.toplam.toplam, closeTo(aylarToplami, 0.01));
    final kapsamToplami = ozet.toplam.kapsamlar.reduce((a, b) => a + b);
    expect(kapsamToplami, closeTo(ozet.toplam.toplam, ozet.toplam.toplam * 0.0001));
  });

  test('tüm tesisler toplamı, tesislerin tek tek toplamına eşittir', () {
    final hepsi = yilOzeti(veri.tesisler, sonYil).toplam.toplam;
    final tekTek = veri.tesisler.fold<double>(0, (s, t) => s + yilOzeti([t], sonYil).toplam.toplam);
    expect(hepsi, closeTo(tekTek, 0.01));
  });

  test('aynı aylar karşılaştırması yalnızca ortak ayları kullanır', () {
    final a = yilOzeti(veri.tesisler, sonYil);
    final b = yilOzeti(veri.tesisler, sonYil - 1);
    final k = ayniAylarKarsilastir(a, b);
    expect(k.ortakAy, a.veriliAySayisi);
    expect(k.onceki, lessThan(b.toplam.toplam));
    expect(yuzdeDegisim(110, 100), closeTo(10, 1e-9));
    expect(yuzdeDegisim(5, 0), isNull);
  });

  test('hedef durumu hesaplanır', () {
    final fabrika = veri.tesisler.firstWhere((t) => t.hedef != null);
    final h = hedefDurumu(fabrika, sonYil);
    expect(h, isNotNull);
    expect(h!.hedefDeger, closeTo(h.baz * (1 - fabrika.hedef!.yuzde / 100), 0.01));
  });

  test('Türkçe sayı biçimi', () {
    expect(sayi(1234567.891, 2), '1.234.567,89');
    expect(sayi(-950), '-950');
    expect(ton(12345.6), '12,3');
  });
}
