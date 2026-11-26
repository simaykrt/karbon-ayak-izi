/// Uygulamanın verisi, oturum ve kullanıcının seçimleri (tesis, yıl).
///
/// Veriler SQLite veritabanında saklanır (veri/veritabani.dart). İlk açılışta
/// veritabanı boşsa uygulamayla gelen örnek veriler (assets/ornek_veri.json)
/// veritabanına yazılır. Açılışta bütün veri okunup bellekte tutulur; her
/// değişiklik hem bellekteki nesnelere hem veritabanına yazılır.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'kullanici.dart';
import 'model.dart';
import 'veritabani.dart';

const _oturumAnahtari = 'oturum_kullanici';

class UygulamaDurumu extends ChangeNotifier {
  UygulamaDurumu({KarbonVeritabani? veritabani}) : db = veritabani ?? KarbonVeritabani();

  /// Kalıcı kayıt yeri (SQLite)
  final KarbonVeritabani db;

  VeriSeti? veri;

  /// Giriş yapan kullanıcı
  Kullanici? oturum;

  /// Ekranları görüntülenen kullanıcı. Normalde oturumdaki kullanıcıdır;
  /// sistem yöneticisi başka bir kullanıcının ekranlarını önizlerken o kullanıcıdır.
  Kullanici? gorunen;

  /// null: tüm (görülebilen) tesisler
  String? seciliTesisId;
  int? seciliYil;

  List<Kullanici> get kullanicilar => veri?.kullanicilar ?? const [];

  /// Görüntülenen kullanıcının görebildiği tesisler
  List<Tesis> get gorunurTesisler {
    final v = veri;
    final k = gorunen;
    if (v == null || k == null) return [];
    if (k.rol.tumTesisler) return v.tesisler;
    return v.tesisler.where((t) => k.tesisler.contains(t.id)).toList();
  }

  List<Tesis> get seciliTesisler {
    final gorunur = gorunurTesisler;
    if (seciliTesisId == null) return gorunur;
    return gorunur.where((t) => t.id == seciliTesisId).toList();
  }

  Tesis? get seciliTesis {
    final gorunur = gorunurTesisler;
    if (gorunur.length == 1) return gorunur.first;
    return seciliTesisId == null ? null : seciliTesisler.firstOrNull;
  }

  /// Seçili yıl; seçilmemişse verisi olan en son yıl
  int get yil => seciliYil ?? veri?.yillar.firstOrNull ?? DateTime.now().year;

  bool get onizleme => gorunen != null && oturum != null && gorunen!.id != oturum!.id;

  void tesisSec(String? id) {
    seciliTesisId = id;
    notifyListeners();
  }

  void yilSec(int yil) {
    seciliYil = yil;
    notifyListeners();
  }

  /// Ekranları verilen kullanıcıya göre ayarlar (giriş, önizleme ya da önizlemeden dönüş).
  void gorunenAyarla(Kullanici? k) {
    gorunen = k;
    seciliTesisId = null;
    notifyListeners();
  }

  // ------------------------------------------------------------ yükleme / kaydetme

