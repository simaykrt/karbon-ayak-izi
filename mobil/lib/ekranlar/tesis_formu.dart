import 'package:flutter/material.dart';

import '../bilesenler/ortak.dart';
import '../veri/durum.dart';
import '../veri/faktorler.dart';
import '../veri/model.dart';

/// Sistem yöneticisi: yeni tesis ekler ya da [tesis] verilirse onu düzenler.
class TesisFormu extends StatefulWidget {
  const TesisFormu({super.key, this.tesis});

  final Tesis? tesis;

  @override
  State<TesisFormu> createState() => _TesisFormuState();
}

class _TesisFormuState extends State<TesisFormu> {
  final _form = GlobalKey<FormState>();
  late final _ad = TextEditingController(text: widget.tesis?.ad);
  late final _sehir = TextEditingController(text: widget.tesis?.sehir);
  late final _calisan = TextEditingController(text: widget.tesis == null ? '' : '${widget.tesis!.calisan}');
  late String _tur = tesisTurleri.contains(widget.tesis?.tur) ? widget.tesis!.tur : tesisTurleri.first;

  @override
  void dispose() {
    _ad.dispose();
    _sehir.dispose();
    _calisan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final yeni = widget.tesis == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(yeni ? 'Yeni tesis' : 'Tesisi düzenle'),
        actions: [
          if (!yeni) IconButton(tooltip: 'Tesisi sil', icon: const Icon(Icons.delete_outline), onPressed: _sil),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _ad,
              decoration: const InputDecoration(labelText: 'Tesis adı', border: OutlineInputBorder()),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Tesis adı gerekli' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _tur,
              decoration: const InputDecoration(labelText: 'Tür', border: OutlineInputBorder()),
              items: [for (final t in tesisTurleri) DropdownMenuItem(value: t, child: Text(t))],
              onChanged: (t) => setState(() => _tur = t!),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _sehir,
              decoration: const InputDecoration(labelText: 'Şehir', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _calisan,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Çalışan sayısı', border: OutlineInputBorder()),
              validator: (v) {
                final m = (v ?? '').trim();
                if (m.isEmpty) return null;
                final n = int.tryParse(m);
                return n == null || n < 0 ? 'Geçerli bir sayı girin' : null;
              },
            ),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: _kaydet, child: Text(yeni ? 'Tesisi ekle' : 'Kaydet')),
          ],
        ),
      ),
    );
  }

  Future<void> _kaydet() async {
    if (!_form.currentState!.validate()) return;
    final durum = DurumKapsami.of(context);
    final gezgin = Navigator.of(context);
    final tesis = widget.tesis ?? Tesis(id: 't${DateTime.now().millisecondsSinceEpoch}', ad: '');
    tesis
      ..ad = _ad.text.trim()
      ..tur = _tur
      ..sehir = _sehir.text.trim()
      ..calisan = int.tryParse(_calisan.text.trim()) ?? 0;
    await durum.tesisKaydet(tesis);
    gezgin.pop();
  }

  Future<void> _sil() async {
    final durum = DurumKapsami.of(context);
    final gezgin = Navigator.of(context);
    final tesis = widget.tesis!;
    final onay = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Tesis silinsin mi?'),
        content: Text('${tesis.ad} ve bütün aylık kayıtları silinecek. Bu işlem geri alınamaz.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Sil', style: TextStyle(color: kotuRenk)),
          ),
        ],
      ),
    );
    if (onay != true) return;
    await durum.tesisSil(tesis);
    gezgin.popUntil((r) => r.isFirst);
  }
}
