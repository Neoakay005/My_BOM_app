import 'package:flutter/material.dart';

import '../db.dart';
import '../util.dart';
import '../widgets.dart';
import '../theme.dart';

class SatislarEkrani extends StatefulWidget {
  const SatislarEkrani({super.key});
  @override
  State<SatislarEkrani> createState() => _SatislarEkraniState();
}

class _SatislarEkraniState extends State<SatislarEkrani> {
  String _ara = '';
  int? _odak;
  final _kaydirma = ScrollController();
  static const _satirYuksekligi = 48.0;

  @override
  void initState() {
    super.initState();
    _odak = satistaOdak.value;
    satistaOdak.value = null;
    if (_odak != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final i = Db.i.satisListe(seciliYil.value).indexWhere((r) => r['id'] == _odak);
        if (i < 0 || !_kaydirma.hasClients) return;
        _kaydirma.jumpTo((i * _satirYuksekligi - 150).clamp(0.0, _kaydirma.position.maxScrollExtent));
      });
    }
  }

  @override
  void dispose() {
    _kaydirma.dispose();
    super.dispose();
  }

  Future<void> _oncekiYildanKopyala(int yil) async {
    final ok = await onayla(context, '${yil - 1} adetleri $yil yılına kopyalansın mı?\n($yil için zaten girilmiş adetlere dokunulmaz.)',
        evet: 'Kopyala');
    if (!ok) return;
    final n = Db.i.satisKopyala(yil - 1, yil);
    if (!mounted) return;
    bildir(context, '$n ürünün adedi kopyalandı.');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: seciliYil,
      builder: (context, yil, _) {
        final hepsi = Db.i.satisListe(yil);
        final girilen = hepsi.where((r) => r['adet'] != null).length;
        final parcalar = _ara.toLowerCase().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
        final liste = hepsi.where((r) {
          final metin = '${r['ad']} ${r['musteri'] ?? ''}'.toLowerCase();
          return parcalar.every(metin.contains);
        }).toList();
        final kalin = Theme.of(context).textTheme.labelLarge;

        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Baslik('Satış adetleri', alt: 'Yazdığın anda kaydedilir; Enter ile alt satıra geçersin. Ürün adına tıklayınca ürün sayfası açılır.', sag: [
            OutlinedButton.icon(
              onPressed: () => _oncekiYildanKopyala(yil),
              icon: const Icon(Icons.content_copy, size: 18),
              label: Text('${yil - 1} adetlerini kopyala'),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(children: [
              YilSecici(yil: yil, onChanged: (v) => seciliYil.value = v),
              const SizedBox(width: 16),
              SizedBox(width: 320, child: AramaKutusu(ipucu: 'Ürün / müşteri ara', onChanged: (v) => setState(() => _ara = v))),
              const SizedBox(width: 16),
              Etiket('$girilen / ${hepsi.length} ürüne adet girildi'),
            ]),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
            child: Row(children: [
              Expanded(flex: 6, child: Text('Ürün', style: kalin)),
              Expanded(flex: 3, child: Text('Müşteri', style: kalin)),
              SizedBox(width: 160, child: Text('$yil adeti', style: kalin)),
              const SizedBox(width: 40),
            ]),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              controller: _kaydirma,
              itemExtent: _satirYuksekligi,
              itemCount: liste.length,
              itemBuilder: (_, i) {
                final r = liste[i];
                final id = r['id'] as int;
                final vurgulu = id == _odak;
                final cs = Theme.of(context).colorScheme;
                return Container(
                  color: vurgulu ? cs.secondaryContainer : null,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  child: Row(children: [
                    Expanded(
                      flex: 6,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: InkWell(
                          onTap: () => urunSayfasinaGit(id),
                          borderRadius: BorderRadius.circular(4),
                          child: Text(s(r['ad']),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: cs.primary, fontWeight: vurgulu ? FontWeight.w700 : FontWeight.w500)),
                        ),
                      ),
                    ),
                    Expanded(flex: 3, child: Text(s(r['musteri']), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    SizedBox(
                      width: 160,
                      child: _AdetHucresi(
                        key: ValueKey('${yil}_${r['id']}'),
                        urunId: r['id'] as int,
                        yil: yil,
                        adet: dN(r['adet']),
                        autofocus: vurgulu,
                        onKaydedildi: () => setState(() {}),
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: IconButton(
                        tooltip: 'Ürün sayfasına git',
                        onPressed: () => urunSayfasinaGit(id),
                        icon: const Icon(Icons.open_in_new, size: 18),
                      ),
                    ),
                  ]),
                );
              },
            ),
          ),
        ]);
      },
    );
  }
}

class _AdetHucresi extends StatefulWidget {
  final int urunId;
  final int yil;
  final double? adet;
  final bool autofocus;
  final VoidCallback onKaydedildi;
  const _AdetHucresi({super.key, required this.urunId, required this.yil, required this.adet, this.autofocus = false, required this.onKaydedildi});
  @override
  State<_AdetHucresi> createState() => _AdetHucresiState();
}

class _AdetHucresiState extends State<_AdetHucresi> {
  late final _c = TextEditingController(text: widget.adet == null ? '' : fmtK(widget.adet));
  final _odak = FocusNode();
  bool _hata = false;
  late bool _kayitli = widget.adet != null;

  @override
  void initState() {
    super.initState();
    // Kutudan çıkınca yalnızca üstteki sayacı tazele; kayıt her tuşta yapılıyor.
    _odak.addListener(() {
      if (!_odak.hasFocus && mounted) widget.onKaydedildi();
    });
  }

  @override
  void dispose() {
    _odak.dispose();
    _c.dispose();
    super.dispose();
  }

  /// Her değişiklikte doğrudan veritabanına yazar (sayfa değişse de kaybolmaz).
  void _yaz(String metin) {
    final t = metin.trim();
    final v = t.isEmpty ? null : sayiOku(t);
    if (t.isNotEmpty && (v == null || v < 0)) {
      setState(() => _hata = true);
      return;
    }
    Db.i.satisYaz(widget.urunId, widget.yil, v);
    setState(() {
      _hata = false;
      _kayitli = v != null && v > 0;
    });
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _c,
        focusNode: _odak,
        autofocus: widget.autofocus,
        textAlign: TextAlign.right,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          hintText: '—',
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          suffixIcon: _hata
              ? const Tooltip(message: 'Sayı gir (ör. 120 veya 12,5)', child: Icon(Icons.error, size: 16, color: kRenkHata))
              : _kayitli
                  ? const Tooltip(message: 'Kaydedildi', child: Icon(Icons.check_circle, size: 16, color: kRenkBasari))
                  : null,
          suffixIconConstraints: const BoxConstraints(minWidth: 28, minHeight: 20),
        ),
        onChanged: _yaz,
        onSubmitted: (_) {
          widget.onKaydedildi();
          FocusScope.of(context).nextFocus();
        },
      );
}
