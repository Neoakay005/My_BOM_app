import 'package:flutter/material.dart';

import '../db.dart';
import '../dialogs.dart';
import '../models.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

/// Fatura bazında satışlar: bir satır = bir faturadaki bir ürün.
class SatislarEkrani extends StatefulWidget {
  const SatislarEkrani({super.key});
  @override
  State<SatislarEkrani> createState() => _SatislarEkraniState();
}

class _SatislarEkraniState extends State<SatislarEkrani> {
  String _ara = '';
  int? _firma; // null = tümü, -1 = firması belirtilmemiş
  int? _urun;
  String? _urunAd;

  @override
  void initState() {
    super.initState();
    final u = satistaOdak.value;
    if (u != null) {
      satistaOdak.value = null;
      _urun = u;
      _urunAd = Db.i.urun(u)?.ad;
    }
  }

  String get _firmaMetni {
    final f = _firma;
    if (f == null) return 'Tüm firmalar';
    if (f == -1) return 'Firması belirtilmemiş';
    return Db.i.musteriListe().where((m) => m.id == f).firstOrNull?.ad ?? 'Tüm firmalar';
  }

  Future<void> _firmaSec() async {
    final s = await musteriSec(context, secili: _firma, filtre: true);
    if (s != null) setState(() => _firma = s.id);
  }

  Future<void> _yeni() async {
    final urun = _urun == null ? null : Db.i.urun(_urun!);
    final firma = (_firma == null || _firma == -1) ? null : _firma;
    if (await sevkiyatDuzenle(context, urun: urun, musteriId: firma)) setState(() {});
  }

  Future<void> _duzenle(Sevkiyat v) async {
    if (await sevkiyatDuzenle(context, v: v)) setState(() {});
  }

