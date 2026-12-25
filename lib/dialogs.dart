import 'package:flutter/material.dart';

import 'db.dart';
import 'models.dart';
import 'util.dart';
import 'widgets.dart';
import 'theme.dart';

String _hataMetni(Object e) {
  final m = e.toString();
  if (m.contains('UNIQUE')) return 'Bu kod/ad ile kayıt zaten var.';
  if (m.contains('FOREIGN KEY')) return 'Bu kayıt başka yerlerde kullanılıyor, silinemez.';
  return m;
}

Widget _hataYazisi(String? hata) => hata == null
    ? const SizedBox.shrink()
    : Padding(padding: const EdgeInsets.only(top: 8), child: Text(hata, style: const TextStyle(color: kRenkHata)));

/// Boşsa null; doluysa sayı olmalı (değilse [hatalar]a eklenir).
double? sayiAlani(TextEditingController c, String ad, List<String> hatalar) {
  final t = c.text.trim();
  if (t.isEmpty) return null;
  final v = sayiOku(t);
  if (v == null || v < 0) hatalar.add('$ad sayı olmalı');
  return v;
}

String _sayiMetni(double? v) => v == null ? '' : fmtK(v);

const efKaynaklari = ['Tedarikçi beyanı (gerçek veri)', 'AB varsayılan değer', 'Tahmini'];

// ------------------------------------------------------------------ basit
Future<String?> metinSor(BuildContext context, String baslik, String etiket, {String baslangic = ''}) {
  final c = TextEditingController(text: baslangic);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(baslik),
      content: SizedBox(
        width: 480,
        child: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(labelText: etiket),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Tamam')),
      ],
    ),
  );
}

Future<double?> miktarSor(BuildContext context, {required String baslik, required String birim, double? baslangic}) {
  return showDialog<double>(context: context, builder: (_) => _MiktarDialog(baslik: baslik, birim: birim, baslangic: baslangic));
}

class _MiktarDialog extends StatefulWidget {
  final String baslik;
  final String birim;
  final double? baslangic;
  const _MiktarDialog({required this.baslik, required this.birim, this.baslangic});
  @override
  State<_MiktarDialog> createState() => _MiktarDialogState();
}

class _MiktarDialogState extends State<_MiktarDialog> {
  late final _c = TextEditingController(text: widget.baslangic == null ? '' : fmtK(widget.baslangic));
  String? _hata;

  void _tamam() {
    final v = sayiOku(_c.text);
    if (v == null || v <= 0) {
      setState(() => _hata = 'Sıfırdan büyük bir sayı gir (ör. 12,5).');
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.baslik),
        content: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              controller: _c,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: '1 ürün için miktar',
                suffixText: widget.birim,
              ),
              onSubmitted: (_) => _tamam(),
            ),
            _hataYazisi(_hata),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          FilledButton(onPressed: _tamam, child: const Text('Tamam')),
        ],
      );
}

// ------------------------------------------------------------------ malzeme seçici
Future<Malzeme?> malzemeSec(BuildContext context) =>
    showDialog<Malzeme>(context: context, builder: (_) => const _MalzemeSecDialog());

class _MalzemeSecDialog extends StatefulWidget {
  const _MalzemeSecDialog();
  @override
  State<_MalzemeSecDialog> createState() => _MalzemeSecDialogState();
}

class _MalzemeSecDialogState extends State<_MalzemeSecDialog> {
  List<Malzeme> _hepsi = Db.i.malzemeListe();
  String _ara = '';
  String? _grup;

  List<Malzeme> get _liste {
    final parcalar = _ara.toLowerCase().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    return _hepsi.where((m) {
      if (_grup != null && m.grup != _grup) return false;
      final metin = '${m.ad} ${m.grup} ${m.form} ${m.olcu} ${m.cnKod ?? ''}'.toLowerCase();
      return parcalar.every(metin.contains);
    }).toList();
  }

  Future<void> _yeni() async {
    final y = await malzemeDuzenle(context, onerilenAd: _ara);
    if (!mounted) return;
    if (y != null) {
      Navigator.pop(context, y);
    } else {
      setState(() => _hepsi = Db.i.malzemeListe());
    }
  }

  @override
  Widget build(BuildContext context) {
    final gruplar = _hepsi.map((m) => m.grup).toSet().toList()..sort();
    final liste = _liste;
    return AlertDialog(
      title: const Text('Malzeme seç'),
      content: SizedBox(
        width: 680,
        height: 520,
        child: Column(children: [
          Row(children: [
            Expanded(
              child: TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search, size: 20),
                  hintText: 'Ara (ör. "sac 5", "st37 mil", "7606")',
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _ara = v),
                onSubmitted: (_) {
                  if (liste.length == 1) Navigator.pop(context, liste.first);
                },
              ),
            ),
            const SizedBox(width: 12),
            DropdownButton<String?>(
              value: _grup,
              hint: const Text('Tüm gruplar'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Tüm gruplar')),
                for (final g in gruplar) DropdownMenuItem<String?>(value: g, child: Text(g)),
              ],
              onChanged: (v) => setState(() => _grup = v),
            ),
          ]),
          const SizedBox(height: 8),
          Expanded(
            child: liste.isEmpty
                ? const Center(child: Text('Eşleşen malzeme yok. "Listede yok" ile yenisini ekleyebilirsin.'))
                : ListView.builder(
                    itemCount: liste.length,
                    itemBuilder: (_, i) {
                      final m = liste[i];
                      return ListTile(
                        dense: true,
                        title: Text(m.ad),
                        subtitle: Text('${m.grup} · ${m.birim} · CN ${m.cnKod == null ? 'yok' : cnFmt(m.cnKod)}'),
                        onTap: () => Navigator.pop(context, m),
                      );
                    },
                  ),
          ),
        ]),
      ),
      actions: [
        TextButton.icon(onPressed: _yeni, icon: const Icon(Icons.add), label: const Text('Listede yok: yeni malzeme')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
      ],
    );
  }
}

// ------------------------------------------------------------------ malzeme kartı
/// Malzeme kartı. Mevcut malzeme önce **görüntüleme** modunda açılır; "Düzenle" ile düzenlenir.
/// Yeni (m == null) ya da [kopya] ise doğrudan düzenleme modunda açılır.
/// Kaydedilen malzemeyi döndürür; silinir ya da kaydedilmeden kapatılırsa null.
Future<Malzeme?> malzemeDuzenle(BuildContext context, {Malzeme? m, String onerilenAd = '', bool kopya = false}) =>
    showDialog<Malzeme>(context: context, builder: (_) => _MalzemeDialog(m: m, onerilenAd: onerilenAd, kopya: kopya));

