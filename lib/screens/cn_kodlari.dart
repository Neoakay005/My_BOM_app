import 'package:flutter/material.dart';

import '../db.dart';
import '../dialogs.dart';
import '../models.dart';
import '../util.dart';
import '../widgets.dart';

class CnKodlariEkrani extends StatefulWidget {
  const CnKodlariEkrani({super.key});
  @override
  State<CnKodlariEkrani> createState() => _CnKodlariEkraniState();
}

class _CnKodlariEkraniState extends State<CnKodlariEkrani> {
  List<Cn> _hepsi = Db.i.cnListe();
  String _ara = '';

  void _yukle() => setState(() => _hepsi = Db.i.cnListe());

  Future<void> _duzenle([Cn? c]) async {
    await cnDuzenle(context, c: c);
    _yukle();
  }

  @override
  Widget build(BuildContext context) {
    final a = _ara.toLowerCase().replaceAll(' ', '');
    final liste = _hepsi.where((c) => a.isEmpty || c.kod.contains(a) || c.aciklama.toLowerCase().replaceAll(' ', '').contains(a)).toList();
    final onayli = _hepsi.where((c) => c.onay).length;
    final byId = {for (final c in _hepsi) c.id: c};

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Baslik('CN kodları', alt: '$onayli / ${_hepsi.length} kod onaylı · kontrol ettiklerini "Onaylı" kutusundan işaretle', sag: [
        FilledButton.icon(onPressed: () => _duzenle(), icon: const Icon(Icons.add, size: 18), label: const Text('Yeni CN kodu')),
      ]),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(children: [
          SizedBox(width: 320, child: AramaKutusu(ipucu: 'Kod veya açıklama', onChanged: (v) => setState(() => _ara = v))),
        ]),
      ),
      const SizedBox(height: 12),
      Expanded(
        child: Tablo(
          onTap: (r) => _duzenle(byId[r['id']]),
          kolonlar: [
            Kolon('kod', 'CN kodu', bicim: cnFmt),
            const Kolon('aciklama', 'Açıklama', genislik: 460),
            const Kolon('kapsam', 'CBAM'),
            Kolon('onay', 'Onaylı', hucre: (r) => Checkbox(
                  value: r['onay'] == true,
                  onChanged: (v) {
                    Db.i.cnOnay(r['id'] as int, v ?? false);
                    _yukle();
                  },
                )),
            const Kolon('ef_d', 'Doğrudan tCO₂e/t', sayi: true, ondalik: 3),
            const Kolon('ef_i', 'Dolaylı tCO₂e/t', sayi: true, ondalik: 3),
            const Kolon('ef_kaynak', 'Emisyon kaynağı'),
            const Kolon('kullanim', 'Malzeme sayısı', sayi: true, ondalik: 0),
            const Kolon('notu', 'Not', genislik: 300),
          ],
          satirlar: [
            for (final c in liste)
              {
                'id': c.id,
                'kod': c.kod,
                'aciklama': c.aciklama,
                'kapsam': c.kapsam ? 'Evet' : 'Hayır',
                'onay': c.onay,
                'kullanim': c.kullanim,
                'ef_d': c.efD,
                'ef_i': c.efI,
                'ef_kaynak': c.efKaynak,
                'notu': c.notu,
              },
          ],
        ),
      ),
    ]);
  }
}
