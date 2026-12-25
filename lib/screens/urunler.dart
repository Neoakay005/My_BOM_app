import 'package:flutter/material.dart';

import '../db.dart';
import '../dialogs.dart';
import '../models.dart';
import '../util.dart';
import '../widgets.dart';
import '../theme.dart';

class UrunlerEkrani extends StatefulWidget {
  const UrunlerEkrani({super.key});
  @override
  State<UrunlerEkrani> createState() => _UrunlerEkraniState();
}

class _UrunlerEkraniState extends State<UrunlerEkrani> {
  List<Urun> _hepsi = [];
  List<Grup> _gruplar = [];
  String _ara = '';
  int? _secili;
  final _kaydirma = ScrollController();
  static const _satirYuksekligi = 56.0;

  @override
  void initState() {
    super.initState();
    final a = acilacakUrun.value;
    if (a != null) {
      _secili = a;
      acilacakUrun.value = null;
    }
    _yukle();
    WidgetsBinding.instance.addPostFrameCallback((_) => _seciliyeKaydir());
  }

  @override
  void dispose() {
    _kaydirma.dispose();
    super.dispose();
  }

  void _seciliyeKaydir() {
    final i = _liste.indexWhere((u) => u.id == _secili);
    if (i < 0 || !_kaydirma.hasClients) return;
    final hedef = (i * _satirYuksekligi - 120).clamp(0.0, _kaydirma.position.maxScrollExtent);
    _kaydirma.jumpTo(hedef);
  }

  Set<int> _grubunUrunleri = {};

  void _yukle() => setState(() {
        _hepsi = Db.i.urunListe();
        _gruplar = Db.i.grupListe();
        final g = _grup;
        _grubunUrunleri = (g == null || g == -1) ? {} : Db.i.grubunUrunleri(g);
      });

  int? get _grup => urunGrupFiltresi.value;

  String get _filtreMetni {
    final g = _grup;
    if (g == null) return 'Tüm ürünler';
    if (g == -1) return 'OEM ürünler';
    for (final x in _gruplar) {
      if (x.id == g) return x.ad;
    }
    return 'Tüm ürünler';
  }

  List<Urun> get _liste {
    final parcalar = _ara.toLowerCase().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    final g = _grup;
    return _hepsi.where((u) {
      if (g == -1 && u.ozel) return false;
      if (g != null && g != -1 && !_grubunUrunleri.contains(u.id)) return false;
      final metin = '${u.ad} ${u.tipEtiketi} ${u.gtip}'.toLowerCase();
      return parcalar.every(metin.contains);
    }).toList();
  }

  Future<void> _yeni() async {
    final ad = await metinSor(context, 'Yeni ürün', 'Ürün adı');
    if (ad == null || ad.isEmpty) return;
    final g = _grup;
    final ozel = g != null && g != -1;
    _secili = Db.i.urunKaydet(Urun(ad: ad, tip: ozel ? 'ozel' : 'oem', sahipGrupId: ozel ? g : null));
    _yukle();
  }