/// Malzemeyi siler. Reçetelerde kullanılıyorsa önce yerine başka malzeme seçtirir (miktarlar korunur).
/// Silindiyse true döner.
Future<bool> malzemeSilAkisi(BuildContext context, Malzeme m) async {
  final kullanim = Db.i.malzemeKullanimi(m.id!);
  final satis = Db.i.malzemeSatisSayisi(m.id!);
  if (kullanim.isEmpty && satis == 0) {
    if (!await onayla(context, '"${m.ad}" silinsin mi?')) return false;
    Db.i.malzemeSil(m.id!);
    return true;
  }
  if (!context.mounted) return false;
  final ornek = kullanim.take(8).map((r) => '• ${r['ad']} (${fmtK(d(r['miktar']))} ${m.birim})').join('\n');
  final devam = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('"${m.ad}" kullanılıyor'),
      content: SizedBox(
        width: 520,
        child: Text('${kullanim.isEmpty ? '' : '${kullanim.length} ürünün reçetesinde var:\n$ornek${kullanim.length > 8 ? '\n• …' : ''}\n'}'
            '${satis > 0 ? '$satis satış satırında doğrudan satılmış.\n' : ''}\n'
            'Silmek için bu reçetelerde yerine başka bir malzeme seç. Miktarlar korunur; '
            'üründe seçtiğin malzeme zaten varsa miktarlar toplanır. Değişiklikler ürünlerin geçmişine yazılır.'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yerine malzeme seç…')),
      ],
    ),
  );
  if (devam != true || !context.mounted) return false;
  final hedef = await malzemeSec(context);
  if (hedef == null || !context.mounted) return false;
  if (hedef.id == m.id) {
    bildir(context, 'Aynı malzemeyi seçtin; başka bir malzeme seç.');
    return false;
  }
  if (hedef.birim != m.birim) {
    bildir(context, 'Birimler farklı (${m.birim} / ${hedef.birim}); aynı birimde bir malzeme seç.');
    return false;
  }
  if (!await onayla(context, '${kullanim.length} reçetede ve $satis satış satırında "${m.ad}" yerine "${hedef.ad}" yazılacak ve "${m.ad}" silinecek.',
      evet: 'Değiştir ve sil')) {
    return false;
  }
  Db.i.malzemeDegistirVeSil(m.id!, hedef.id!);
  return true;
}

class _MalzemeDialog extends StatefulWidget {
  final Malzeme? m;
  final String onerilenAd;
  final bool kopya;
  const _MalzemeDialog({this.m, this.onerilenAd = '', this.kopya = false});
  @override
  State<_MalzemeDialog> createState() => _MalzemeDialogState();
}

class _MalzemeDialogState extends State<_MalzemeDialog> {
  Malzeme? _m; // kayıtlı malzeme; yeni ya da kopya ise null
  String? _kopyaKaynagi;
  late bool _duzenleme;
  final _ad = TextEditingController();
  final _grup = TextEditingController();
  final _form = TextEditingController();
  final _olcu = TextEditingController();
  final _ted = TextEditingController();
  final _mense = TextEditingController();
  final _not = TextEditingController();
  final _fire = TextEditingController();
  final _efD = TextEditingController();
  final _efI = TextEditingController();
  final _efKaynak = TextEditingController();
  String _birim = 'kg';
  int? _cnId;
  List<Cn> _cnler = Db.i.cnListe();
  String? _hata;

  @override
  void initState() {
    super.initState();
    final m = widget.m;
    if (m != null && widget.kopya) {
      _kopyaOlarakDoldur(m);
    } else {
      _doldur(m, ad: widget.onerilenAd);
      _m = m;
      _duzenleme = m == null;
    }
  }

  void _doldur(Malzeme? m, {String ad = ''}) {
    _ad.text = m?.ad ?? ad;
    _grup.text = m?.grup ?? '';
    _form.text = m?.form ?? '';
    _olcu.text = m?.olcu ?? '';
    _ted.text = m?.tedarikci ?? '';
    _mense.text = m?.mense ?? '';
    _not.text = m?.notu ?? '';
    _fire.text = _sayiMetni(m?.fire);
    _efD.text = _sayiMetni(m?.efD);
    _efI.text = _sayiMetni(m?.efI);
    _efKaynak.text = m?.efKaynak ?? '';
    _birim = m?.birim ?? 'kg';
    _cnId = m?.cnId;
  }

  /// Formu verilen malzemenin değerleriyle, yeni kayıt olarak doldurur (kaydedilene kadar veritabanına yazılmaz).
  void _kopyaOlarakDoldur(Malzeme m) {
    _doldur(m);
    _ad.text = '${m.ad} (kopya)';
    _kopyaKaynagi = m.ad;
    _m = null;
    _duzenleme = true;
    _hata = null;
  }

  /// Alan boş bırakılırsa kullanılacak CN değerini gösterir.
  String _cnYardim(bool dogrudan) {
    for (final c in _cnler) {
      if (c.id == _cnId) {
        final v = dogrudan ? c.efD : c.efI;
        return v == null ? 'Boşsa CN kodundaki değer (girilmemiş)' : 'Boşsa CN kodundaki değer: ${fmtK(v)}';
      }
    }
    return 'Boşsa CN kodundaki değer kullanılır';
  }

  String get _cnMetni {
    for (final c in _cnler) {
      if (c.id == _cnId) return '${cnFmt(c.kod)}   ${c.aciklama}';
    }
    return '— CN atanmadı —';
  }

  Future<void> _cnSec() async {
    final s = await cnSec(context, secili: _cnId);
    if (s == null) return;
    setState(() {
      _cnler = Db.i.cnListe();
      _cnId = s.id;
    });
  }

  Future<void> _yeniCn() async {
    final c = await cnDuzenle(context);
    if (c != null) {
      setState(() {
        _cnler = Db.i.cnListe();
        _cnId = c.id;
      });
    }
  }

  void _kaydet() {
    final ad = _ad.text.trim();
    if (ad.isEmpty) {
      setState(() => _hata = 'Malzeme adı boş olamaz.');
      return;
    }
    final hatalar = <String>[];
    final fire = sayiAlani(_fire, 'Fire', hatalar);
    final efD = sayiAlani(_efD, 'Doğrudan emisyon', hatalar);
    final efI = sayiAlani(_efI, 'Dolaylı emisyon', hatalar);
    if (hatalar.isNotEmpty) {
      setState(() => _hata = hatalar.join(', '));
      return;
    }
    final yeni = Malzeme(
      id: _m?.id,
      ad: ad,
      fire: fire,
      efD: efD,
      efI: efI,
      efKaynak: _efKaynak.text.trim(),
      grup: _grup.text.trim(),
      form: _form.text.trim(),
      olcu: _olcu.text.trim(),
      birim: _birim,
      cnId: _cnId,
      tedarikci: _ted.text.trim(),
      mense: _mense.text.trim(),
      notu: _not.text.trim(),
    );
    try {
      final id = Db.i.malzemeKaydet(yeni);
      Navigator.pop(context, Db.i.malzeme(id));
    } catch (e) {
      setState(() => _hata = _hataMetni(e));
    }
  }

