import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../db.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

/// Özet panosu: seçili yılın tonajı, CBAM kapsamı, emisyon ve en büyük kalemler.
class OzetEkrani extends StatelessWidget {
  const OzetEkrani({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: seciliYil,
      builder: (context, yil, _) {
        final o = Db.i.panoOzet(yil);
        final cnler = Db.i.panoEnBuyukCn(yil);
        final musteriler = Db.i.panoMusteriler(yil);
        final t = Theme.of(context).textTheme;
        final cs = Theme.of(context).colorScheme;

        final ton = d(o['ton']);
        final tonKapsam = d(o['ton_kapsam']);
        final tonDisi = d(o['ton_disi']);
        final emD = d(o['em_d']) + d(o['em_tesis']);
        final emI = d(o['em_i']);
        final efOrani = tonKapsam > 0 ? d(o['ton_ef_var']) / tonKapsam : 0.0;
        final satisYok = d(o['adet']) == 0;

        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Baslik('Özet', alt: '$yil · yıllık satış adedi × reçete · tüketimler brüt (fireli)', sag: [
            YilSecici(yil: yil, onChanged: (v) => seciliYil.value = v),
          ]),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (satisYok)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text('$yil için satış adedi girilmemiş; değerler 0 görünür. "Satışlar" ekranından gir.',
                        style: t.bodyMedium?.copyWith(color: kRenkUyari)),
                  ),
                Wrap(spacing: 12, runSpacing: 12, children: [
                  _Kutu('Satılan adet', fmt(d(o['adet']), 0), '${o['urun_sayisi']} ürün çeşidi'),
                  _Kutu('Malzeme tüketimi', '${fmt(ton, 2)} t', 'kg birimli tüm malzemeler'),
                  _Kutu('CBAM kapsamında', '${fmt(tonKapsam, 2)} t', ton > 0 ? '%${fmt(tonKapsam / ton * 100, 0)} oranında' : '—',
                      vurgu: true),
                  _Kutu('Doğrudan emisyon', '${fmt(emD, 2)} tCO₂e', 'öncüller + tesis'),
                  _Kutu('Dolaylı emisyon', '${fmt(emI, 2)} tCO₂e', 'öncüller'),
                  _Kutu('Emisyon verisi', '%${fmt(efOrani * 100, 0)}', 'kapsamdaki tonajın değeri girilmiş kısmı',
                      uyari: tonKapsam > 0 && efOrani < 0.999),
                ]),
                const SizedBox(height: 16),
                Wrap(spacing: 12, runSpacing: 12, children: [
                  SizedBox(
                    width: 340,
                    child: Kart(
                      baslik: 'CBAM kapsamı (ton)',
                      child: Row(children: [
                        SizedBox(
                          width: 130,
                          height: 130,
                          child: CustomPaint(
                            painter: _Halka(
                              oran: ton > 0 ? tonKapsam / ton : 0,
                              renk: cs.primary,
                              zemin: cs.surfaceContainerHighest,
                            ),
                            child: Center(
                              child: Text(ton > 0 ? '%${fmt(tonKapsam / ton * 100, 0)}' : '—', style: t.titleLarge),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            _Lejant(renk: cs.primary, etiket: 'Kapsam içi', deger: '${fmt(tonKapsam, 2)} t'),
                            const SizedBox(height: 8),
                            _Lejant(renk: cs.surfaceContainerHighest, etiket: 'Kapsam dışı', deger: '${fmt(tonDisi, 2)} t'),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                  SizedBox(
                    width: 420,
                    child: Kart(
                      baslik: 'En büyük 5 CN kodu (brüt ton)',
                      child: cnler.isEmpty
                          ? Text('Veri yok.', style: t.bodySmall)
                          : Column(children: [
                              for (final c in cnler)
                                _Cubuk(
                                  etiket: cnFmt(c['cn']).isEmpty ? 'CN tanımsız' : cnFmt(c['cn']),
                                  alt: s(c['cn_aciklama']),
                                  deger: d(c['ton']),
                                  enBuyuk: d(cnler.first['ton']),
                                  metin: '${fmt(d(c['ton']), 2)} t',
                                  renk: c['kapsam'] == 'Evet' ? cs.primary : cs.outline,
                                ),
                            ]),
                    ),
                  ),
                  SizedBox(
                    width: 420,
                    child: Kart(
                      baslik: 'Müşteriler (brüt ton · doğrudan tCO₂e)',
                      child: musteriler.isEmpty
                          ? Text('Veri yok.', style: t.bodySmall)
                          : Column(children: [
                              for (final m in musteriler)
                                _Cubuk(
                                  etiket: s(m['musteri']),
                                  deger: d(m['ton']),
                                  enBuyuk: musteriler.map((e) => d(e['ton'])).fold<double>(0, math.max),
                                  metin: '${fmt(d(m['ton']), 2)} t · ${fmt(d(m['em_d']), 2)} tCO₂e',
                                  renk: KoyuRenk.turuncu,
                                ),
                            ]),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ]);
      },
    );
  }
}

class _Kutu extends StatelessWidget {
  final String etiket;
  final String deger;
  final String alt;
  final bool vurgu;
  final bool uyari;
  const _Kutu(this.etiket, this.deger, this.alt, {this.vurgu = false, this.uyari = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Container(
      width: 200,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: uyari ? kRenkUyari : (vurgu ? cs.primary : cs.outlineVariant)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(etiket, style: t.bodySmall),
        const SizedBox(height: 6),
        Text(deger, style: t.titleLarge?.copyWith(fontSize: 22, color: uyari ? kRenkUyari : null)),
        const SizedBox(height: 2),
        Text(alt, style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}

class _Lejant extends StatelessWidget {
  final Color renk;
  final String etiket;
  final String deger;
  const _Lejant({required this.renk, required this.etiket, required this.deger});

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 8),
        Expanded(child: Text(etiket)),
        Text(deger, style: const TextStyle(fontWeight: FontWeight.w600)),
      ]);
}

class _Cubuk extends StatelessWidget {
  final String etiket;
  final String? alt;
  final double deger;
  final double enBuyuk;
  final String metin;
  final Color renk;
  const _Cubuk({required this.etiket, this.alt, required this.deger, required this.enBuyuk, required this.metin, required this.renk});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Tooltip(
      message: alt ?? '',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(etiket, maxLines: 1, overflow: TextOverflow.ellipsis)),
            Text(metin, style: t.bodySmall),
          ]),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: enBuyuk > 0 ? (deger / enBuyuk).clamp(0.0, 1.0) : 0,
              minHeight: 8,
              color: renk,
              backgroundColor: cs.surfaceContainerHigh,
            ),
          ),
        ]),
      ),
    );
  }
}

/// Basit halka grafik.
class _Halka extends CustomPainter {
  final double oran;
  final Color renk;
  final Color zemin;
  _Halka({required this.oran, required this.renk, required this.zemin});

  @override
  void paint(Canvas canvas, Size size) {
    const kalinlik = 16.0;
    final r = Rect.fromLTWH(kalinlik / 2, kalinlik / 2, size.width - kalinlik, size.height - kalinlik);
    final kalem = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = kalinlik
      ..strokeCap = StrokeCap.butt;
    canvas.drawArc(r, 0, 2 * math.pi, false, kalem..color = zemin);
    if (oran > 0) canvas.drawArc(r, -math.pi / 2, 2 * math.pi * oran.clamp(0.0, 1.0), false, kalem..color = renk);
  }

  @override
  bool shouldRepaint(_Halka eski) => eski.oran != oran || eski.renk != renk || eski.zemin != zemin;
}