  @override
  Widget build(BuildContext context) {
    final liste = _liste;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final uyari = liste.where((u) => u.satir == 0 || u.netBruttenBuyuk).length;

    return Row(children: [
      // ---------------------------------------------------- sol liste
      Container(
        width: 340,
        color: cs.surfaceContainerLowest,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 10, 10),
            child: Row(children: [
              Text('Ürünler', style: t.titleLarge),
              const Spacer(),
              IconButton.filledTonal(tooltip: 'Yeni ürün', onPressed: _yeni, icon: const Icon(Icons.add, size: 20)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(children: [
              AramaKutusu(ipucu: 'Ürün ara', onChanged: (v) => setState(() => _ara = v)),
              const SizedBox(height: 8),
              SecimAlani(
                etiket: 'Grup / tip',
                metin: _filtreMetni,
                onTap: () async {
                  final s = await grupSec(context, secili: _grup, filtre: true);
                  if (s == null) return;
                  urunGrupFiltresi.value = s.id;
                  _secili = null;
                  _yukle();
                },
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Row(children: [
              Text('${liste.length} ürün', style: t.bodySmall),
              const Spacer(),
              if (uyari > 0) Etiket('$uyari uyarı', renk: kRenkUyari),
            ]),
          ),
          const Divider(),
          Expanded(
            child: liste.isEmpty
                ? Center(child: Text('Ürün yok.', style: t.bodySmall))
                : ListView.builder(
                    controller: _kaydirma,
                    itemExtent: _satirYuksekligi,
                    padding: const EdgeInsets.all(6),
                    itemCount: liste.length,
                    itemBuilder: (_, i) {
                      final u = liste[i];
                      Widget? isaret;
                      if (u.satir == 0) {
                        isaret = Tooltip(message: 'Reçete boş', child: Icon(Icons.warning_amber_rounded, size: 18, color: kRenkUyari));
                      } else if (u.netBruttenBuyuk) {
                        isaret = Tooltip(message: 'Net ağırlık brütten büyük', child: Icon(Icons.error_outline, size: 18, color: cs.error));
                      }
                      return ListTile(
                        selected: u.id == _secili,
                        title: Text(u.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
                        subtitle: Text(
                          [u.tipEtiketi, u.brut == null ? '—' : '${fmtK(u.brut)} kg', if (u.kaplama.isNotEmpty) u.kaplama.replaceAll(',', ', ')].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: isaret,
                        onTap: () => setState(() => _secili = u.id),
                      );
                    },
                  ),
          ),
        ]),
      ),
      const VerticalDivider(width: 1),
      // ---------------------------------------------------- sağ detay
      Expanded(
        child: _secili == null
            ? Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.inventory_2_outlined, size: 40, color: cs.outline),
                  const SizedBox(height: 8),
                  Text('Soldan bir ürün seç', style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                ]),
              )
            : UrunDetay(
                key: ValueKey(_secili),
                urunId: _secili!,
                onDegisti: _yukle,
                onSilindi: () {
                  _secili = null;
                  _yukle();
                },
                onKopyalandi: (id) {
                  _secili = id;
                  _yukle();
                },
              ),
      ),
    ]);
  }
}

// ======================================================================== detay
class UrunDetay extends StatefulWidget {
  final int urunId;
  final VoidCallback onDegisti;
  final VoidCallback onSilindi;
  final ValueChanged<int> onKopyalandi;
  const UrunDetay({super.key, required this.urunId, required this.onDegisti, required this.onSilindi, required this.onKopyalandi});
  @override
  State<UrunDetay> createState() => _UrunDetayState();
}

class _UrunDetayState extends State<UrunDetay> {
  Urun? _u;
  List<ReceteSatir> _satirlar = [];
  List<Kaplama> _kaplamalar = [];
  String _tip = 'oem';
  int? _sahipGrupId;
  List<Grup> _gruplar = [];
  List<Sevkiyat> _satislar = [];
  bool _kirli = false;
  double? _satis;
  final _ad = TextEditingController();
  final _brut = TextEditingController();
  final _gtip = TextEditingController();
  final _not = TextEditingController();
  final _fire = TextEditingController();
  final _tesisEf = TextEditingController();
  List<Satir> _gecmis = [];
  bool _gecmisAcik = false;

  @override
  void initState() {
    super.initState();
    _yukle(alanlar: true);
  }

  void _yukle({bool alanlar = false}) {
    final u = Db.i.urun(widget.urunId);
    setState(() {
      _u = u;
      _satirlar = Db.i.recete(widget.urunId);
      _kaplamalar = Db.i.kaplamalar(widget.urunId);
      _satis = Db.i.satisAdet(widget.urunId, seciliYil.value);
      _gecmis = Db.i.degisiklikler(urunId: widget.urunId, limit: 50);
      _gruplar = Db.i.grupListe();
      _satislar = Db.i.sevkiyatListe(urun: widget.urunId);
      if (u != null && alanlar) {
        _ad.text = u.ad;
        _brut.text = u.brut == null ? '' : fmtK(u.brut);
        _fire.text = u.fire == null ? '' : fmtK(u.fire);
        _tesisEf.text = u.tesisEf == null ? '' : fmtK(u.tesisEf);
        _gtip.text = u.gtip;
        _not.text = u.notu;
        _tip = u.tip;
        _sahipGrupId = u.sahipGrupId;
        _kirli = false;
      }
    });
  }