  /// Düzenlemeyi bırakır: kayıtlı malzemede alanları eski haline getirip görüntülemeye döner, yenide pencereyi kapatır.
  void _vazgec() {
    final m = _m;
    if (m == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _doldur(m);
      _duzenleme = false;
      _hata = null;
    });
  }

  Future<void> _sil() async {
    if (await malzemeSilAkisi(context, _m!) && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    Widget yan(Widget a, Widget b) => Row(children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)]);
    const ara = SizedBox(height: 12);
    final m = _m;
    final cs = Theme.of(context).colorScheme;
    final gorunum = m != null && !_duzenleme;

    final String baslik;
    if (_kopyaKaynagi != null) {
      baslik = 'Yeni malzeme · "$_kopyaKaynagi" kopyası';
    } else if (m == null) {
      baslik = 'Yeni malzeme';
    } else {
      baslik = m.ad;
    }

    return AlertDialog(
      title: Row(children: [
        Expanded(child: Text(baslik, maxLines: 2, overflow: TextOverflow.ellipsis)),
        if (gorunum)
          const Etiket('Görüntüleme')
        else if (m != null)
          Etiket('Düzenleniyor', renk: kRenkUyari),
      ]),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: IgnorePointer(
            ignoring: gorunum,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 4),
              metinAlani(_ad, 'Malzeme adı *', yardim: gorunum ? null : 'ör. AL SAC 5mm, ST37 MİL ÇAP20'),
              ara,
              yan(
                SecenekliMetin(controller: _grup, etiket: 'Grup (malzeme cinsi)', secenekler: gorunum ? const [] : Db.i.malzemeGruplari()),
                SecenekliMetin(controller: _form, etiket: 'Form', secenekler: gorunum ? const [] : Db.i.malzemeFormlari()),
              ),
              ara,
              yan(
                metinAlani(_olcu, 'Ölçü', yardim: gorunum ? null : 'ör. 5 mm, Ø20, 40x40x2'),
                EtiketliSecim<String>(
                  etiket: 'Birim',
                  value: _birim,
                  items: const [
                    DropdownMenuItem(value: 'kg', child: Text('kg')),
                    DropdownMenuItem(value: 'adet', child: Text('adet')),
                  ],
                  onChanged: (v) => setState(() => _birim = v ?? 'kg'),
                ),
              ),
              ara,
              Row(children: [
                Expanded(child: SecimAlani(etiket: 'CN kodu', metin: _cnMetni, onTap: _cnSec)),
                if (!gorunum)
                  IconButton(tooltip: 'Yeni CN kodu tanımla', onPressed: _yeniCn, icon: const Icon(Icons.add_circle_outline)),
              ]),
              ara,
              yan(
                SecenekliMetin(controller: _ted, etiket: 'Tedarikçi', secenekler: gorunum ? const [] : Db.i.tedarikciler()),
                SecenekliMetin(controller: _mense, etiket: 'Menşe ülke', secenekler: gorunum ? const [] : Db.i.menseler()),
              ),
              const SizedBox(height: 18),
              Text('Fire ve emisyon', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 10),
              yan(
                metinAlani(_fire, 'Fire', sonEk: '%', yardim: gorunum ? null : 'Boşsa 0. Üründe fire girilirse o geçerli.'),
                SecenekliMetin(controller: _efKaynak, etiket: 'Emisyon değerinin kaynağı', secenekler: gorunum ? const [] : efKaynaklari),
              ),
              ara,
              yan(
                metinAlani(_efD, 'Doğrudan emisyon', sonEk: 'tCO₂e/t', yardim: _cnYardim(true)),
                metinAlani(_efI, 'Dolaylı emisyon', sonEk: 'tCO₂e/t', yardim: _cnYardim(false)),
              ),
              ara,
              metinAlani(_not, 'Not', satir: 3),
              if (m != null && m.kullanim > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    gorunum
                        ? '${m.kullanim} ürün reçetesinde kullanılıyor.'
                        : '${m.kullanim} ürün reçetesinde kullanılıyor; değişiklik hepsine yansır.',
                    style: TextStyle(color: cs.primary),
                  ),
                ),
              _hataYazisi(_hata),
            ]),
          ),
        ),
      ),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        // Sol: kayıt işlemleri (yalnız görüntülemede)
        Row(mainAxisSize: MainAxisSize.min, children: [
          if (gorunum) ...[
            TextButton.icon(
              onPressed: _sil,
              icon: const Icon(Icons.delete_outline, size: 18, color: kRenkHata),
              label: const Text('Sil', style: TextStyle(color: kRenkHata)),
            ),
            TextButton.icon(
              onPressed: () => setState(() => _kopyaOlarakDoldur(m!)),
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Kopyala'),
            ),
          ],
        ]),
        // Sağ: kapat / düzenle / kaydet
        Row(mainAxisSize: MainAxisSize.min, children: [
          if (gorunum) ...[
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat')),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: () => setState(() => _duzenleme = true),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Düzenle'),
            ),
          ] else ...[
            TextButton(onPressed: _vazgec, child: const Text('Vazgeç')),
            const SizedBox(width: 8),
            FilledButton.icon(onPressed: _kaydet, icon: const Icon(Icons.check, size: 18), label: const Text('Kaydet')),
          ],
        ]),
      ],
    );
  }
}

// ------------------------------------------------------------------ CN kartı
Future<Cn?> cnDuzenle(BuildContext context, {Cn? c}) => showDialog<Cn>(context: context, builder: (_) => _CnDialog(c: c));

class _CnDialog extends StatefulWidget {
  final Cn? c;
  const _CnDialog({this.c});
  @override
  State<_CnDialog> createState() => _CnDialogState();
}

class _CnDialogState extends State<_CnDialog> {
  late final c = widget.c;
  late final _kod = TextEditingController(text: c == null ? '' : cnFmt(c!.kod));
  late final _acik = TextEditingController(text: c?.aciklama ?? '');
  late final _not = TextEditingController(text: c?.notu ?? '');
  late bool _kapsam = c?.kapsam ?? true;
  late bool _onay = c?.onay ?? false;
  late final _efD = TextEditingController(text: _sayiMetni(c?.efD));
  late final _efI = TextEditingController(text: _sayiMetni(c?.efI));
  late final _efKaynak = TextEditingController(text: c?.efKaynak ?? '');
  String? _hata;

  void _kaydet() {
    final kod = cnNormal(_kod.text);
    if (kod.length != 8) {
      setState(() => _hata = 'CN kodu 8 haneli olmalı (ör. 7606 12 93).');
      return;
    }
    final hatalar = <String>[];
    final efD = sayiAlani(_efD, 'Doğrudan emisyon', hatalar);
    final efI = sayiAlani(_efI, 'Dolaylı emisyon', hatalar);
    if (hatalar.isNotEmpty) {
      setState(() => _hata = hatalar.join(', '));
      return;
    }
    final yeni = Cn(
      id: c?.id,
      kod: kod,
      aciklama: _acik.text.trim(),
      kapsam: _kapsam,
      onay: _onay,
      notu: _not.text.trim(),
      efD: efD,
      efI: efI,
      efKaynak: _efKaynak.text.trim(),
    );
    try {
      yeni.id = Db.i.cnKaydet(yeni);
      Navigator.pop(context, yeni);
    } catch (e) {
      setState(() => _hata = _hataMetni(e));
    }
  }

