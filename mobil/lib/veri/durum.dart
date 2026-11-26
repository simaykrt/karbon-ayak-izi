/// Uygulamanın verisi, oturum ve kullanıcının seçimleri (tesis, yıl).
///
/// Veriler cihazda (shared_preferences) JSON olarak saklanır. İlk açılışta
/// uygulamayla gelen örnek veri (assets/ornek_veri.json) yüklenir.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'kullanici.dart';
import 'model.dart';

const _veriAnahtari = 'veri_v2';
const _oturumAnahtari = 'oturum_kullanici';

class UygulamaDurumu extends ChangeNotifier {
  Veritabani? veri;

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
    final prefs = await SharedPreferences.getInstance();
    final kayitli = prefs.getString(_veriAnahtari);
    veri = kayitli != null ? Veritabani.fromJson(jsonDecode(kayitli) as Map<String, dynamic>) : await _ornekVeri();
    final id = prefs.getString(_oturumAnahtari);
    final k = kullanicilar.where((x) => x.id == id && x.aktif).firstOrNull;
    if (k != null) {
      oturum = k;
      gorunen = k;
    }
    notifyListeners();
  }

  Future<Veritabani> _ornekVeri() async => Veritabani.fromJson(
      jsonDecode(await rootBundle.loadString('assets/ornek_veri.json', cache: false)) as Map<String, dynamic>);

  Future<void> _kaydet() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_veriAnahtari, jsonEncode(veri!.toJson()));
  }

  /// Tüm verileri silip örnek verileri yeniden yükler.
  Future<void> ornekVeriyiYukle() async {
    veri = await _ornekVeri();
    seciliTesisId = null;
    seciliYil = null;
    final id = oturum?.id;
    oturum = kullanicilar.where((x) => x.id == id).firstOrNull ?? kullanicilar.first;
    gorunen = oturum;
    await _kaydet();
  }

  // ------------------------------------------------------------ veri girişi

  Future<void> kayitKaydet(Tesis tesis, String ay, Map<String, double> tuketim) {
    tesis.kayitKaydet(ay, tuketim);
    return _kaydet();
  }

  Future<void> kayitSil(Tesis tesis, String ay) {
    tesis.kayitSil(ay);
    return _kaydet();
  }

  // ------------------------------------------------------------ tesisler

  /// Yeni tesisi ekler ya da mevcut tesisin bilgilerini kaydeder.
  Future<void> tesisKaydet(Tesis tesis) {
    if (!veri!.tesisler.contains(tesis)) veri!.tesisler.add(tesis);
    return _kaydet();
  }

  /// Tesisi, kayıtlarını ve kullanıcılardaki atamasını siler.
  Future<void> tesisSil(Tesis tesis) {
    veri!.tesisler.remove(tesis);
    final liste = veri!.kullanicilar;
    for (var i = 0; i < liste.length; i++) {
      if (liste[i].tesisler.contains(tesis.id)) {
        liste[i] = liste[i].kopya(tesisler: liste[i].tesisler.where((id) => id != tesis.id).toList());
      }
    }
    if (seciliTesisId == tesis.id) seciliTesisId = null;
    return _kaydet();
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
    liste
      ..clear()
      ..addAll(yeni);
    if (oturum?.id == k.id) oturum = k;
    if (gorunen?.id == k.id) gorunen = k;
    await _kaydet();
    return null;
  }

  Future<String?> kullaniciSil(Kullanici k) async {
    if (k.id == oturum?.id) return 'Kendi hesabınızı silemezsiniz.';
    veri!.kullanicilar.removeWhere((x) => x.id == k.id);
    await _kaydet();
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
