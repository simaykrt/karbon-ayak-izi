import 'package:flutter/material.dart';

import '../bilesenler/ortak.dart';
import '../veri/durum.dart';
import '../veri/kullanici.dart';
import 'giris_ekrani.dart';
import 'karsilastirma_ekrani.dart';
import 'kullanicilar_ekrani.dart';
import 'ozet_ekrani.dart';
import 'tesisler_ekrani.dart';
import 'veri_girisi_ekrani.dart';

class _Sekme {
  const _Sekme(this.ad, this.ikon, this.ekran);

  final String ad;
  final IconData ikon;
  final Widget ekran;
}

/// Rolüne göre hangi sekmelerin açılacağı
List<_Sekme> _sekmeler(Rol rol) {
  const ozet = _Sekme('Özet', Icons.insights_outlined, OzetEkrani());
  const veriGirisi = _Sekme('Veri Girişi', Icons.edit_note, VeriGirisiEkrani());
  const karsilastirma = _Sekme('Karşılaştırma', Icons.compare_arrows, KarsilastirmaEkrani());
  const tesisler = _Sekme('Tesisler', Icons.factory_outlined, TesislerEkrani());
  const kullanicilar = _Sekme('Kullanıcılar', Icons.people_outline, KullanicilarEkrani());
  return switch (rol) {
    Rol.sistemYoneticisi => [ozet, veriGirisi, karsilastirma, tesisler, kullanicilar],
    Rol.genelMudur => [ozet, karsilastirma, tesisler],
    Rol.tesisMuduru => [ozet, karsilastirma],
    Rol.personel => [ozet, veriGirisi, karsilastirma],
  };
}

/// Giriş yapılan (ya da sistem yöneticisinin önizlediği) kullanıcının ana ekranı.
class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key});

  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {
  int sekme = 0;

  @override
  Widget build(BuildContext context) {
    final durum = DurumKapsami.of(context);
    final k = durum.gorunen;
    if (k == null || durum.veri == null) return const Scaffold();
    final sekmeler = _sekmeler(k.rol);
    // Önizleme sırasında alttaki ekranın sekme sayısı değişebilir; seçim korunur.
    final secili = sekme < sekmeler.length ? sekme : 0;

    return Scaffold(
      appBar: AppBar(title: Text(sekmeler[secili].ad)),
      drawer: _Menu(kullanici: k, onizleme: durum.onizleme),
      body: Column(
        children: [
          if (durum.onizleme) _OnizlemeSeridi(k),
          Expanded(child: IndexedStack(index: secili, children: [for (final s in sekmeler) s.ekran])),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: secili,
        onDestinationSelected: (i) => setState(() => sekme = i),
        destinations: [for (final s in sekmeler) NavigationDestination(icon: Icon(s.ikon), label: s.ad)],
      ),
    );
  }
}

/// Soldan açılan menü: kullanıcı bilgisi, hakkında ve çıkış.
class _Menu extends StatelessWidget {
  const _Menu({required this.kullanici, required this.onizleme});

  final Kullanici kullanici;
  final bool onizleme;

  @override
  Widget build(BuildContext context) {
    final durum = DurumKapsami.of(context);
    return Drawer(
      shape: const RoundedRectangleBorder(),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: anaRenk,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 20, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RolAvatari(kullanici, yaricap: 24),
                const SizedBox(height: 12),
                Text(kullanici.adSoyad,
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
                Text(kullanici.eposta, style: const TextStyle(color: Color(0xFFD5E6DC), fontSize: 13)),
                const SizedBox(height: 8),
                Text(kullanici.rol.ad, style: const TextStyle(color: Colors.white, fontSize: 13)),
              ],
            ),
          ),
          if (kullanici.rol == Rol.sistemYoneticisi && !onizleme)
            ListTile(
              leading: const Icon(Icons.restore),
              title: const Text('Örnek verileri geri yükle'),
              onTap: () async {
                Navigator.pop(context);
                final onay = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Örnek veriler yüklensin mi?'),
                    content: const Text(
                        'Girilen bütün veriler, tesisler ve kullanıcılar silinip örnek verilerle değiştirilir.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yükle')),
                    ],
                  ),
                );
                if (onay == true) await durum.ornekVeriyiYukle();
              },
            ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Hakkında'),
            onTap: () {
              Navigator.pop(context);
              showAboutDialog(
                context: context,
                applicationName: 'Karbon Ayak İzi',
                applicationVersion: '2.0',
                children: const [
                  Text('Tesislerin aylık tüketimlerinden sera gazı emisyonunu hesaplar ve karşılaştırır.\n\n'
                      'Veriler bu cihazda saklanır.'),
                ],
              );
            },
          ),
          const Spacer(),
          const Divider(height: 1),
          ListTile(
            leading: Icon(onizleme ? Icons.close : Icons.logout),
            title: Text(onizleme ? 'Önizlemeyi kapat' : 'Çıkış yap'),
            onTap: () async {
              final gezgin = Navigator.of(context);
              gezgin.pop(); // menüyü kapat
              if (onizleme) {
                gezgin.pop(); // önizlenen ekrandan sistem yöneticisinin ekranına dön
                return;
              }
              await durum.cikisYap();
              gezgin.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const GirisEkrani()), (_) => false);
            },
          ),
          SizedBox(height: MediaQuery.of(context).padding.bottom + 8),
        ],
      ),
    );
  }
}

class _OnizlemeSeridi extends StatelessWidget {
  const _OnizlemeSeridi(this.kullanici);

  final Kullanici kullanici;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: const Color(0xFFEAF0F5),
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text('Önizleme: ${kullanici.adSoyad} (${kullanici.rol.ad})',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat')),
        ],
      ),
    );
  }
}