  Future<void> _sil() async {
    final ek = c!.kullanim > 0 ? '\n${c!.kullanim} malzemenin CN bağlantısı kaldırılacak.' : '';
    if (!await onayla(context, '${cnFmt(c!.kod)} silinsin mi?$ek')) return;
    Db.i.cnSil(c!.id!);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(c?.id == null ? 'Yeni CN kodu' : 'CN ${cnFmt(c!.kod)}'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 4),
            metinAlani(_kod, 'CN kodu (8 hane) *', yardim: 'Boşluklu ya da boşluksuz yazabilirsin'),
            const SizedBox(height: 12),
            metinAlani(_acik, 'Açıklama', satir: 2),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('CBAM kapsamında'),
              value: _kapsam,
              onChanged: (v) => setState(() => _kapsam = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Kontrol ettim / onaylı'),
              value: _onay,
              onChanged: (v) => setState(() => _onay = v),
            ),
            const SizedBox(height: 8),
            Text('Varsayılan emisyon değeri (bu CN kodundaki tüm malzemeler için)', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: metinAlani(_efD, 'Doğrudan', sonEk: 'tCO₂e/t')),
              const SizedBox(width: 12),
              Expanded(child: metinAlani(_efI, 'Dolaylı', sonEk: 'tCO₂e/t')),
            ]),
            const SizedBox(height: 12),
            SecenekliMetin(controller: _efKaynak, etiket: 'Kaynak', secenekler: efKaynaklari),
            const SizedBox(height: 12),
            metinAlani(_not, 'Not', satir: 2),
            _hataYazisi(_hata),
          ])),
        ),
        actions: [
          if (c?.id != null) TextButton(onPressed: _sil, child: const Text('Sil', style: TextStyle(color: kRenkHata))),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          FilledButton(onPressed: _kaydet, child: const Text('Kaydet')),
        ],
      );
}

// ------------------------------------------------------------------ müşteri kartı
Future<Musteri?> musteriDuzenle(BuildContext context, {Musteri? m, String onerilenAd = ''}) =>
    showDialog<Musteri>(context: context, builder: (_) => _MusteriDialog(m: m, onerilenAd: onerilenAd));

class _MusteriDialog extends StatefulWidget {
  final Musteri? m;
  final String onerilenAd;
  const _MusteriDialog({this.m, this.onerilenAd = ''});
  @override
  State<_MusteriDialog> createState() => _MusteriDialogState();
}

class _MusteriDialogState extends State<_MusteriDialog> {
  late final m = widget.m;
  late final _ad = TextEditingController(text: m?.ad ?? widget.onerilenAd);
  late final _ulke = TextEditingController(text: m?.ulke ?? '');
  late final _eori = TextEditingController(text: m?.eori ?? '');
  late final _grup = TextEditingController(text: m?.grupAd ?? '');
  String? _hata;

  void _kaydet() {
    final ad = _ad.text.trim();
    if (ad.isEmpty) {
      setState(() => _hata = 'Firma adı boş olamaz.');
      return;
    }
    final yeni = Musteri(id: m?.id, ad: ad, ulke: _ulke.text.trim(), eori: _eori.text.trim(), grupAd: _grup.text.trim());
    try {
      yeni.id = Db.i.musteriKaydet(yeni);
      Navigator.pop(context, yeni);
    } catch (e) {
      setState(() => _hata = _hataMetni(e));
    }
  }

  Future<void> _sil() async {
    if (!await onayla(context, '"${m!.ad}" silinsin mi?')) return;
    try {
      Db.i.musteriSil(m!.id!);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _hata = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(m == null ? 'Yeni firma' : m!.ad),
        content: SizedBox(
          width: 500,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 4),
            metinAlani(_ad, 'Firma adı (fatura kesilen) *'),
            const SizedBox(height: 12),
            SecenekliMetin(controller: _grup, etiket: 'Grup (ana müşteri)', secenekler: Db.i.grupAdlari()),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Text('Aynı müşterinin birden fazla firması varsa hepsine aynı grubu yaz. Boş bırakılırsa firma adı grup olur. '
                  'Özel ürünler gruba aittir; gruptaki her firmaya satılabilir.',
                  style: Theme.of(context).textTheme.bodySmall),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: metinAlani(_ulke, 'Ülke')),
              const SizedBox(width: 12),
              Expanded(child: metinAlani(_eori, 'EORI no (ithalatçı)')),
            ]),
            _hataYazisi(_hata),
          ]),
        ),
        actions: [
          if (m != null) TextButton(onPressed: _sil, child: const Text('Sil', style: TextStyle(color: kRenkHata))),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          FilledButton(onPressed: _kaydet, child: const Text('Kaydet')),
        ],
      );
}

// ------------------------------------------------------------------ müşteri seçici (aramalı)
/// Seçim sonucu. Dialog kapatılırsa null döner; "müşteri yok" seçilirse id == null olur.
class MusteriSecimi {
  final int? id;
  const MusteriSecimi(this.id);
}

/// Firma seçici. [filtre] true ise "Tüm firmalar" (null) ve "Firması belirtilmemiş" (-1) seçenekleri çıkar.
/// [bosSecenek] false ise "Firma yok" seçeneği gösterilmez. [oncelikliGrup] verilirse o grubun firmaları üstte,
/// diğerleri uyarı işaretiyle altta listelenir (özel ürün satışı).
Future<MusteriSecimi?> musteriSec(BuildContext context,
        {int? secili, bool filtre = false, bool bosSecenek = true, int? oncelikliGrup}) =>
    showDialog<MusteriSecimi>(
        context: context,
        builder: (_) => _MusteriSecDialog(secili: secili, filtre: filtre, bosSecenek: bosSecenek, oncelikliGrup: oncelikliGrup));

class _MusteriSecDialog extends StatefulWidget {
  final int? secili;
  final bool filtre;
  final bool bosSecenek;
  final int? oncelikliGrup;
  const _MusteriSecDialog({this.secili, this.filtre = false, this.bosSecenek = true, this.oncelikliGrup});
  @override
  State<_MusteriSecDialog> createState() => _MusteriSecDialogState();
}

class _MusteriSecDialogState extends State<_MusteriSecDialog> {
  List<Musteri> _hepsi = Db.i.musteriListe();
  String _ara = '';

  List<Musteri> get _liste {
    final parcalar = _ara.toLowerCase().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    final l = _hepsi.where((m) => parcalar.every('${m.ad} ${m.ulke} ${m.grupAd}'.toLowerCase().contains)).toList();
    final g = widget.oncelikliGrup;
    if (g != null) l.sort((a, b) => (a.grupId == g ? 0 : 1).compareTo(b.grupId == g ? 0 : 1));
    return l;
  }

  Future<void> _yeni() async {
    final m = await musteriDuzenle(context, onerilenAd: _ara.trim());
    if (!mounted) return;
    if (m != null) {
      Navigator.pop(context, MusteriSecimi(m.id));
    } else {
      setState(() => _hepsi = Db.i.musteriListe());
    }
  }

