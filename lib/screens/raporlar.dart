import 'package:flutter/material.dart';

import '../db.dart';
import '../dialogs.dart';
import '../export.dart';
import '../util.dart';
import '../widgets.dart';

class RaporlarEkrani extends StatefulWidget {
  const RaporlarEkrani({super.key});
  @override
  State<RaporlarEkrani> createState() => _RaporlarEkraniState();
}

class _RaporlarEkraniState extends State<RaporlarEkrani> {
  int _sekme = 0;
  bool _satissizlar = false;
  bool _calisiyor = false;
  int? _musteri; // null = tümü, -1 = müşterisi olmayanlar

  String get _musteriAdi {
    final m = _musteri;
    if (m == null) return 'Tüm müşteriler';
    if (m == -1) return 'Müşterisi olmayanlar';
    for (final x in Db.i.musteriListe()) {
      if (x.id == m) return x.ad;
    }
    return 'Tüm müşteriler';
  }

  Future<void> _musteriSec() async {
    final s = await musteriSec(context, secili: _musteri, filtre: true);
    if (s != null) setState(() => _musteri = s.id);
  }

  Future<void> _aktar(int yil) async {
    setState(() => _calisiyor = true);
    try {
      final yol = await excelAktar(yil, musteri: _musteri, musteriAdi: _musteriAdi);
      if (!mounted) return;
      bildir(context, 'Excel kaydedildi: $yol');
      await klasordeGoster(yol);
    } catch (e) {
      if (mounted) bildir(context, 'Excel oluşturulamadı: $e');
    } finally {
      if (mounted) setState(() => _calisiyor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: seciliYil,
      builder: (context, yil, _) {
        final satisVar = Db.i.satisListe(yil).any((r) => r['adet'] != null);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Baslik('Raporlar', alt: 'Reçete × yıllık satış adedi', sag: [
            FilledButton.icon(
              onPressed: _calisiyor ? null : () => _aktar(yil),
              icon: _calisiyor
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.file_download_outlined, size: 18),
              label: Text(_musteri == null ? "Tümünü Excel'e aktar" : "Filtreli Excel'e aktar"),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(spacing: 16, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              YilSecici(yil: yil, onChanged: (v) => seciliYil.value = v),
              Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 260, child: SecimAlani(etiket: 'Müşteri', metin: _musteriAdi, onTap: _musteriSec)),
                if (_musteri != null)
                  IconButton(
                    tooltip: 'Filtreyi kaldır',
                    onPressed: () => setState(() => _musteri = null),
                    icon: const Icon(Icons.close, size: 18),
                  ),
              ]),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Ürün × CN')),
                  ButtonSegment(value: 1, label: Text('CN özeti')),
                  ButtonSegment(value: 2, label: Text('Müşteri × CN')),
                  ButtonSegment(value: 4, label: Text('Kaplamalar')),
                  ButtonSegment(value: 3, label: Text('Uyarılar')),
                ],
                selected: {_sekme},
                onSelectionChanged: (s) => setState(() => _sekme = s.first),
              ),
              if (_sekme == 0 || _sekme == 4)
                FilterChip(
                  label: const Text('Satışı olmayan ürünleri de göster'),
                  selected: _satissizlar,
                  onSelected: (v) => setState(() => _satissizlar = v),
                ),
            ]),
          ),
          if (!satisVar && _sekme != 3)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text('$yil için satış adeti girilmemiş; yıllık toplamlar 0 görünür. "Satış adetleri" ekranından gir.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 12),
          Expanded(child: _icerik(yil)),
        ]);
      },
    );
  }

  Widget _icerik(int yil) {
    switch (_sekme) {
      case 0:
        var r0 = Db.i.raporUrunCn(yil, _musteri);
        if (!_satissizlar) r0 = r0.where((x) => d(x['adet']) > 0).toList();
        return Tablo(kolonlar: const [
          Kolon('urun', 'Ürün', genislik: 320),
          Kolon('musteri', 'Müşteri'),
          Kolon('adet', 'Adet', sayi: true, ondalik: 0),
          Kolon('cn', 'CN kodu', bicim: cnFmt),
          Kolon('cn_aciklama', 'CN açıklama', genislik: 300),
          Kolon('kapsam', 'CBAM'),
          Kolon('birim', 'Birim'),
          Kolon('birim_miktar', '1 ürün', sayi: true, ondalik: 3),
          Kolon('toplam', 'Yıllık toplam', sayi: true),
        ], satirlar: r0);
      case 1:
        final r1 = Db.i.raporCnOzet(yil, _musteri);
        final kapsamKg = r1.where((x) => x['kapsam'] == 'Evet' && x['birim'] == 'kg').fold<double>(0, (a, x) => a + d(x['toplam']));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Text('CBAM kapsamındaki toplam: ${fmt(kapsamKg)} kg (${fmt(kapsamKg / 1000, 3)} ton)',
                style: Theme.of(context).textTheme.titleMedium),
          ),
          Expanded(
            child: Tablo(kolonlar: const [
              Kolon('cn', 'CN kodu', bicim: cnFmt),
              Kolon('aciklama', 'Açıklama', genislik: 380),
              Kolon('kapsam', 'CBAM'),
              Kolon('onay', 'Onaylı'),
              Kolon('birim', 'Birim'),
              Kolon('urun_sayisi', 'Ürün sayısı', sayi: true, ondalik: 0),
              Kolon('toplam', 'Yıllık toplam', sayi: true),
              Kolon('ton', 'Ton', sayi: true, ondalik: 3),
            ], satirlar: r1),
          ),
        ]);
      case 2:
        return Tablo(kolonlar: const [
          Kolon('musteri', 'Müşteri'),
          Kolon('cn', 'CN kodu', bicim: cnFmt),
          Kolon('aciklama', 'Açıklama', genislik: 380),
          Kolon('birim', 'Birim'),
          Kolon('toplam', 'Yıllık toplam', sayi: true),
          Kolon('ton', 'Ton', sayi: true, ondalik: 3),
        ], satirlar: Db.i.raporMusteriCn(yil, _musteri));
      case 4:
        final ozet = Db.i.raporKaplamaOzet(yil, _musteri);
        var r4 = Db.i.raporKaplama(yil, _musteri);
        if (!_satissizlar) r4 = r4.where((x) => d(x['adet']) > 0).toList();
        final ozetMetni = ozet.isEmpty
            ? 'Bu yıl satışı olan üründe kaplama kaydı yok.'
            : ozet.map((o) => '${o['tur']}${s(o['malzeme']).isEmpty ? '' : ' (${o['malzeme']})'}: '
                '${o['kg_toplam'] == null ? '—' : '${fmt(o['kg_toplam'] as num)} kg'}'
                '${o['m2_toplam'] == null ? '' : ' · ${fmt(o['m2_toplam'] as num)} m²'}').join('   |   ');
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Text(ozetMetni, style: Theme.of(context).textTheme.titleSmall),
          ),
          Expanded(
            child: Tablo(kolonlar: const [
              Kolon('urun', 'Ürün', genislik: 300),
              Kolon('musteri', 'Müşteri'),
              Kolon('adet', 'Adet', sayi: true, ondalik: 0),
              Kolon('tur', 'İşlem'),
              Kolon('malzeme', 'Malzeme'),
              Kolon('renk', 'Renk / RAL'),
              Kolon('uygulayan', 'Uygulayan'),
              Kolon('kg_birim', 'kg / ürün', sayi: true, ondalik: 3),
              Kolon('kg_toplam', 'Yıllık kg', sayi: true),
              Kolon('m2_birim', 'm² / ürün', sayi: true, ondalik: 3),
              Kolon('m2_toplam', 'Yıllık m²', sayi: true),
            ], satirlar: r4),
          ),
        ]);
      default:
        return Tablo(kolonlar: const [
          Kolon('tur', 'Tür'),
          Kolon('kayit', 'Kayıt', genislik: 380),
          Kolon('detay', 'Detay', genislik: 520),
        ], satirlar: Db.i.uyarilar(yil, _musteri));
    }
  }
}
