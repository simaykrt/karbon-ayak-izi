import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karbon_mobil/ekranlar/veri_girisi_ekrani.dart';
import 'package:karbon_mobil/main.dart';
import 'package:karbon_mobil/veri/durum.dart';
import 'package:karbon_mobil/veri/kullanici.dart';
import 'package:karbon_mobil/veri/model.dart';
import 'package:karbon_mobil/veri/veritabani.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Testlerde bellek içi SQLite veritabanı kullanılır.
KarbonVeritabani testVeritabani() => KarbonVeritabani(fabrika: databaseFactoryFfiNoIsolate, yol: inMemoryDatabasePath);

void main() {
  sqfliteFfiInit();
  final veri = VeriSeti.fromJson(jsonDecode(File('assets/ornek_veri.json').readAsStringSync()) as Map<String, dynamic>);
  Kullanici bul(String eposta) => veri.kullanicilar.firstWhere((k) => k.eposta == eposta);

  test('şifre SHA-256 özeti olarak saklanır', () {
    expect(sifreOzeti(' Yonetici@Karbon.com ', '123456'),
        'd29c6b2000acc6f5b4bcf05bb1b089476c48b1dda69817c129e43a9f5b4a6080');
  });

  test('örnek kullanıcılar giriş yapabilir', () {
    expect(veri.kullanicilar, hasLength(7));
    for (final k in veri.kullanicilar) {
      expect(girisDogrula(veri.kullanicilar, k.eposta, '123456').kullanici?.id, k.id);
    }
    expect(girisDogrula(veri.kullanicilar, 'yonetici@karbon.com', 'yanlis').hata, isNotNull);
  });

  test('varsayılan hesaplar örnek veridekilerle aynıdır', () {
    for (final v in varsayilanKullanicilar) {
      expect(bul(v.eposta).sifreOzeti, v.sifreOzeti);
      expect(bul(v.eposta).rol, v.rol);
    }
  });

  group('rollere göre görünen tesisler', () {
    late UygulamaDurumu durum;
    setUp(() => durum = UygulamaDurumu()..veri = veri);

    test('genel müdür tüm tesisleri görür', () {
      durum.gorunenAyarla(bul('genelmudur@karbon.com'));
      expect(durum.gorunurTesisler, hasLength(8));
      expect(durum.seciliTesis, isNull);
    });

    test('tesis müdürü yalnızca kendi tesisini görür', () {
      durum.gorunenAyarla(bul('gebze.mudur@karbon.com'));
      expect(durum.gorunurTesisler.map((t) => t.id), ['demo_fabrika']);
      expect(durum.seciliTesis?.id, 'demo_fabrika');
    });

    test('personel atandığı tesisleri görür, başka tesis seçemez', () {
      durum.gorunenAyarla(bul('personel.ege@karbon.com'));
      expect(durum.gorunurTesisler.map((t) => t.id).toSet(), {'demo_depo', 'demo_otel'});
      durum.tesisSec('demo_fabrika');
      expect(durum.seciliTesisler, isEmpty);
    });
  });

  group('veri girişi ve yönetim', () {
    late UygulamaDurumu durum;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final db = testVeritabani();
      await db.ac();
      await db.hepsiniYaz(veri);
      durum = UygulamaDurumu(veritabani: db)
        ..veri = await db.hepsiniOku()
        ..oturum = bul('yonetici@karbon.com');
    });
    tearDown(() => durum.db.kapat());

    test('kaydedilen ay toplamlara yansır ve veritabanına yazılır', () async {
      final tesis = durum.veri!.tesisler.first;
      await durum.kayitKaydet(tesis, '2026-12', {'electricity': 10000});
      expect(tesis.aylar['2026-12']!.toplam, closeTo(4420, 1e-9));
      final satirlar = await durum.db
          .ham('SELECT kaynak, miktar FROM kayitlar WHERE tesis_id = ? AND ay = ?', [tesis.id, '2026-12']);
      expect(satirlar, [
        {'kaynak': 'electricity', 'miktar': 10000.0},
      ]);
      await durum.kayitSil(tesis, '2026-12');
      expect(tesis.aylar.containsKey('2026-12'), isFalse);
      expect(await durum.db.ham("SELECT * FROM kayitlar WHERE ay = '2026-12'"), isEmpty);
    });

    test('kullanıcı kuralları denetlenir', () async {
      final mudur = bul('gebze.mudur@karbon.com');
      expect(await durum.kullaniciKaydet(mudur.kopya(tesisler: [])), isNotNull);
      expect(await durum.kullaniciKaydet(mudur.kopya(eposta: 'yonetici@karbon.com')), isNotNull);
      expect(await durum.kullaniciKaydet(bul('yonetici@karbon.com').kopya(aktif: false)), isNotNull);
      expect(await durum.kullaniciKaydet(mudur.kopya(adSoyad: 'Yeni Ad')), isNull);
      expect(durum.kullanicilar.firstWhere((k) => k.id == mudur.id).adSoyad, 'Yeni Ad');
    });

    test('silinen tesis kullanıcı atamalarından da çıkar', () async {
      final fabrika = durum.veri!.tesisler.firstWhere((t) => t.id == 'demo_fabrika');
      await durum.tesisSil(fabrika);
      expect(durum.veri!.tesisler, hasLength(7));
      expect(durum.kullanicilar.any((k) => k.tesisler.contains('demo_fabrika')), isFalse);
    });
  });

  testWidgets('giriş yapan genel müdür Tesisler sekmesini, tesis müdürü görmez', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final durum = UygulamaDurumu(veritabani: testVeritabani());
    await tester.pumpWidget(KarbonMobil(durum: durum));
    await girisEkraniniBekle(tester);

    expect(find.text('Giriş yap'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'genelmudur@karbon.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'yanlis');
    await tester.tap(find.byType(ElevatedButton));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.text('E-posta veya şifre hatalı.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), '123456');
    await tester.tap(find.byType(ElevatedButton));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(durum.oturum?.rol, Rol.genelMudur);
    expect(find.widgetWithText(NavigationDestination, 'Tesisler'), findsOneWidget);
    expect(find.widgetWithText(NavigationDestination, 'Kullanıcılar'), findsNothing);
    expect(find.widgetWithText(NavigationDestination, 'Veri Girişi'), findsNothing);

    durum.gorunenAyarla(bul('gebze.mudur@karbon.com'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(NavigationDestination, 'Tesisler'), findsNothing);
    expect(find.text('Gebze Üretim Tesisi'), findsWidgets);
  });

  testWidgets('personel kendi tesisine veri girer', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final durum = UygulamaDurumu(veritabani: testVeritabani());
    await tester.pumpWidget(KarbonMobil(durum: durum));
    await girisEkraniniBekle(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'personel.ege@karbon.com');
    await tester.enterText(find.byType(TextFormField).at(1), '123456');
    await tester.tap(find.byType(ElevatedButton));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(NavigationDestination, 'Veri Girişi'));
    await tester.pumpAndSettle();
    final tesis = durum.gorunurTesisler.first;
    expect(durum.gorunurTesisler.map((t) => t.id).toSet(), {'demo_depo', 'demo_otel'});

    await tester.enterText(find.widgetWithText(TextFormField, 'Doğal gaz'), '1000');
    await tester.pump();
    await tester.scrollUntilVisible(find.widgetWithText(ElevatedButton, 'Kaydet'), 300,
        scrollable: find.descendant(of: find.byType(VeriGirisiEkrani), matching: find.byType(Scrollable)).first);
    expect(find.text('Bu ay toplam: 2,02 t CO2e'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Kaydet'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    final ay = '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}';
    expect(tesis.kayitlar[ay]?['natural_gas'], 1000);
  });
}

/// Açılışta veriler yüklenip giriş ekranı gelene kadar bekler.
Future<void> girisEkraniniBekle(WidgetTester tester) async {
  for (var i = 0; i < 50 && find.byType(TextFormField).evaluate().length < 2; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
  }
}