  @override
  Widget build(BuildContext context) {
    final liste = _liste;
    final cs = Theme.of(context).colorScheme;
    final ozel = <(int?, String, IconData)>[
      if (widget.filtre) ...[
        (null, 'Tüm firmalar', Icons.select_all),
        (-1, 'Firması belirtilmemiş satışlar', Icons.person_off_outlined),
      ] else if (widget.bosSecenek)
        (null, 'Firma yok', Icons.person_off_outlined),
    ];
    final g = widget.oncelikliGrup;
    return AlertDialog(
      title: const Text('Firma seç'),
      content: SizedBox(
        width: 520,
        height: 460,
        child: Column(children: [
          TextField(
            autofocus: true,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 18), hintText: 'Firma, grup veya ülke'),
            onChanged: (v) => setState(() => _ara = v),
            onSubmitted: (_) {
              if (liste.length == 1) Navigator.pop(context, MusteriSecimi(liste.first.id));
            },
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(children: [
              if (_ara.trim().isEmpty)
                for (final o in ozel)
                  ListTile(
                    leading: Icon(o.$3, size: 18, color: cs.onSurfaceVariant),
                    title: Text(o.$2, style: TextStyle(color: cs.onSurfaceVariant)),
                    selected: widget.secili == o.$1,
                    onTap: () => Navigator.pop(context, MusteriSecimi(o.$1)),
                  ),
              for (final m in liste)
                ListTile(
                  leading: g != null && m.grupId != g
                      ? const Tooltip(message: 'Ürünün sahibi olan grupta değil', child: Icon(Icons.warning_amber_rounded, size: 18, color: kRenkUyari))
                      : const Icon(Icons.business_outlined, size: 18),
                  title: Text(m.ad),
                  subtitle: Text([
                    if (m.grupAd.isNotEmpty && m.grupAd != m.ad) 'Grup: ${m.grupAd}',
                    if (m.ulke.isNotEmpty) m.ulke,
                    '${m.urunSayisi} ürün satıldı',
                  ].join(' · ')),
                  selected: widget.secili == m.id,
                  onTap: () => Navigator.pop(context, MusteriSecimi(m.id)),
                ),
              if (liste.isEmpty)
                const Padding(padding: EdgeInsets.all(16), child: Text('Eşleşen firma yok. "Yeni firma" ile ekleyebilirsin.')),
            ]),
          ),
        ]),
      ),
      actions: [
        TextButton.icon(onPressed: _yeni, icon: const Icon(Icons.add, size: 18), label: const Text('Yeni firma')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
      ],
    );
  }
}

// ------------------------------------------------------------------ kaplama kartı
/// Yeni (k == null) veya mevcut yüzey işlem/kaplama kaydı. Kaydedilirse ya da silinirse true döner.
Future<bool> kaplamaDuzenle(BuildContext context, {required int urunId, Kaplama? k}) async =>
    await showDialog<bool>(context: context, builder: (_) => _KaplamaDialog(urunId: urunId, k: k)) ?? false;

class _KaplamaDialog extends StatefulWidget {
  final int urunId;
  final Kaplama? k;
  const _KaplamaDialog({required this.urunId, this.k});
  @override
  State<_KaplamaDialog> createState() => _KaplamaDialogState();
}

class _KaplamaDialogState extends State<_KaplamaDialog> {
  late final k = widget.k;
  late final _tur = TextEditingController(text: k?.tur ?? '');
  late final _malzeme = TextEditingController(text: k?.malzeme ?? '');
  late final _kg = TextEditingController(text: k?.miktarKg == null ? '' : fmtK(k!.miktarKg));
  late final _m2 = TextEditingController(text: k?.alanM2 == null ? '' : fmtK(k!.alanM2));
  late final _kalinlik = TextEditingController(text: k?.kalinlik ?? '');
  late final _renk = TextEditingController(text: k?.renk ?? '');
  late final _uygulayan = TextEditingController(text: k?.uygulayan ?? '');
  late final _not = TextEditingController(text: k?.notu ?? '');
  String? _hata;

  void _kaydet() {
    final tur = _tur.text.trim();
    if (tur.isEmpty) {
      setState(() => _hata = 'İşlem türünü seç ya da yaz (ör. Toz boya).');
      return;
    }
    final hatalar = <String>[];
    final kg = sayiAlani(_kg, 'Miktar', hatalar);
    final m2 = sayiAlani(_m2, 'Yüzey alanı', hatalar);
    if (hatalar.isNotEmpty) {
      setState(() => _hata = hatalar.join(', '));
      return;
    }
    Db.i.kaplamaKaydet(Kaplama(
      id: k?.id,
      urunId: widget.urunId,
      tur: tur,
      malzeme: _malzeme.text.trim(),
      miktarKg: kg,
      alanM2: m2,
      kalinlik: _kalinlik.text.trim(),
      renk: _renk.text.trim(),
      uygulayan: _uygulayan.text.trim(),
      notu: _not.text.trim(),
    ));
    Navigator.pop(context, true);
  }

  Future<void> _sil() async {
    if (!await onayla(context, '"${k!.tur}" kaydı silinsin mi?')) return;
    Db.i.kaplamaSil(k!.id!);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    Widget yan(Widget a, Widget b) => Row(children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)]);
    const ara = SizedBox(height: 12);
    return AlertDialog(
      title: Text(k == null ? 'Yüzey işlem / kaplama ekle' : 'Yüzey işlem / kaplama'),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 4),
            yan(
              SecenekliMetin(controller: _tur, etiket: 'İşlem türü *', secenekler: Db.i.kaplamaTurleri()),
              SecenekliMetin(controller: _malzeme, etiket: 'Kaplama malzemesi', secenekler: Db.i.kaplamaMalzemeleri()),
            ),
            ara,
            yan(
              metinAlani(_kg, 'Tüketilen miktar (1 ürün)', sonEk: 'kg', yardim: 'Çinko, toz boya vb. kg'),
              metinAlani(_m2, 'Kaplanan yüzey (1 ürün)', sonEk: 'm²', yardim: 'Fason fiyatı m² ise'),
            ),
            ara,
            yan(
              metinAlani(_kalinlik, 'Kalınlık', yardim: 'ör. 70 µm'),
              SecenekliMetin(controller: _renk, etiket: 'Renk / RAL', secenekler: Db.i.renkler()),
            ),
            ara,
            SecenekliMetin(controller: _uygulayan, etiket: 'Uygulayan (kendi tesis / fason firma)', secenekler: Db.i.uygulayanlar()),
            ara,
            metinAlani(_not, 'Not', satir: 2),
            _hataYazisi(_hata),
          ]),
        ),
      ),
      actions: [
        if (k != null) TextButton(onPressed: _sil, child: const Text('Sil', style: TextStyle(color: kRenkHata))),
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: _kaydet, child: const Text('Kaydet')),
      ],
    );
  }
}

