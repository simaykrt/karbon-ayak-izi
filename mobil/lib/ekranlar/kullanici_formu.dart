import 'package:flutter/material.dart';

import '../bilesenler/ortak.dart';
import '../veri/durum.dart';
import '../veri/kullanici.dart';

/// Sistem yöneticisi: yeni kullanıcı ekler ya da [kullanici] verilirse onu düzenler.
class KullaniciFormu extends StatefulWidget {
  const KullaniciFormu({super.key, this.kullanici});

  final Kullanici? kullanici;

  @override
  State<KullaniciFormu> createState() => _KullaniciFormuState();
}

class _KullaniciFormuState extends State<KullaniciFormu> {
  final _form = GlobalKey<FormState>();
  late final _ad = TextEditingController(text: widget.kullanici?.adSoyad);
  late final _eposta = TextEditingController(text: widget.kullanici?.eposta);
  final _sifre = TextEditingController();
  late Rol _rol = widget.kullanici?.rol ?? Rol.personel;
  late final Set<String> _tesisler = {...?widget.kullanici?.tesisler};
  late bool _aktif = widget.kullanici?.aktif ?? true;
  String? _hata;

  @override
  void dispose() {
    _ad.dispose();
    _eposta.dispose();
    _sifre.dispose();
    super.dispose();
  }

  bool get _yeni => widget.kullanici == null;

  /// E-posta şifre özetinin parçası olduğu için e-posta değişince yeni şifre gerekir.
  bool get _sifreGerekli => _yeni || _eposta.text.trim().toLowerCase() != widget.kullanici!.eposta.toLowerCase();

  @override
  Widget build(BuildContext context) {
    final durum = DurumKapsami.of(context);
    final tesisler = durum.veri!.tesisler;
    return Scaffold(
      appBar: AppBar(
        title: Text(_yeni ? 'Yeni kullanıcı' : 'Kullanıcıyı düzenle'),
        actions: [
          if (!_yeni && widget.kullanici!.id != durum.oturum?.id)
            IconButton(tooltip: 'Kullanıcıyı sil', icon: const Icon(Icons.delete_outline), onPressed: _sil),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _ad,
              decoration: const InputDecoration(labelText: 'Ad soyad', border: OutlineInputBorder()),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Ad soyad gerekli' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _eposta,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'E-posta', border: OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
              validator: (v) =>
                  RegExp(r'^\S+@\S+\.\S+$').hasMatch((v ?? '').trim()) ? null : 'Geçerli bir e-posta girin',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _sifre,
              obscureText: true,
              decoration: InputDecoration(
                labelText: _sifreGerekli ? 'Şifre' : 'Yeni şifre (değiştirmeyecekseniz boş bırakın)',
                border: const OutlineInputBorder(),
              ),
              validator: (v) {
                final s = v ?? '';
                if (s.isEmpty) return _sifreGerekli ? 'Şifre gerekli' : null;
                return s.length < 6 ? 'Şifre en az 6 karakter olmalı' : null;
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Rol>(
              initialValue: _rol,
              decoration: const InputDecoration(labelText: 'Rol', border: OutlineInputBorder()),
              items: [for (final r in Rol.values) DropdownMenuItem(value: r, child: Text(r.ad))],
              onChanged: (r) => setState(() => _rol = r!),
            ),
            const SizedBox(height: 16),
            if (_rol.tumTesisler)
              const Text('Bu rol bütün tesisleri görür.', style: TextStyle(color: soluk))
            else ...[
              Text(_rol == Rol.tesisMuduru ? 'Tesis (bir tane seçin)' : 'Atanan tesisler',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final t in tesisler)
                    FilterChip(
                      label: Text(t.ad),
                      selected: _tesisler.contains(t.id),
                      onSelected: (secildi) => setState(() {
                        if (_rol == Rol.tesisMuduru) _tesisler.clear();
                        secildi ? _tesisler.add(t.id) : _tesisler.remove(t.id);
                      }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Hesap aktif'),
              value: _aktif,
              onChanged: (v) => setState(() => _aktif = v),
            ),
            if (_hata != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_hata!, style: const TextStyle(color: kotuRenk)),
              ),
            ElevatedButton(onPressed: _kaydet, child: Text(_yeni ? 'Kullanıcıyı ekle' : 'Kaydet')),
          ],
        ),
      ),
    );
  }

  Future<void> _kaydet() async {
    if (!_form.currentState!.validate()) return;
    final durum = DurumKapsami.of(context);
    final gezgin = Navigator.of(context);
    final eposta = _eposta.text.trim().toLowerCase();
    final eski = widget.kullanici;
    final k = Kullanici(
      id: eski?.id ?? 'k${DateTime.now().millisecondsSinceEpoch}',
      adSoyad: _ad.text.trim(),
      eposta: eposta,
      rol: _rol,
      tesisler: _rol.tumTesisler ? [] : _tesisler.toList(),
      aktif: _aktif,
      sifreOzeti: _sifre.text.isEmpty ? eski!.sifreOzeti : sifreOzeti(eposta, _sifre.text),
    );
    final hata = await durum.kullaniciKaydet(k);
    if (hata != null) {
      setState(() => _hata = hata);
      return;
    }
    gezgin.pop();
  }

  Future<void> _sil() async {
    final durum = DurumKapsami.of(context);
    final gezgin = Navigator.of(context);
    final onay = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Kullanıcı silinsin mi?'),
        content: Text('${widget.kullanici!.adSoyad} silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          TextButton(
              onPressed: () => Navigator.pop(c, true), child: const Text('Sil', style: TextStyle(color: kotuRenk))),
        ],
      ),
    );
    if (onay != true) return;
    final hata = await durum.kullaniciSil(widget.kullanici!);
    if (hata != null) {
      setState(() => _hata = hata);
      return;
    }
    gezgin.pop();
  }
}