  Future<void> _sil(Sevkiyat v) async {
    if (!await onayla(context, '${tarihGoster(v.tarih)} · ${v.kalemAd} · ${fmtK(v.adet)} ${v.birim}\n\nBu satış satırı silinsin mi?')) return;
    Db.i.sevkiyatSil(v.id!);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: seciliYil,
      builder: (context, yil, _) {
        final t = Theme.of(context).textTheme;
        final cs = Theme.of(context).colorScheme;
        final hepsi = Db.i.sevkiyatListe(yil: yil, musteri: _firma, urun: _urun);
        final parcalar = _ara.toLowerCase().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
        final liste = hepsi.where((v) {
          final metin = '${v.kalemAd} ${v.turEtiketi} ${v.fatura} ${v.musteriAd ?? ''} ${v.grupAd ?? ''} ${tarihGoster(v.tarih)} ${v.notu}'.toLowerCase();
          return parcalar.every(metin.contains);
        }).toList();
        final faturaSayisi = liste.map((v) => '${v.musteriId}|${v.fatura}|${v.tarih}').toSet().length;
        final toplamAdet = liste.where((v) => !v.malzemeSatisi).fold<double>(0, (a, v) => a + v.adet);
        final toplamKg = liste.where((v) => v.malzemeSatisi && v.birim == 'kg').fold<double>(0, (a, v) => a + v.adet);
        final uyari = liste.where((v) => v.yanlisFirma || v.musteriId == null).length;
        final byId = {for (final v in liste) v.id: v};

        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Baslik('Satışlar', alt: 'Fatura bazında: her satır bir faturadaki bir ürün (adet) ya da malzeme (kg). Satıra tıklayınca düzenlenir.', sag: [
            FilledButton.icon(onPressed: _yeni, icon: const Icon(Icons.add, size: 18), label: const Text('Yeni satış')),
          ]),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              YilSecici(yil: yil, onChanged: (v) => seciliYil.value = v),
              SizedBox(width: 260, child: SecimAlani(etiket: 'Firma', metin: _firmaMetni, onTap: _firmaSec)),
              if (_firma != null)
                IconButton(tooltip: 'Firma filtresini kaldır', onPressed: () => setState(() => _firma = null), icon: const Icon(Icons.close, size: 18)),
              if (_urun != null)
                InputChip(
                  avatar: const Icon(Icons.inventory_2_outlined, size: 16),
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 260),
                    child: Text('Ürün: ${_urunAd ?? ''}', overflow: TextOverflow.ellipsis),
                  ),
                  onDeleted: () => setState(() {
                    _urun = null;
                    _urunAd = null;
                  }),
                ),
              SizedBox(width: 260, child: AramaKutusu(ipucu: 'Ürün, fatura, tarih ara', onChanged: (v) => setState(() => _ara = v))),
              Etiket('${liste.length} satır · $faturaSayisi fatura · ${fmtK(toplamAdet)} adet ürün'
                  '${toplamKg > 0 ? ' · ${fmt(toplamKg, 1)} kg malzeme' : ''}'),
              if (uyari > 0) Etiket('$uyari uyarı', renk: kRenkUyari),
            ]),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: liste.isEmpty
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.receipt_long_outlined, size: 40, color: cs.outline),
                      const SizedBox(height: 8),
                      Text('$yil için satış yok.', style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                      const SizedBox(height: 8),
                      FilledButton.tonalIcon(onPressed: _yeni, icon: const Icon(Icons.add, size: 18), label: const Text('Satış ekle')),
                    ]),
                  )
                : Tablo(
                    onTap: (r) => _duzenle(byId[r['id']]!),
                    kolonlar: [
                      Kolon('tarih', 'Tarih', bicim: (v) => tarihGoster(s(v))),
                      const Kolon('fatura', 'Fatura'),
                      Kolon('firma', 'Firma', hucre: (r) {
                        final v = byId[r['id']]!;
                        return Row(mainAxisSize: MainAxisSize.min, children: [
                          if (v.yanlisFirma)
                            Tooltip(
                              message: 'Özel ürün: sahibi ${v.sahipAd ?? '?'} grubu',
                              child: const Padding(
                                padding: EdgeInsets.only(right: 4),
                                child: Icon(Icons.warning_amber_rounded, size: 16, color: kRenkUyari),
                              ),
                            ),
                          Text(v.musteriAd ?? '(firma yok)', style: TextStyle(color: v.musteriId == null ? kRenkUyari : null)),
                        ]);
                      }),
                      const Kolon('grup', 'Grup'),
                      Kolon('urun', 'Ürün / malzeme', hucre: (r) {
                        final v = byId[r['id']]!;
                        return SizedBox(
                          width: 340,
                          child: InkWell(
                            onTap: () async {
                              if (v.urunId != null) {
                                urunSayfasinaGit(v.urunId!);
                              } else {
                                final m = Db.i.malzeme(v.malzemeId!);
                                if (m != null) await malzemeDuzenle(context, m: m);
                                if (mounted) setState(() {});
                              }
                            },
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              if (v.malzemeSatisi)
                                Padding(padding: const EdgeInsets.only(right: 4), child: Icon(Icons.category_outlined, size: 15, color: cs.primary)),
                              Flexible(child: Text(v.kalemAd, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.primary))),
                            ]),
                          ),
                        );
                      }),
                      const Kolon('tip', 'Tür'),
                      Kolon('adet', 'Miktar', sayi: true, bicim: (x) => fmtK(x as num?)),
                      const Kolon('birim', 'Birim'),
                      const Kolon('notu', 'Not', genislik: 200),
                      Kolon('_', '', hucre: (r) {
                        final v = byId[r['id']]!;
                        return Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(tooltip: 'Düzenle', onPressed: () => _duzenle(v), icon: const Icon(Icons.edit_outlined, size: 17)),
                          IconButton(
                            tooltip: 'Sil',
                            onPressed: () => _sil(v),
                            icon: const Icon(Icons.delete_outline, size: 18, color: kRenkHata),
                          ),
                        ]);
                      }),
                    ],
                    satirlar: [
                      for (final v in liste)
                        {
                          'id': v.id,
                          'tarih': v.tarih,
                          'fatura': v.fatura,
                          'firma': v.musteriAd,
                          'grup': v.grupAd ?? '',
                          'urun': v.kalemAd,
                          'tip': v.turEtiketi,
                          'adet': v.adet,
                          'birim': v.birim,
                          'notu': v.notu,
                        },
                    ],
                  ),
          ),
        ]);
      },
    );
  }
}