// ------------------------------------------------------------------ CN seçici (aramalı)
/// Seçim sonucu. Dialog kapatılırsa null döner; "CN atanmadı" seçilirse id == null olur.
class CnSecimi {
  final int? id;
  const CnSecimi(this.id);
}

Future<CnSecimi?> cnSec(BuildContext context, {int? secili}) =>
    showDialog<CnSecimi>(context: context, builder: (_) => _CnSecDialog(secili: secili));

class _CnSecDialog extends StatefulWidget {
  final int? secili;
  const _CnSecDialog({this.secili});
  @override
  State<_CnSecDialog> createState() => _CnSecDialogState();
}

class _CnSecDialogState extends State<_CnSecDialog> {
  List<Cn> _hepsi = Db.i.cnListe();
  String _ara = '';

  /// Rakamlar koda (boşluksuz), kelimeler açıklamaya bakar. "7606 sac" ikisini birlikte arar.
  List<Cn> get _liste {
    final parcalar = _ara.toLowerCase().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    return _hepsi.where((c) {
      final metin = '${c.kod} ${c.aciklama} ${c.efKaynak}'.toLowerCase();
      return parcalar.every((p) => RegExp(r'^\d+$').hasMatch(p) ? c.kod.contains(p) || metin.contains(p) : metin.contains(p));
    }).toList();
  }

  Future<void> _yeni() async {
    final rakam = cnNormal(_ara);
    final c = await cnDuzenle(context, c: rakam.length == 8 ? Cn(kod: rakam) : null);
    if (!mounted) return;
    if (c != null) {
      Navigator.pop(context, CnSecimi(c.id));
    } else {
      setState(() => _hepsi = Db.i.cnListe());
    }
  }

  @override
  Widget build(BuildContext context) {
    // Arama kutusuna boşluklu kod yazılırsa ("7606 12") rakamları birleştirerek de dene.
    var liste = _liste;
    final rakam = cnNormal(_ara);
    if (liste.isEmpty && rakam.length >= 2 && rakam.length == _ara.replaceAll(' ', '').length) {
      liste = _hepsi.where((c) => c.kod.startsWith(rakam)).toList();
    }
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('CN kodu seç'),
      content: SizedBox(
        width: 640,
        height: 500,
        child: Column(children: [
          TextField(
            autofocus: true,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 18), hintText: 'Kod ya da açıklama (ör. 7606, 7208 53, sac, boru)'),
            onChanged: (v) => setState(() => _ara = v),
            onSubmitted: (_) {
              if (liste.length == 1) Navigator.pop(context, CnSecimi(liste.first.id));
            },
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(children: [
              if (_ara.trim().isEmpty)
                ListTile(
                  leading: Icon(Icons.block, size: 18, color: cs.onSurfaceVariant),
                  title: Text('CN atanmadı', style: TextStyle(color: cs.onSurfaceVariant)),
                  selected: widget.secili == null,
                  onTap: () => Navigator.pop(context, const CnSecimi(null)),
                ),
              for (final c in liste)
                ListTile(
                  leading: Icon(c.onay ? Icons.verified : Icons.help_outline, size: 18, color: c.onay ? kRenkBasari : kRenkUyari),
                  title: Text(cnFmt(c.kod), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text([
                    c.aciklama,
                    if (!c.kapsam) 'CBAM dışı',
                    if (c.efD != null) 'doğrudan ${fmtK(c.efD)} tCO₂e/t',
                    '${c.kullanim} malzeme',
                  ].join(' · ')),
                  selected: widget.secili == c.id,
                  onTap: () => Navigator.pop(context, CnSecimi(c.id)),
                ),
              if (liste.isEmpty)
                const Padding(padding: EdgeInsets.all(16), child: Text('Eşleşen kod yok. "Yeni CN kodu" ile ekleyebilirsin.')),
            ]),
          ),
        ]),
      ),
      actions: [
        TextButton.icon(onPressed: _yeni, icon: const Icon(Icons.add, size: 18), label: const Text('Yeni CN kodu')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
      ],
    );
  }
}

// ------------------------------------------------------------------ grup seçici
/// Seçim sonucu. Dialog kapatılırsa null döner.
class GrupSecimi {
  final int? id;
  const GrupSecimi(this.id);
}

/// [filtre] true: "Tüm ürünler" (null) ve "OEM ürünler" (-1) seçenekleri de çıkar (Ürünler ekranı filtresi).
Future<GrupSecimi?> grupSec(BuildContext context, {int? secili, bool filtre = false}) =>
    showDialog<GrupSecimi>(context: context, builder: (_) => _GrupSecDialog(secili: secili, filtre: filtre));

class _GrupSecDialog extends StatefulWidget {
  final int? secili;
  final bool filtre;
  const _GrupSecDialog({this.secili, this.filtre = false});
  @override
  State<_GrupSecDialog> createState() => _GrupSecDialogState();
}

class _GrupSecDialogState extends State<_GrupSecDialog> {
  final _hepsi = Db.i.grupListe();
  final _firmalar = Db.i.musteriListe();
  String _ara = '';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final parcalar = _ara.toLowerCase().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    String firmaMetni(Grup g) => _firmalar.where((m) => m.grupId == g.id).map((m) => m.ad).join(', ');
    final liste = _hepsi.where((g) => parcalar.every('${g.ad} ${firmaMetni(g)}'.toLowerCase().contains)).toList();
    return AlertDialog(
      title: Text(widget.filtre ? 'Ürünleri filtrele' : 'Sahip grubu seç'),
      content: SizedBox(
        width: 520,
        height: 460,
        child: Column(children: [
          TextField(
            autofocus: true,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 18), hintText: 'Grup ya da firma adı'),
            onChanged: (v) => setState(() => _ara = v),
            onSubmitted: (_) {
              if (liste.length == 1) Navigator.pop(context, GrupSecimi(liste.first.id));
            },
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(children: [
              if (widget.filtre && _ara.trim().isEmpty) ...[
                ListTile(
                  leading: Icon(Icons.select_all, size: 18, color: cs.onSurfaceVariant),
                  title: const Text('Tüm ürünler'),
                  selected: widget.secili == null,
                  onTap: () => Navigator.pop(context, const GrupSecimi(null)),
                ),
                ListTile(
                  leading: Icon(Icons.public, size: 18, color: cs.onSurfaceVariant),
                  title: const Text('OEM ürünler (herkese satılan)'),
                  selected: widget.secili == -1,
                  onTap: () => Navigator.pop(context, const GrupSecimi(-1)),
                ),
              ],
              for (final g in liste)
                ListTile(
                  leading: const Icon(Icons.groups_outlined, size: 18),
                  title: Text(g.ad),
                  subtitle: Text([
                    '${g.firmaSayisi} firma${g.firmaSayisi > 0 ? ': ${firmaMetni(g)}' : ''}',
                    '${g.ozelUrun} özel ürün',
                  ].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis),
                  selected: widget.secili == g.id,
                  onTap: () => Navigator.pop(context, GrupSecimi(g.id)),
                ),
              if (liste.isEmpty)
                const Padding(padding: EdgeInsets.all(16), child: Text('Eşleşen grup yok. Grup, Müşteriler ekranında firma kartından açılır.')),
            ]),
          ),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç'))],
    );
  }
}

