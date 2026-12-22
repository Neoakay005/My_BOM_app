import 'package:flutter/material.dart';

import '../db.dart';
import '../dialogs.dart';
import '../export.dart';
import '../models.dart';
import '../widgets.dart';

class MusterilerEkrani extends StatefulWidget {
  const MusterilerEkrani({super.key});
  @override
  State<MusterilerEkrani> createState() => _MusterilerEkraniState();
}

class _MusterilerEkraniState extends State<MusterilerEkrani> {
  List<Musteri> _hepsi = Db.i.musteriListe();

  Future<void> _paket(int musteriId) async {
    try {
      final yol = await musteriPaketi(seciliYil.value, musteriId);
      if (!mounted) return;
      bildir(context, 'Veri paketi kaydedildi: $yol');
      await klasordeGoster(yol);
    } catch (e) {
      if (mounted) bildir(context, 'Veri paketi oluşturulamadı: $e');
    }
  }

  Future<void> _duzenle([Musteri? m]) async {
    await musteriDuzenle(context, m: m);
    setState(() => _hepsi = Db.i.musteriListe());
  }

  @override
  Widget build(BuildContext context) {
    final byId = {for (final m in _hepsi) m.id: m};
    final musterisiz = Db.i.urunListe().where((u) => u.musteriId == null).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Baslik('Müşteriler', alt: 'Satıra tıklayınca müşterinin ürünleri açılır.', sag: [
        if (musterisiz > 0)
          OutlinedButton.icon(
            onPressed: () => urunlereGit(-1),
            icon: const Icon(Icons.help_outline, size: 18),
            label: Text('Müşterisi olmayan ürünler ($musterisiz)'),
          ),
        FilledButton.icon(onPressed: () => _duzenle(), icon: const Icon(Icons.add, size: 18), label: const Text('Yeni müşteri')),
      ]),
      Expanded(
        child: Tablo(
          onTap: (r) => urunlereGit(r['id'] as int),
          kolonlar: [
            const Kolon('ad', 'Müşteri'),
            const Kolon('ulke', 'Ülke'),
            const Kolon('urun', 'Ürün sayısı', sayi: true, ondalik: 0),
            Kolon('_', '', hucre: (r) => Row(mainAxisSize: MainAxisSize.min, children: [
                  TextButton.icon(
                    onPressed: () => urunlereGit(r['id'] as int),
                    icon: const Icon(Icons.arrow_forward, size: 16),
                    label: const Text('Ürünleri gör'),
                  ),
                  TextButton.icon(
                    onPressed: () => _paket(r['id'] as int),
                    icon: const Icon(Icons.inventory_outlined, size: 16),
                    label: Text('${seciliYil.value} veri paketi'),
                  ),
                  IconButton(
                    tooltip: 'Düzenle',
                    onPressed: () => _duzenle(byId[r['id']]),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                  ),
                ])),
          ],
          satirlar: [
            for (final m in _hepsi) {'id': m.id, 'ad': m.ad, 'ulke': m.ulke, 'urun': m.urunSayisi},
          ],
        ),
      ),
    ]);
  }
}
