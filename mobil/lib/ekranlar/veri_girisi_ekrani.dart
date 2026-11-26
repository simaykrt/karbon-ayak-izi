import 'package:flutter/material.dart';

import '../bilesenler/ortak.dart';
import '../veri/durum.dart';
import '../veri/faktorler.dart';
import '../veri/model.dart';
import '../veri/ozet.dart';

/// Seçilen tesis ve ay için tüketim miktarlarının girildiği form.
/// Personel yalnızca kendisine atanan tesisleri seçebilir.
class VeriGirisiEkrani extends StatefulWidget {
  const VeriGirisiEkrani({super.key});

  @override
  State<VeriGirisiEkrani> createState() => _VeriGirisiEkraniState();
}

class _VeriGirisiEkraniState extends State<VeriGirisiEkrani> {
  final _form = GlobalKey<FormState>();
  final _alanlar = {for (final k in kaynaklar) k.anahtar: TextEditingController()};

  String? _tesisId;
  int _yil = DateTime.now().year;
  int _ay = DateTime.now().month;

  /// Formun en son hangi tesis/ay için dolduruldu (değişince alanlar yeniden doldurulur)
  String? _yuklenen;

  @override
  void dispose() {
    for (final c in _alanlar.values) {
      c.dispose();
    }
    super.dispose();
  }

  String get _ayAnahtari => ayAnahtari(_yil, _ay);

  /// Alanlardaki değerleri sayıya çevirir. "1250,5" ve "1250.5" kabul edilir.
  Map<String, double> _tuketim() => {
        for (final e in _alanlar.entries)
          if ((double.tryParse(e.value.text.trim().replaceAll(',', '.')) ?? 0) > 0)
            e.key: double.parse(e.value.text.trim().replaceAll(',', '.')),
      };

  void _formuDoldur(Tesis tesis) {
    final kayit = tesis.kayitlar[_ayAnahtari] ?? const {};
    for (final e in _alanlar.entries) {
      final v = kayit[e.key];
      e.value.text = v == null ? '' : _yaz(v);
    }
    _yuklenen = '${tesis.id}|$_ayAnahtari';
  }

  static String _yaz(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString().replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final durum = DurumKapsami.of(context);
    final tesisler = durum.gorunurTesisler;
    if (tesisler.isEmpty) {
      return const Center(child: Text('Size atanmış tesis yok.', style: TextStyle(color: soluk)));
    }
    final tesis = tesisler.where((t) => t.id == _tesisId).firstOrNull ?? tesisler.first;
    if (_yuklenen != '${tesis.id}|$_ayAnahtari') _formuDoldur(tesis);
    final kayitVar = tesis.kayitlar.containsKey(_ayAnahtari);
    final onizleme = AySonucu.hesapla(_tuketim());
    final simdi = DateTime.now();

    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          DropdownButtonFormField<String>(
            key: ValueKey('vg-tesis-${tesis.id}'),
            initialValue: tesis.id,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Tesis', isDense: true, border: OutlineInputBorder()),
            items: [for (final t in tesisler) DropdownMenuItem(value: t.id, child: Text(t.ad))],
            onChanged: (id) => setState(() => _tesisId = id),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _ay,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Ay', isDense: true, border: OutlineInputBorder()),
                  items: [for (var i = 1; i <= 12; i++) DropdownMenuItem(value: i, child: Text(aylar[i - 1]))],
                  onChanged: (a) => setState(() => _ay = a!),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 120,
                child: DropdownButtonFormField<int>(
                  initialValue: _yil,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Yıl', isDense: true, border: OutlineInputBorder()),
                  items: [
                    for (var y = simdi.year; y >= simdi.year - 5; y--) DropdownMenuItem(value: y, child: Text('$y')),
                  ],
                  onChanged: (y) => setState(() => _yil = y!),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            kayitVar ? 'Bu ay için kayıt var; kaydederseniz güncellenir.' : 'Bu ay için henüz kayıt yok.',
            style: const TextStyle(fontSize: 13, color: soluk),
          ),
          const SizedBox(height: 8),
          for (final kapsam in [1, 2, 3])
            Card(
              child: ExpansionTile(
                initiallyExpanded: kapsam == 1,
                shape: const Border(),
                title: Text(kapsamAciklamalari[kapsam]!, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${ton(onizleme.kapsamlar[kapsam - 1], 2)} t CO2e'),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  for (final k in kaynaklar.where((k) => k.kapsam == kapsam))
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: TextFormField(
                        controller: _alanlar[k.anahtar],
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: k.ad,
                          suffixText: k.birim,
                          isDense: true,
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (_) => setState(() {}),
                        validator: (v) {
                          final m = (v ?? '').trim();
                          if (m.isEmpty) return null;
                          final s = double.tryParse(m.replaceAll(',', '.'));
                          if (s == null) return 'Sayı girin';
                          if (s < 0) return 'Negatif olamaz';
                          return null;
                        },
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text('Bu ay toplam: ${ton(onizleme.toplam, 2)} t CO2e',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Row(
            children: [
              if (kayitVar)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: kotuRenk),
                  onPressed: () => _sil(durum, tesis),
                  child: const Text('Kaydı sil'),
                ),
              if (kayitVar) const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(onPressed: () => _kaydet(durum, tesis), child: const Text('Kaydet')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _kaydet(UygulamaDurumu durum, Tesis tesis) async {
    if (!_form.currentState!.validate()) return;
    final tuketim = _tuketim();
    final mesaj = ScaffoldMessenger.of(context);
    if (tuketim.isEmpty) {
      mesaj.showSnackBar(const SnackBar(content: Text('En az bir tüketim miktarı girin.')));
      return;
    }
    await durum.kayitKaydet(tesis, _ayAnahtari, tuketim);
    mesaj.showSnackBar(SnackBar(content: Text('${tesis.ad}, ${aylar[_ay - 1]} $_yil kaydedildi.')));
  }

  Future<void> _sil(UygulamaDurumu durum, Tesis tesis) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Kayıt silinsin mi?'),
        content: Text('${tesis.ad}, ${aylar[_ay - 1]} $_yil kaydı silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil')),
        ],
      ),
    );
    if (onay != true) return;
    await durum.kayitSil(tesis, _ayAnahtari);
    _yuklenen = null;
    if (mounted) setState(() {});
  }
}
