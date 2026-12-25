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
    final grupSayisi = _hepsi.map((m) => m.grupId).toSet().length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Baslik('Müşteriler',
          alt: '${_hepsi.length} firma · $grupSayisi grup. Firma = fatura kesilen tüzel kişi; grup = ana müşteri (özel ürünlerin sahibi).',
          sag: [
            FilledButton.icon(onPressed: () => _duzenle(), icon: const Icon(Icons.add, size: 18), label: const Text('Yeni firma')),
          ]),
      Expanded(
        child: Tablo(
          onTap: (r) => _duzenle(byId[r['id']]),
          kolonlar: [
            const Kolon('grup', 'Grup'),
            const Kolon('ad', 'Firma'),
            const Kolon('ulke', 'Ülke'),
            const Kolon('eori', 'EORI'),
            const Kolon('ozel', 'Grubun özel ürünleri', sayi: true, ondalik: 0),
            const Kolon('urun', 'Satılan ürün', sayi: true, ondalik: 0),
            const Kolon('fatura', 'Satış satırı', sayi: true, ondalik: 0),
            Kolon('_', '', hucre: (r) {
              final m = byId[r['id']]!;
              return Row(mainAxisSize: MainAxisSize.min, children: [
                TextButton.icon(
                  onPressed: () => urunlereGit(m.grupId),
                  icon: const Icon(Icons.arrow_forward, size: 16),
                  label: const Text('Grubun ürünleri'),
                ),
                TextButton.icon(
                  onPressed: () => _paket(m.id!),
                  icon: const Icon(Icons.inventory_outlined, size: 16),
                  label: Text('${seciliYil.value} veri paketi'),
                ),
                IconButton(tooltip: 'Düzenle', onPressed: () => _duzenle(m), icon: const Icon(Icons.edit_outlined, size: 18)),
              ]);
            }),
          ],
          satirlar: [
            for (final m in _hepsi)
              {
                'id': m.id,
                'grup': m.grupAd,
                'ad': m.ad,
                'ulke': m.ulke,
                'eori': m.eori,
                'ozel': m.ozelUrun,
                'urun': m.urunSayisi,
                'fatura': m.faturaSatiri,
              },
          ],
        ),
      ),
    ]);
  }
}
