import 'package:flutter/material.dart';

import '../db.dart';
import '../dialogs.dart';
import '../models.dart';
import '../util.dart';
import '../widgets.dart';
import '../theme.dart';

class MalzemelerEkrani extends StatefulWidget {
  const MalzemelerEkrani({super.key});
  @override
  State<MalzemelerEkrani> createState() => _MalzemelerEkraniState();
}

class _MalzemelerEkraniState extends State<MalzemelerEkrani> {
  List<Malzeme> _hepsi = Db.i.malzemeListe();
  String _ara = '';
  String? _grup;
  bool _cnsizler = false;

  void _yukle() => setState(() => _hepsi = Db.i.malzemeListe());

  Future<void> _duzenle([Malzeme? m]) async {
    await malzemeDuzenle(context, m: m);
    _yukle();
  }

  Future<void> _kopyala(Malzeme m) async {
    final yeni = await malzemeDuzenle(context, m: m, kopya: true);
    _yukle();
    if (yeni != null && mounted) bildir(context, '"${yeni.ad}" oluşturuldu.');
  }

  Future<void> _sil(Malzeme m) async {
    final silindi = await malzemeSilAkisi(context, m);
    _yukle();
    if (silindi && mounted) bildir(context, '"${m.ad}" silindi.');
  }

  @override
  Widget build(BuildContext context) {
    final parcalar = _ara.toLowerCase().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    final liste = _hepsi.where((m) {
      if (_grup != null && m.grup != _grup) return false;
      if (_cnsizler && m.cnId != null) return false;
      final metin = '${m.ad} ${m.grup} ${m.form} ${m.olcu} ${m.cnKod ?? ''} ${m.tedarikci} ${m.mense}'.toLowerCase();
      return parcalar.every(metin.contains);
    }).toList();
    final gruplar = _hepsi.map((m) => m.grup).toSet().toList()..sort();
    final byId = {for (final m in _hepsi) m.id: m};

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Baslik('Malzemeler', alt: 'Satıra tıklayınca malzeme kartı görüntülenir; değiştirmek için kartta Düzenle\'ye bas. Sağdaki simgelerle kopyala / sil.', sag: [
        FilledButton.icon(onPressed: () => _duzenle(), icon: const Icon(Icons.add, size: 18), label: const Text('Yeni malzeme')),
      ]),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(children: [
          SizedBox(width: 320, child: AramaKutusu(onChanged: (v) => setState(() => _ara = v))),
          const SizedBox(width: 12),
          SizedBox(
            width: 200,
            child: EtiketliSecim<String?>(
              etiket: 'Grup',
              value: _grup,
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Tümü')),
                for (final g in gruplar) DropdownMenuItem<String?>(value: g, child: Text(g)),
              ],
              onChanged: (v) => setState(() => _grup = v),
            ),
          ),
          const SizedBox(width: 12),
          FilterChip(label: const Text('CN atanmamışlar'), selected: _cnsizler, onSelected: (v) => setState(() => _cnsizler = v)),
          const SizedBox(width: 12),
          Text('${liste.length} malzeme', style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
      const SizedBox(height: 12),
      Expanded(
        child: Tablo(
          onTap: (r) => _duzenle(byId[r['id']]),
          kolonlar: [
            const Kolon('ad', 'Malzeme'),
            const Kolon('grup', 'Grup'),
            const Kolon('form', 'Form'),
            const Kolon('olcu', 'Ölçü'),
            const Kolon('birim', 'Birim'),
            Kolon('cn', 'CN kodu', hucre: (r) {
              final kod = r['cn'] as String?;
              if (kod == null) return Etiket('CN yok', renk: Theme.of(context).colorScheme.error);
              return Row(mainAxisSize: MainAxisSize.min, children: [
                Text(cnFmt(kod)),
                const SizedBox(width: 4),
                if (r['onay'] == true)
                  const Tooltip(message: 'Onaylı', child: Icon(Icons.verified, size: 16, color: kRenkBasari))
                else
                  const Tooltip(message: 'Öneri, kontrol edilmedi', child: Icon(Icons.help_outline, size: 16, color: kRenkUyari)),
              ]);
            }),
            const Kolon('kapsam', 'CBAM'),
            const Kolon('tedarikci', 'Tedarikçi'),
            const Kolon('mense', 'Menşe'),
            const Kolon('fire', 'Fire %', sayi: true, ondalik: 1),
            const Kolon('ef_d', 'Doğrudan tCO₂e/t', sayi: true, ondalik: 3),
            const Kolon('ef_i', 'Dolaylı tCO₂e/t', sayi: true, ondalik: 3),
            const Kolon('ef_kaynak', 'Emisyon kaynağı'),
            const Kolon('kullanim', 'Ürün sayısı', sayi: true, ondalik: 0),
            const Kolon('notu', 'Not', genislik: 320),
            Kolon('_', '', hucre: (r) {
              final m = byId[r['id']];
              if (m == null) return const SizedBox();
              return Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: 'Kopyala (yeni malzeme olarak)',
                  onPressed: () => _kopyala(m),
                  icon: const Icon(Icons.copy, size: 17),
                ),
                IconButton(
                  tooltip: 'Sil',
                  onPressed: () => _sil(m),
                  icon: const Icon(Icons.delete_outline, size: 18, color: kRenkHata),
                ),
              ]);
            }),
          ],
          satirlar: [
            for (final m in liste)
              {
                'id': m.id,
                'ad': m.ad,
                'grup': m.grup,
                'form': m.form,
                'olcu': m.olcu,
                'birim': m.birim,
                'cn': m.cnKod,
                'onay': m.cnOnay,
                'kapsam': m.cnId == null ? '' : (m.cnKapsam ? 'Evet' : 'Hayır'),
                'tedarikci': m.tedarikci,
                'mense': m.mense,
                'kullanim': m.kullanim,
                'fire': m.fire,
                'ef_d': m.efDEtkin,
                'ef_i': m.efIEtkin,
                'ef_kaynak': m.efKaynakEtkin,
                'notu': m.notu,
              },
          ],
        ),
      ),
    ]);
  }
}