  void _degisti() {
    _yukle();
    widget.onDegisti();
  }

  void _alanDegisti([Object? _]) {
    if (!_kirli) setState(() => _kirli = true);
  }

  void _kaydet() {
    final u = _u!;
    final ad = _ad.text.trim();
    if (ad.isEmpty) {
      bildir(context, 'Ürün adı boş olamaz.');
      return;
    }
    final hatalar = <String>[];
    final brut = sayiAlani(_brut, 'Brüt ağırlık', hatalar);
    final fire = sayiAlani(_fire, 'Fire', hatalar);
    final tesisEf = sayiAlani(_tesisEf, 'Tesis emisyonu', hatalar);
    if (_tip == 'ozel' && _sahipGrupId == null) hatalar.add('Müşteriye özel üründe sahip grubu seçilmeli');
    if (hatalar.isNotEmpty) {
      bildir(context, hatalar.join(', '));
      return;
    }
    u
      ..ad = ad
      ..brut = brut
      ..fire = fire
      ..tesisEf = tesisEf
      ..gtip = _gtip.text.trim()
      ..notu = _not.text.trim()
      ..tip = _tip
      ..sahipGrupId = _tip == 'ozel' ? _sahipGrupId : null;
    Db.i.urunKaydet(u);
    bildir(context, 'Kaydedildi.');
    _kirli = false;
    _degisti();
  }

  Future<void> _sil() async {
    if (!await onayla(context, '"${_u!.ad}" ve reçetesi silinsin mi?')) return;
    try {
      Db.i.urunSil(widget.urunId);
      widget.onSilindi();
    } catch (e) {
      if (mounted) bildir(context, e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _kopyala() async {
    final ad = await metinSor(context, 'Ürünü kopyala', 'Yeni ürün adı', baslangic: '${_u!.ad} (kopya)');
    if (ad == null || ad.isEmpty) return;
    widget.onKopyalandi(Db.i.urunKopyala(widget.urunId, ad));
  }

  String get _sahipAdi {
    for (final g in _gruplar) {
      if (g.id == _sahipGrupId) return g.ad;
    }
    return 'Grup seç';
  }

  Future<void> _sahipSec() async {
    final s = await grupSec(context, secili: _sahipGrupId);
    if (s == null || s.id == null) return;
    setState(() {
      if (s.id != _sahipGrupId) _kirli = true;
      _sahipGrupId = s.id;
    });
  }

  Future<void> _satisEkle() async {
    final u = _u;
    if (u == null) return;
    if (_kirli) {
      bildir(context, 'Önce ürün bilgilerini kaydet.');
      return;
    }
    if (await sevkiyatDuzenle(context, urun: u)) _degisti();
  }

  Future<void> _satisDuzenle(Sevkiyat v) async {
    if (await sevkiyatDuzenle(context, v: v)) _degisti();
  }

  /// Ürün firesini brüt ve net ağırlıktan hesaplar: (brüt − net) / net × 100.
  void _firiyiBruttenHesapla(double net) {
    final brut = sayiOku(_brut.text);
    if (brut == null || net <= 0 || brut < net) {
      bildir(context, 'Hesap için brüt ağırlık net ağırlıktan büyük olmalı.');
      return;
    }
    setState(() {
      _fire.text = fmt((brut - net) / net * 100, 2).replaceAll(RegExp(r',?0+$'), '');
      _kirli = true;
    });
  }

  Future<void> _satisaGit() async {
    if (_kirli && !await onayla(context, 'Kaydedilmemiş değişiklikler var. Kaydetmeden satış sayfasına geçilsin mi?', evet: 'Geç')) {
      return;
    }
    satislaraGit(widget.urunId);
  }

  Future<void> _kaplamaDuzenle([Kaplama? k]) async {
    if (await kaplamaDuzenle(context, urunId: widget.urunId, k: k)) _degisti();
  }

  Future<void> _malzemeEkle() async {
    final m = await malzemeSec(context);
    if (m == null || !mounted) return;
    if (_satirlar.any((s) => s.malzemeId == m.id)) {
      bildir(context, '${m.ad} bu reçetede zaten var; miktarını düzenleyebilirsin.');
      return;
    }
    final miktar = await miktarSor(context, baslik: m.ad, birim: m.birim);
    if (miktar == null) return;
    Db.i.receteEkle(widget.urunId, m.id!, miktar);
    _degisti();
  }

  Future<void> _miktarDuzenle(ReceteSatir s) async {
    final miktar = await miktarSor(context, baslik: s.malzemeAd, birim: s.birim, baslangic: s.miktar);
    if (miktar == null) return;
    Db.i.receteGuncelle(s.id, miktar);
    _degisti();
  }

  Future<void> _satirSil(ReceteSatir s) async {
    if (!await onayla(context, '${s.malzemeAd} reçeteden çıkarılsın mı?', evet: 'Çıkar')) return;
    Db.i.receteSil(s.id);
    _degisti();
  }

  Future<void> _malzemeKarti(ReceteSatir s) async {
    final m = Db.i.malzeme(s.malzemeId);
    if (m == null) return;
    await malzemeDuzenle(context, m: m);
    _degisti();
  }

  // ---------------------------------------------------- küçük tablo yardımcıları
  TableRow _satir(List<Widget> hucreler, {bool baslik = false}) {
    final cs = Theme.of(context).colorScheme;
    return TableRow(
      decoration: BoxDecoration(
        color: baslik ? cs.surfaceContainerLow : null,
        border: Border(bottom: BorderSide(color: cs.outlineVariant.withAlpha(baslik ? 255 : 120))),
      ),
      children: [
        for (final h in hucreler)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), child: h),
      ],
    );
  }

  Widget _bas(String s, {bool sag = false}) => Text(s,
      textAlign: sag ? TextAlign.right : TextAlign.left,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurfaceVariant));

