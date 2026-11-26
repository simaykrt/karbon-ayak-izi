import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:karbon_mobil/veri/kullanici.dart';
import 'package:karbon_mobil/veri/model.dart';
import 'package:karbon_mobil/veri/ozet.dart';
import 'package:karbon_mobil/veri/veritabani.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final ornek =
      VeriSeti.fromJson(jsonDecode(File('assets/ornek_veri.json').readAsStringSync()) as Map<String, dynamic>);
  late KarbonVeritabani db;

  setUp(() async {
    db = KarbonVeritabani(fabrika: databaseFactoryFfiNoIsolate, yol: inMemoryDatabasePath);
    await db.ac();
    await db.hepsiniYaz(ornek);
  });
  tearDown(() => db.kapat());

  Future<int> say(String sql) async => (await db.ham(sql)).first.values.first! as int;

  test('dört tablo oluşturulur ve örnek veriler yazılır', () async {
    final tablolar = await db.ham("SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name");
    expect(tablolar.map((t) => t['name']), ['kayitlar', 'kullanici_tesis', 'kullanicilar', 'tesisler']);
    expect(await say('SELECT COUNT(*) FROM tesisler'), 8);
    expect(await say('SELECT COUNT(*) FROM kullanicilar'), 7);
    expect(await say('SELECT COUNT(*) FROM kayitlar'), greaterThan(3000));
  });

  test('veritabanından okunan sonuçlar aynıdır', () async {
    final okunan = await db.hepsiniOku();
    expect(okunan.tesisler.map((t) => t.id), ornek.tesisler.map((t) => t.id));
    expect(yilOzeti(okunan.tesisler, 2026).toplam.toplam, closeTo(yilOzeti(ornek.tesisler, 2026).toplam.toplam, 0.01));
    expect(okunan.kullanicilar.firstWhere((k) => k.eposta == 'personel.ege@karbon.com').tesisler.toSet(),
        {'demo_depo', 'demo_otel'});
  });

  test('tesis silinince kayıtları ve atamaları da silinir (ON DELETE CASCADE)', () async {
    await db.tesisSil('demo_fabrika');
    expect(await say("SELECT COUNT(*) FROM kayitlar WHERE tesis_id = 'demo_fabrika'"), 0);
    expect(await say("SELECT COUNT(*) FROM kullanici_tesis WHERE tesis_id = 'demo_fabrika'"), 0);
    expect(await say('SELECT COUNT(*) FROM tesisler'), 7);
  });

  test('aynı e-posta iki kez kaydedilemez (UNIQUE)', () async {
    final k = ornek.kullanicilar.first;
    final ayniEposta = Kullanici(
        id: 'baska', adSoyad: 'Başka Kişi', eposta: k.eposta, rol: k.rol, tesisler: [], aktif: true, sifreOzeti: 'x');
    expect(db.kullaniciKaydet(ayniEposta), throwsA(isA<DatabaseException>()));
  });

  test('SQL ile aylık toplam sorgulanabilir', () async {
    final satir = await db.ham(
        "SELECT SUM(miktar) AS kwh FROM kayitlar WHERE tesis_id = 'demo_fabrika' AND ay = '2026-01' AND kaynak = 'electricity'");
    expect(satir.first['kwh'], ornek.tesisler.first.kayitlar['2026-01']!['electricity']);
  });
}