// ------------------------------------------------------------------ ürün seçici
/// Aramalı ürün seçici. [grupId] verilirse o grubun özel ürünleri ve OEM ürünler üstte gelir.
Future<Urun?> urunSec(BuildContext context, {int? grupId}) =>
    showDialog<Urun>(context: context, builder: (_) => _UrunSecDialog(grupId: grupId));

class _UrunSecDialog extends StatefulWidget {
  final int? grupId;
  const _UrunSecDialog({this.grupId});
  @override
  State<_UrunSecDialog> createState() => _UrunSecDialogState();
}

class _UrunSecDialogState extends State<_UrunSecDialog> {
  final _hepsi = Db.i.urunListe();
  String _ara = '';
  late bool _sadeceUygun = widget.grupId != null;

  bool _uygun(Urun u) => !u.ozel || u.sahipGrupId == widget.grupId;

  @override
  Widget build(BuildContext context) {
    final parcalar = _ara.toLowerCase().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    var liste = _hepsi.where((u) => parcalar.every('${u.ad} ${u.tipEtiketi} ${u.gtip}'.toLowerCase().contains)).toList();
    if (widget.grupId != null) {
      if (_sadeceUygun) liste = liste.where(_uygun).toList();
      liste.sort((a, b) => (a.ozel && a.sahipGrupId == widget.grupId ? 0 : 1).compareTo(b.ozel && b.sahipGrupId == widget.grupId ? 0 : 1));
    }
    return AlertDialog(
      title: const Text('Ürün seç'),
      content: SizedBox(
        width: 680,
        height: 520,
        child: Column(children: [
          Row(children: [
            Expanded(
              child: TextField(
                autofocus: true,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 18), hintText: 'Ürün adı, kodu ya da GTİP'),
                onChanged: (v) => setState(() => _ara = v),
                onSubmitted: (_) {
                  if (liste.length == 1) Navigator.pop(context, liste.first);
                },
              ),
            ),
            if (widget.grupId != null) ...[
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('Sadece bu firmaya uygun'),
                selected: _sadeceUygun,
                onSelected: (v) => setState(() => _sadeceUygun = v),
              ),
            ],
          ]),
          const SizedBox(height: 8),
          Expanded(
            child: liste.isEmpty
                ? const Center(child: Text('Eşleşen ürün yok.'))
                : ListView.builder(
                    itemCount: liste.length,
                    itemBuilder: (_, i) {
                      final u = liste[i];
                      final uyari = widget.grupId != null && !_uygun(u);
                      return ListTile(
                        leading: Icon(u.ozel ? Icons.lock_outline : Icons.public, size: 18, color: uyari ? kRenkUyari : null),
                        title: Text(u.ad, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text([u.tipEtiketi, if (u.brut != null) '${fmtK(u.brut)} kg'].join(' · ')),
                        onTap: () => Navigator.pop(context, u),
                      );
                    },
                  ),
          ),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç'))],
    );
  }
}

// ------------------------------------------------------------------ satış (fatura satırı) kartı
/// Yeni (v == null) ya da mevcut satış satırı. [urun] / [malzeme] / [musteriId] verilirse yeni satır onlarla başlar.
/// Kaydedilirse ya da silinirse true döner.
Future<bool> sevkiyatDuzenle(BuildContext context, {Sevkiyat? v, Urun? urun, Malzeme? malzeme, int? musteriId}) async =>
    await showDialog<bool>(context: context, builder: (_) => _SevkiyatDialog(v: v, urun: urun, malzeme: malzeme, musteriId: musteriId)) ??
    false;

/// Bir sonraki yeni satır için hatırlanan son tarih / fatura / firma (aynı faturanın satırlarını hızlı girmek için).
String? _sonTarih;
String _sonFatura = '';
int? _sonFirma;
bool _sonMalzemeModu = false;

class _SevkiyatDialog extends StatefulWidget {
  final Sevkiyat? v;
  final Urun? urun;
  final Malzeme? malzeme;
  final int? musteriId;
  const _SevkiyatDialog({this.v, this.urun, this.malzeme, this.musteriId});
  @override
  State<_SevkiyatDialog> createState() => _SevkiyatDialogState();
}

class _SevkiyatDialogState extends State<_SevkiyatDialog> {
  late final _tarih = TextEditingController();
  late final _fatura = TextEditingController();
  late final _adet = TextEditingController();
  late final _not = TextEditingController();
  int? _id;
  int? _musteriId;
  Urun? _urun;
  Malzeme? _malzeme;
  bool _malzemeModu = false; // false: ürün satışı (adet), true: malzeme satışı (kg vb.)
  bool _islenmis = false;
  List<Musteri> _firmalar = Db.i.musteriListe();
  String? _hata;
  int _eklenen = 0;

  @override
  void initState() {
    super.initState();
    final v = widget.v;
    if (v != null) {
      _id = v.id;
      _tarih.text = tarihGoster(v.tarih);
      _fatura.text = v.fatura;
      _adet.text = fmtK(v.adet);
      _not.text = v.notu;
      _musteriId = v.musteriId;
      _malzemeModu = v.malzemeSatisi;
      _islenmis = v.islenmis;
      if (v.malzemeId != null) _malzeme = Db.i.malzeme(v.malzemeId!);
      if (v.urunId != null) _urun = Db.i.urun(v.urunId!);
    } else {
      _tarih.text = tarihGoster(_sonTarih ?? tarihIso(DateTime.now()));
      _fatura.text = _sonFatura;
      _urun = widget.urun;
      _malzeme = widget.malzeme;
      _malzemeModu = widget.malzeme != null || (widget.urun == null && _sonMalzemeModu);
      _musteriId = widget.musteriId ?? _sonFirma;
      _otomatikFirma();
    }
  }

  Musteri? get _firma => _firmalar.where((m) => m.id == _musteriId).firstOrNull;

  /// Özel ürünün sahibi grubun tek firması varsa onu seçer.
  void _otomatikFirma() {
    final u = _urun;
    if (u == null || !u.ozel || u.sahipGrupId == null) return;
    if (_firma?.grupId == u.sahipGrupId) return;
    final gruptakiler = _firmalar.where((m) => m.grupId == u.sahipGrupId).toList();
    if (gruptakiler.length == 1) _musteriId = gruptakiler.first.id;
  }

  bool get _yanlisFirma {
    if (_malzemeModu) return false;
    final u = _urun;
    final f = _firma;
    return u != null && u.ozel && u.sahipGrupId != null && f != null && f.grupId != u.sahipGrupId;
  }