  /// Uygulama açılışı: kayıtlı veriyi (yoksa örnek veriyi) yükler ve
  /// "beni hatırla" ile kalan oturumu geri getirir.
  Future<void> baslat() async {
    await db.ac();
    if (await db.bosMu()) await db.hepsiniYaz(await _ornekVeri());
    veri = await db.hepsiniOku();
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_oturumAnahtari);
    final k = kullanicilar.where((x) => x.id == id && x.aktif).firstOrNull;
    if (k != null) {
      oturum = k;
      gorunen = k;
    }
    notifyListeners();
  }

  Future<VeriSeti> _ornekVeri() async => VeriSeti.fromJson(
      jsonDecode(await rootBundle.loadString('assets/ornek_veri.json', cache: false)) as Map<String, dynamic>);

  /// Tüm verileri silip örnek verileri yeniden yükler.
  Future<void> ornekVeriyiYukle() async {
    await db.hepsiniYaz(await _ornekVeri());
    veri = await db.hepsiniOku();
    seciliTesisId = null;
    seciliYil = null;
    final id = oturum?.id;
    oturum = kullanicilar.where((x) => x.id == id).firstOrNull ?? kullanicilar.first;
    gorunen = oturum;
    notifyListeners();
  }

  // ------------------------------------------------------------ veri girişi

  Future<void> kayitKaydet(Tesis tesis, String ay, Map<String, double> tuketim) async {
    await db.kayitKaydet(tesis.id, ay, tuketim);
    tesis.kayitKaydet(ay, tuketim);
    notifyListeners();
  }

  Future<void> kayitSil(Tesis tesis, String ay) async {
    await db.kayitSil(tesis.id, ay);
    tesis.kayitSil(ay);
    notifyListeners();
  }

  // ------------------------------------------------------------ tesisler

  /// Yeni tesisi ekler ya da mevcut tesisin bilgilerini kaydeder.
  Future<void> tesisKaydet(Tesis tesis) async {
    await db.tesisKaydet(tesis);
    if (!veri!.tesisler.contains(tesis)) veri!.tesisler.add(tesis);
    notifyListeners();
  }

  /// Tesisi, kayıtlarını ve kullanıcılardaki atamasını siler.
  Future<void> tesisSil(Tesis tesis) async {
    // Veritabanında kayıtlar ve atamalar ON DELETE CASCADE ile silinir.
    await db.tesisSil(tesis.id);
    veri!.tesisler.remove(tesis);
    final liste = veri!.kullanicilar;
    for (var i = 0; i < liste.length; i++) {
      if (liste[i].tesisler.contains(tesis.id)) {
        liste[i] = liste[i].kopya(tesisler: liste[i].tesisler.where((id) => id != tesis.id).toList());
      }
    }
    if (seciliTesisId == tesis.id) seciliTesisId = null;
    notifyListeners();
  }

  // ------------------------------------------------------------ kullanıcılar

  /// Kullanıcıyı ekler ya da günceller. Kural ihlalinde hata mesajını döner.
  Future<String?> kullaniciKaydet(Kullanici k) async {
    final liste = veri!.kullanicilar;
    final eposta = k.eposta.trim().toLowerCase();
    if (liste.any((x) => x.id != k.id && x.eposta.toLowerCase() == eposta)) {
      return 'Bu e-posta adresiyle kayıtlı başka bir kullanıcı var.';
    }
    if (k.rol == Rol.tesisMuduru && k.tesisler.length != 1) return 'Tesis müdürüne tek bir tesis atanmalı.';
    if (k.rol == Rol.personel && k.tesisler.isEmpty) return 'Personele en az bir tesis atanmalı.';
    final yeni = [for (final x in liste) x.id == k.id ? k : x];
    if (!liste.any((x) => x.id == k.id)) yeni.add(k);
    if (!yeni.any((x) => x.rol == Rol.sistemYoneticisi && x.aktif)) {
      return 'En az bir aktif sistem yöneticisi kalmalı.';
    }
    await db.kullaniciKaydet(k);
    liste
      ..clear()
      ..addAll(yeni);
    if (oturum?.id == k.id) oturum = k;
    if (gorunen?.id == k.id) gorunen = k;
    notifyListeners();
    return null;
  }

  Future<String?> kullaniciSil(Kullanici k) async {
    if (k.id == oturum?.id) return 'Kendi hesabınızı silemezsiniz.';
    await db.kullaniciSil(k.id);
    veri!.kullanicilar.removeWhere((x) => x.id == k.id);
    notifyListeners();
    return null;
  }

  // ------------------------------------------------------------ oturum

  /// Hata varsa mesajını döner, başarılıysa null.
  Future<String?> girisYap(String eposta, String sifre, {required bool hatirla}) async {
    final sonuc = girisDogrula(kullanicilar, eposta, sifre);
    if (sonuc.kullanici == null) return sonuc.hata;
    oturum = sonuc.kullanici;
    final prefs = await SharedPreferences.getInstance();
    if (hatirla) {
      await prefs.setString(_oturumAnahtari, oturum!.id);
    } else {
      await prefs.remove(_oturumAnahtari);
    }
    gorunenAyarla(oturum);
    return null;
  }

  Future<void> cikisYap() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_oturumAnahtari);
    oturum = null;
    gorunenAyarla(null);
  }
}

/// Durumu widget ağacına taşır: DurumKapsami.of(context) ile erişilir.
class DurumKapsami extends InheritedNotifier<UygulamaDurumu> {
  const DurumKapsami({super.key, required UygulamaDurumu durum, required super.child}) : super(notifier: durum);

  static UygulamaDurumu of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DurumKapsami>()!.notifier!;
}