  @override
  Widget build(BuildContext context) {
    final u = _u;
    if (u == null) return const Center(child: Text('Ürün bulunamadı.'));
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final net = _satirlar.where((s) => s.birim == 'kg').fold<double>(0, (a, s) => a + s.miktar);
    final brut = sayiOku(_brut.text);
    final fazla = brut != null && net > brut + 0.0001;

    // Fire ve emisyon (1 ürün). kg × tCO2e/t = kgCO2e.
    final urunFire = sayiOku(_fire.text);
    final tesisEf = sayiOku(_tesisEf.text);
    double fireOf(ReceteSatir s) => urunFire ?? s.malzemeFire ?? 0;
    double brutOf(ReceteSatir s) => s.miktar * (1 + fireOf(s) / 100);
    var brutTuketim = 0.0, emD = 0.0, emI = 0.0;
    var efEksik = 0;
    final cnToplam = <String, double>{};
    final cnBrut = <String, double>{};
    final cnEm = <String, double?>{};
    final cnAciklama = <String, String>{};
    for (final s in _satirlar) {
      final k = '${s.cnKod ?? ''}|${s.birim}';
      final b = brutOf(s);
      cnToplam[k] = (cnToplam[k] ?? 0) + s.miktar;
      cnBrut[k] = (cnBrut[k] ?? 0) + b;
      cnAciklama[k] = s.cnAciklama ?? 'CN tanımsız';
      if (s.birim == 'kg') {
        brutTuketim += b;
        if (s.efD != null) {
          emD += b * s.efD!;
          cnEm[k] = (cnEm[k] ?? 0) + b * s.efD!;
        } else {
          efEksik++;
          cnEm.putIfAbsent(k, () => null);
        }
        if (s.efI != null) emI += b * s.efI!;
      }
    }
    final tesisEm = tesisEf == null ? 0.0 : net * tesisEf;
    final toplamEm = emD + tesisEm;
    final see = net > 0 ? toplamEm / net : null;
    final kaplamaKg = _kaplamalar.fold<double>(0, (a, k) => a + (k.miktarKg ?? 0));
    final cnSayisi = _satirlar.map((s) => s.cnKod).whereType<String>().toSet().length;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // ---------------------------------------------------- üst şerit
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 16, 12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(u.ad, style: t.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text([u.tipEtiketi, if (u.gtip.isNotEmpty) 'GTİP ${u.gtip}'].join(' · '), style: t.bodySmall),
            ]),
          ),
          if (_kirli) Padding(padding: const EdgeInsets.only(right: 8), child: Etiket('Kaydedilmedi', renk: kRenkUyari)),
          Tooltip(
            message: 'Satış adetleri sayfasında bu ürüne git',
            child: OutlinedButton.icon(
              onPressed: _satisaGit,
              icon: const Icon(Icons.edit_calendar_outlined, size: 18),
              label: Text('${seciliYil.value} satış: ${_satis == null ? 'adet yok' : '${fmtK(_satis)} adet'}'),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: _kaydet, icon: const Icon(Icons.check, size: 18), label: const Text('Kaydet')),
          const SizedBox(width: 4),
          PopupMenuButton<String>(
            tooltip: 'Diğer',
            icon: const Icon(Icons.more_vert),
            onSelected: (v) => v == 'kopya' ? _kopyala() : _sil(),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'kopya', height: 38, child: ListTile(leading: Icon(Icons.copy, size: 18), title: Text('Kopyala'))),
              PopupMenuItem(
                value: 'sil',
                height: 38,
                child: ListTile(
                  leading: Icon(Icons.delete_outline, size: 18, color: cs.error),
                  title: Text('Sil', style: TextStyle(color: cs.error)),
                ),
              ),
            ],
          ),
        ]),
      ),
      const Divider(),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // ------------------------------------------------ göstergeler
            Wrap(spacing: 8, runSpacing: 8, children: [
              Gosterge('Net (kg malzeme)', '${fmtK(net)} kg', uyari: fazla),
              Gosterge('Brüt', brut == null ? '—' : '${fmtK(brut)} kg'),
              Gosterge('Fark', brut == null ? '—' : '${fmtK(brut - net)} kg', uyari: fazla),
              Gosterge('Malzeme', '${_satirlar.length} kalem'),
              Gosterge('CN kodu', '$cnSayisi farklı'),
              if (kaplamaKg > 0) Gosterge('Kaplama malzemesi', '${fmtK(kaplamaKg)} kg'),
              if (brutTuketim > net + 0.0001) Gosterge('Brüt tüketim (fireli)', '${fmt(brutTuketim)} kg'),
              Gosterge('Gömülü emisyon (doğrudan)', '${fmt(toplamEm)} kgCO₂e', uyari: efEksik > 0),
              Gosterge('SEE doğrudan', see == null ? '—' : '${fmt(see, 3)} tCO₂e/t'),
              if (emI > 0) Gosterge('Dolaylı', '${fmt(emI)} kgCO₂e'),
            ]),
            if (efEksik > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('$efEksik malzemede emisyon değeri yok, toplam eksik hesaplanıyor. Malzeme kartına ya da CN koduna değer gir.',
                    style: t.bodySmall?.copyWith(color: kRenkUyari)),
              ),
            if (fazla)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Net malzeme toplamı brütten fazla; reçeteyi veya brüt değeri kontrol et.',
                    style: t.bodySmall?.copyWith(color: cs.error)),
              ),
            const SizedBox(height: 16),
            // ------------------------------------------------ bilgiler
            Kart(
              baslik: 'Ürün bilgileri',
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(spacing: 10, runSpacing: 10, children: [
                  SizedBox(width: 420, child: metinAlani(_ad, 'Ürün adı', onChanged: _alanDegisti)),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'oem', label: Text('OEM'), icon: Icon(Icons.public, size: 16)),
                      ButtonSegment(value: 'ozel', label: Text('Müşteriye özel'), icon: Icon(Icons.lock_outline, size: 16)),
                    ],
                    selected: {_tip},
                    onSelectionChanged: (s) => setState(() {
                      _tip = s.first;
                      _kirli = true;
                    }),
                  ),
                  if (_tip == 'ozel')
                    SizedBox(width: 260, child: SecimAlani(etiket: 'Sahip grup *', metin: _sahipAdi, onTap: _sahipSec)),
                  SizedBox(
                    width: 140,
                    child: metinAlani(_brut, 'Brüt ağırlık', sonEk: 'kg', onChanged: (v) {
                      _alanDegisti();
                      setState(() {});
                    }),
                  ),
                  SizedBox(width: 180, child: metinAlani(_gtip, 'GTİP (ürün)', onChanged: _alanDegisti)),
                  SizedBox(
                    width: 190,
                    child: Row(children: [
                      Expanded(
                        child: metinAlani(_fire, 'Fire (ürün)', sonEk: '%', onChanged: (v) {
                          _alanDegisti();
                          setState(() {});
                        }),
                      ),
                      IconButton(
                        tooltip: 'Brüt ve net ağırlıktan hesapla',
                        onPressed: () => _firiyiBruttenHesapla(net),
                        icon: const Icon(Icons.calculate_outlined, size: 18),
                      ),
                    ]),
                  ),
                  SizedBox(
                    width: 210,
                    child: metinAlani(_tesisEf, 'Tesis emisyonu', sonEk: 'tCO₂e/t', onChanged: (v) {
                      _alanDegisti();
                      setState(() {});
                    }),
                  ),
                  SizedBox(width: 620, child: metinAlani(_not, 'Not', onChanged: _alanDegisti)),
                  Text('Fire boşsa malzeme kartındaki fire kullanılır. Tesis emisyonu: kendi tesisindeki doğrudan emisyon, ton ürün başına.',
                      style: t.bodySmall),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            // ------------------------------------------------ reçete
            Kart(
              baslik: 'Malzeme reçetesi · 1 ürün',
              sag: [
                FilledButton.tonalIcon(onPressed: _malzemeEkle, icon: const Icon(Icons.add, size: 18), label: const Text('Malzeme ekle')),
              ],
              child: _satirlar.isEmpty
                  ? Padding(padding: const EdgeInsets.all(12), child: Text('Henüz malzeme yok.', style: t.bodySmall))
                  : Table(
                      columnWidths: const {
                        0: FlexColumnWidth(3),
                        1: FlexColumnWidth(1.6),
                        2: FixedColumnWidth(120),
                        3: FixedColumnWidth(100),
                        4: FixedColumnWidth(56),
                        5: FixedColumnWidth(64),
                        6: FixedColumnWidth(80),
                      },
                      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                      children: [
                        _satir([
                          _bas('Malzeme'), _bas('Grup'), _bas('CN kodu'), _bas('Miktar', sag: true), _bas('Birim'),
                          _bas('Fire %', sag: true), const SizedBox(),
                        ], baslik: true),
                        for (final s in _satirlar)
                          _satir([
                            InkWell(
                              onTap: () => _malzemeKarti(s),
                              child: Text(s.malzemeAd, style: TextStyle(color: cs.primary, fontWeight: FontWeight.w500)),
                            ),
                            Text(s.grup, style: t.bodySmall),
                            s.cnKod == null
                                ? Align(alignment: Alignment.centerLeft, child: Etiket('CN yok', renk: cs.error))
                                : Tooltip(message: s.cnAciklama ?? '', child: Text(cnFmt(s.cnKod))),
                            InkWell(
                              onTap: () => _miktarDuzenle(s),
                              child: Text(fmtK(s.miktar), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600)),
                            ),
                            Text(s.birim, style: t.bodySmall),
                            Text(s.birim == 'kg' && fireOf(s) > 0 ? fmtK(fireOf(s)) : '—', textAlign: TextAlign.right, style: t.bodySmall),
                            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                              _kucukDugme(Icons.edit_outlined, 'Miktarı düzenle', () => _miktarDuzenle(s)),
                              _kucukDugme(Icons.close, 'Reçeteden çıkar', () => _satirSil(s)),
                            ]),
                          ]),
                      ],
                    ),
            ),
            const SizedBox(height: 14),
            Kart(
              baslik: 'Yüzey işlem / kaplama · 1 ürün',
              sag: [
                FilledButton.tonalIcon(onPressed: () => _kaplamaDuzenle(), icon: const Icon(Icons.add, size: 18), label: const Text('İşlem ekle')),
              ],
              child: _kaplamalar.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text('Kaplama yok. Galvaniz, toz boya, eloksal gibi işlemleri buradan ekle.', style: t.bodySmall),
                    )
                  : Table(
                      columnWidths: const {
                        0: FlexColumnWidth(2),
                        1: FlexColumnWidth(2),
                        2: FlexColumnWidth(1.2),
                        3: FixedColumnWidth(80),
                        4: FixedColumnWidth(90),
                        5: FixedColumnWidth(90),
                        6: FlexColumnWidth(1.5),
                        7: FixedColumnWidth(70),
                      },
                      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                      children: [
                        _satir([
                          _bas('İşlem'), _bas('Malzeme'), _bas('Renk / RAL'), _bas('Kalınlık'),
                          _bas('Miktar (kg)', sag: true), _bas('Yüzey (m²)', sag: true), _bas('Uygulayan'), const SizedBox(),
                        ], baslik: true),
                        for (final k in _kaplamalar)
                          _satir([
                            InkWell(
                              onTap: () => _kaplamaDuzenle(k),
                              child: Text(k.tur, style: TextStyle(color: cs.primary, fontWeight: FontWeight.w500)),
                            ),
                            Text(k.malzeme),
                            Text(k.renk),
                            Text(k.kalinlik, style: t.bodySmall),
                            Text(k.miktarKg == null ? '—' : fmtK(k.miktarKg), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(k.alanM2 == null ? '—' : fmtK(k.alanM2), textAlign: TextAlign.right),
                            Text(k.uygulayan, style: t.bodySmall),
                            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                              _kucukDugme(Icons.edit_outlined, 'Düzenle', () => _kaplamaDuzenle(k)),
                              _kucukDugme(Icons.close, 'Sil', () async {
                                if (!await onayla(context, '"${k.tur}" kaydı silinsin mi?')) return;
                                Db.i.kaplamaSil(k.id!);
                                _degisti();
                              }),
                            ]),
                          ]),
                      ],
                    ),
            ),
            const SizedBox(height: 14),
            Kart(
              baslik: 'Satışlar (faturalar) · ${_satislar.length} satır · toplam ${fmtK(_satislar.fold<double>(0, (a, v) => a + v.adet))} adet',
              sag: [
                FilledButton.tonalIcon(onPressed: _satisEkle, icon: const Icon(Icons.add, size: 18), label: const Text('Satış ekle')),
              ],
              child: _satislar.isEmpty
                  ? Padding(padding: const EdgeInsets.all(12), child: Text('Bu ürüne henüz satış girilmemiş.', style: t.bodySmall))
                  : Table(
                      columnWidths: const {
                        0: FixedColumnWidth(100),
                        1: FixedColumnWidth(110),
                        2: FlexColumnWidth(2),
                        3: FixedColumnWidth(90),
                        4: FixedColumnWidth(40),
                      },
                      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                      children: [
                        _satir([_bas('Tarih'), _bas('Fatura'), _bas('Firma'), _bas('Adet', sag: true), const SizedBox()], baslik: true),
                        for (final v in _satislar.take(30))
                          _satir([
                            Text(tarihGoster(v.tarih)),
                            Text(v.fatura.isEmpty ? '—' : v.fatura, style: t.bodySmall),
                            Row(children: [
                              if (v.yanlisFirma)
                                const Padding(
                                  padding: EdgeInsets.only(right: 4),
                                  child: Tooltip(message: 'Özel ürün, sahibi olmayan firmaya', child: Icon(Icons.warning_amber_rounded, size: 16, color: kRenkUyari)),
                                ),
                              Expanded(child: Text(v.musteriAd ?? '(firma yok)', overflow: TextOverflow.ellipsis)),
                            ]),
                            Text(fmtK(v.adet), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600)),
                            _kucukDugme(Icons.edit_outlined, 'Düzenle', () => _satisDuzenle(v)),
                          ]),
                      ],
                    ),
            ),
            if (cnToplam.isNotEmpty) ...[
              const SizedBox(height: 14),
              Kart(
                baslik: 'CN kırılımı · 1 ürün',
                child: Table(
                  columnWidths: const {
                    0: FixedColumnWidth(110),
                    1: FlexColumnWidth(),
                    2: FixedColumnWidth(90),
                    3: FixedColumnWidth(90),
                    4: FixedColumnWidth(50),
                    5: FixedColumnWidth(120),
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    _satir([
                      _bas('CN kodu'), _bas('Açıklama'), _bas('Net', sag: true), _bas('Brüt', sag: true), _bas('Birim'),
                      _bas('Emisyon kgCO₂e', sag: true),
                    ], baslik: true),
                    for (final e in cnToplam.entries)
                      _satir([
                        Text(e.key.split('|').first.isEmpty ? '—' : cnFmt(e.key.split('|').first)),
                        Text(cnAciklama[e.key] ?? '', overflow: TextOverflow.ellipsis),
                        Text(fmtK(e.value), textAlign: TextAlign.right),
                        Text(fmtK(cnBrut[e.key]), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(e.key.split('|').last, style: t.bodySmall),
                        Text(
                          e.key.endsWith('|kg') ? (cnEm[e.key] == null ? 'değer yok' : fmt(cnEm[e.key], 2)) : '—',
                          textAlign: TextAlign.right,
                          style: TextStyle(color: e.key.endsWith('|kg') && cnEm[e.key] == null ? kRenkUyari : null),
                        ),
                      ]),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Kart(
              baslik: 'Değişiklik geçmişi',
              sag: [
                TextButton.icon(
                  onPressed: () => setState(() => _gecmisAcik = !_gecmisAcik),
                  icon: Icon(_gecmisAcik ? Icons.expand_less : Icons.expand_more, size: 18),
                  label: Text(_gecmisAcik ? 'Gizle' : 'Göster (${_gecmis.length})'),
                ),
              ],
              child: !_gecmisAcik
                  ? const SizedBox.shrink()
                  : _gecmis.isEmpty
                      ? Padding(padding: const EdgeInsets.all(12), child: Text('Henüz kayıt yok.', style: t.bodySmall))
                      : Table(
                          columnWidths: const {
                            0: FixedColumnWidth(130),
                            1: FixedColumnWidth(110),
                            2: FlexColumnWidth(1.4),
                            3: FixedColumnWidth(110),
                            4: FlexColumnWidth(1.2),
                          },
                          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                          children: [
                            _satir([_bas('Zaman'), _bas('Kullanıcı'), _bas('Konu'), _bas('İşlem'), _bas('Eski → yeni')], baslik: true),
                            for (final g in _gecmis)
                              _satir([
                                Text(s(g['zaman']).substring(0, 16), style: t.bodySmall),
                                Text(s(g['kullanici']), style: t.bodySmall),
                                Text(s(g['konu'])),
                                Text(s(g['islem']), style: t.bodySmall),
                                Text([
                                  if (s(g['eski']).isNotEmpty) s(g['eski']),
                                  if (s(g['yeni']).isNotEmpty) s(g['yeni']),
                                ].join('  →  ')),
                              ]),
                          ],
                        ),
            ),
          ]),
        ),
      ),
    ]);
  }

  Widget _kucukDugme(IconData ikon, String ipucu, VoidCallback f) => IconButton(
        tooltip: ipucu,
        onPressed: f,
        icon: Icon(ikon, size: 16),
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      );
}