  Future<void> _tarihSec() async {
    final simdiki = tarihDt(tarihOku(_tarih.text) ?? '') ?? DateTime.now();
    final t = await showDatePicker(context: context, initialDate: simdiki, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (t != null) setState(() => _tarih.text = tarihGoster(tarihIso(t)));
  }

  Future<void> _firmaSec() async {
    final s = await musteriSec(context, secili: _musteriId, bosSecenek: false, oncelikliGrup: _urun?.ozel == true ? _urun?.sahipGrupId : null);
    if (s == null) return;
    setState(() {
      _firmalar = Db.i.musteriListe();
      _musteriId = s.id;
    });
  }

  Future<void> _urunSec() async {
    final u = await urunSec(context, grupId: _firma?.grupId);
    if (u == null) return;
    setState(() {
      _urun = u;
      _otomatikFirma();
    });
  }

  Future<void> _malzemeSec() async {
    final m = await malzemeSec(context);
    if (m == null) return;
    setState(() => _malzeme = m);
  }

  /// [yeniSatir] true ise kaydedip aynı tarih / fatura / firma ile yeni satıra geçer.
  Future<void> _kaydet({bool yeniSatir = false}) async {
    final tarih = tarihOku(_tarih.text);
    final adet = sayiOku(_adet.text);
    final hatalar = <String>[
      if (tarih == null) 'tarih (gg.aa.yyyy)',
      if (_musteriId == null) 'firma',
      if (!_malzemeModu && _urun == null) 'ürün',
      if (_malzemeModu && _malzeme == null) 'malzeme',
      if (adet == null || adet <= 0) _malzemeModu ? 'miktar' : 'adet',
    ];
    if (hatalar.isNotEmpty) {
      setState(() => _hata = 'Eksik ya da hatalı: ${hatalar.join(', ')}');
      return;
    }
    if (_yanlisFirma &&
        !await onayla(context, '"${_urun!.ad}" ${_urun!.sahipAd ?? ''} grubunun özel ürünü, ama ${_firma!.ad} bu grupta değil.\n\nYine de kaydedilsin mi?',
            evet: 'Yine de kaydet')) {
      return;
    }
    Db.i.sevkiyatKaydet(Sevkiyat(
      id: _id,
      tarih: tarih!,
      musteriId: _musteriId,
      urunId: _malzemeModu ? null : _urun!.id,
      malzemeId: _malzemeModu ? _malzeme!.id : null,
      islenmis: _malzemeModu && _islenmis,
      adet: adet!,
      fatura: _fatura.text.trim(),
      notu: _not.text.trim(),
    ));
    _sonTarih = tarih;
    _sonFatura = _fatura.text.trim();
    _sonFirma = _musteriId;
    _sonMalzemeModu = _malzemeModu;
    if (!mounted) return;
    if (yeniSatir) {
      setState(() {
        _id = null;
        _urun = null;
        _malzeme = null;
        _adet.clear();
        _not.clear();
        _hata = null;
        _eklenen++;
      });
    } else {
      Navigator.pop(context, true);
    }
  }

  Future<void> _sil() async {
    if (!await onayla(context, 'Bu satış satırı silinsin mi?')) return;
    Db.i.sevkiyatSil(_id!);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final u = _urun;
    return AlertDialog(
      title: Text(_id == null ? 'Yeni satış satırı' : 'Satış satırı'),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 4),
            Row(children: [
              SizedBox(
                width: 190,
                child: TextField(
                  controller: _tarih,
                  decoration: InputDecoration(
                    labelText: 'Tarih *',
                    hintText: 'gg.aa.yyyy',
                    suffixIcon: IconButton(tooltip: 'Takvim', onPressed: _tarihSec, icon: const Icon(Icons.calendar_month_outlined, size: 18)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: SecenekliMetin(controller: _fatura, etiket: 'Fatura no (son haneler)', secenekler: Db.i.faturalar())),
            ]),
            const SizedBox(height: 12),
            SecimAlani(etiket: 'Firma *', metin: _firma == null ? 'Firma seç' : '${_firma!.ad}${_firma!.grupAd != _firma!.ad ? '  ·  ${_firma!.grupAd}' : ''}', onTap: _firmaSec),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Ürün (adet)'), icon: Icon(Icons.inventory_2_outlined, size: 16)),
                ButtonSegment(value: true, label: Text('Malzeme (kg)'), icon: Icon(Icons.category_outlined, size: 16)),
              ],
              selected: {_malzemeModu},
              onSelectionChanged: (s) => setState(() => _malzemeModu = s.first),
            ),
            const SizedBox(height: 12),
            if (!_malzemeModu)
              SecimAlani(etiket: 'Ürün *', metin: u == null ? 'Ürün seç' : '${u.ad}  ·  ${u.tipEtiketi}', onTap: _urunSec)
            else ...[
              SecimAlani(
                etiket: 'Malzeme *',
                metin: _malzeme == null ? 'Malzeme seç' : '${_malzeme!.ad}  ·  ${_malzeme!.birim}  ·  CN ${_malzeme!.cnKod == null ? 'yok' : cnFmt(_malzeme!.cnKod)}',
                onTap: _malzemeSec,
              ),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: _islenmis,
                onChanged: (v) => setState(() => _islenmis = v),
                title: const Text('İşleyerek satış (kesim, büküm vb.)'),
                subtitle: Text(_islenmis
                    ? 'Malzemenin firesi uygulanır${_malzeme?.fire != null ? ' (%${fmtK(_malzeme!.fire)})' : ' (malzeme kartında fire girilmemiş)'}.'
                    : 'Hammadde satışı: satılan miktar olduğu gibi hesaplanır, fire uygulanmaz.'),
              ),
            ],
            if (_yanlisFirma)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  const Icon(Icons.warning_amber_rounded, size: 18, color: kRenkUyari),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Bu ürün ${u!.sahipAd ?? '?'} grubunun özel ürünü; seçili firma bu grupta değil.',
                        style: t.bodySmall?.copyWith(color: kRenkUyari)),
                  ),
                ]),
              ),
            const SizedBox(height: 12),
            Row(children: [
              SizedBox(
                width: 190,
                child: metinAlani(_adet, _malzemeModu ? 'Miktar *' : 'Adet *', sonEk: _malzemeModu ? (_malzeme?.birim ?? 'kg') : 'adet'),
              ),
              const SizedBox(width: 12),
              Expanded(child: metinAlani(_not, 'Not')),
            ]),
            if (_eklenen > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Etiket('$_eklenen satır eklendi · aynı fatura için sıradaki ürünü seç', renk: kRenkBasari),
              ),
            _hataYazisi(_hata),
          ]),
        ),
      ),
      actions: [
        if (_id != null) TextButton(onPressed: _sil, child: const Text('Sil', style: TextStyle(color: kRenkHata))),
        TextButton(onPressed: () => Navigator.pop(context, _eklenen > 0), child: Text(_eklenen > 0 ? 'Bitti' : 'Vazgeç')),
        if (_id == null) OutlinedButton(onPressed: () => _kaydet(yeniSatir: true), child: const Text('Kaydet ve yeni satır')),
        FilledButton(onPressed: _kaydet, child: const Text('Kaydet')),
      ],
    );
  }
}
