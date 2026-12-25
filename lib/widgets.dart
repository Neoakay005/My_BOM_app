import 'package:flutter/material.dart';

import 'db.dart';
import 'models.dart';
import 'util.dart';

// ------------------------------------------------------------------ ortak durum
/// Rapor ve satış ekranlarında ortak seçili yıl.
final ValueNotifier<int> seciliYil = ValueNotifier<int>(DateTime.now().year);

/// Sol menüde açık sayfa (0 = Özet).
final ValueNotifier<int> aktifSayfa = ValueNotifier<int>(0);

/// Sol menü sırası (main.dart'taki listeyle aynı olmalı).
const kSayfaUrunler = 1;
const kSayfaSatislar = 5;

/// Veritabanı dosyası değişince artırılır; tüm ekranlar yeniden kurulur.
final ValueNotifier<int> veriSurumu = ValueNotifier<int>(0);

/// Ürünler ekranının grup filtresi: null = tümü, -1 = OEM ürünler, aksi halde grup id
/// (grubun özel ürünleri + o grubun firmalarına satılmış ürünler).
final ValueNotifier<int?> urunGrupFiltresi = ValueNotifier<int?>(null);

/// Ürünler ekranı açılınca seçilecek ürün (bir kez okunup sıfırlanır).
final ValueNotifier<int?> acilacakUrun = ValueNotifier<int?>(null);

/// Satışlar ekranı açılınca vurgulanacak ürün (bir kez okunup sıfırlanır).
final ValueNotifier<int?> satistaOdak = ValueNotifier<int?>(null);

/// Ürünler ekranında verilen ürünü açar (müşteri filtresi kaldırılır ki ürün listede görünsün).
void urunSayfasinaGit(int urunId) {
  urunGrupFiltresi.value = null;
  acilacakUrun.value = urunId;
  aktifSayfa.value = kSayfaUrunler;
}

/// Satış adetleri ekranını verilen ürün vurgulu açar.
void satislaraGit(int urunId) {
  satistaOdak.value = urunId;
  aktifSayfa.value = kSayfaSatislar;
}

/// Ürünler ekranını verilen gruba filtreli açar.
void urunlereGit(int? grupId) {
  urunGrupFiltresi.value = grupId;
  aktifSayfa.value = kSayfaUrunler;
}

// ------------------------------------------------------------------ küçük yardımcılar
void bildir(BuildContext context, String mesaj) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mesaj), duration: const Duration(seconds: 4)));
}

Future<bool> onayla(BuildContext context, String mesaj, {String evet = 'Sil'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(mesaj),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(evet)),
      ],
    ),
  );
  return r ?? false;
}

class YilSecici extends StatelessWidget {
  final int yil;
  final ValueChanged<int> onChanged;
  const YilSecici({super.key, required this.yil, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final yillar = <int>{for (var y = 2023; y <= DateTime.now().year + 2; y++) y, yil, ...Db.i.yillar()}.toList()..sort();
    return SizedBox(
      width: 110,
      child: EtiketliSecim<int>(
        etiket: 'Yıl',
        value: yil,
        items: [for (final y in yillar) DropdownMenuItem(value: y, child: Text('$y'))],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }
}

class AramaKutusu extends StatelessWidget {
  final ValueChanged<String> onChanged;
  final String ipucu;
  final bool autofocus;
  const AramaKutusu({super.key, required this.onChanged, this.ipucu = 'Ara', this.autofocus = false});

  @override
  Widget build(BuildContext context) => TextField(
        autofocus: autofocus,
        decoration: InputDecoration(prefixIcon: const Icon(Icons.search, size: 18), hintText: ipucu),
        onChanged: onChanged,
      );
}

/// Serbest metin + mevcut değerlerden seçme imkânı.
class SecenekliMetin extends StatelessWidget {
  final TextEditingController controller;
  final String etiket;
  final List<String> secenekler;
  const SecenekliMetin({super.key, required this.controller, required this.etiket, this.secenekler = const []});

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: etiket,
          suffixIcon: secenekler.isEmpty
              ? null
              : PopupMenuButton<String>(
                  tooltip: 'Listeden seç',
                  icon: const Icon(Icons.expand_more, size: 18),
                  itemBuilder: (_) => [for (final s in secenekler) PopupMenuItem(height: 36, value: s, child: Text(s))],
                  onSelected: (v) => controller.text = v,
                ),
        ),
      );
}

Widget metinAlani(TextEditingController c, String etiket, {int satir = 1, String? yardim, String? sonEk, ValueChanged<String>? onChanged}) =>
    TextField(
      controller: c,
      maxLines: satir,
      onChanged: onChanged,
      decoration: InputDecoration(labelText: etiket, helperText: yardim, suffixText: sonEk),
    );

/// Etiketli açılır liste (DropdownButton + alan görünümü).
class EtiketliSecim<T> extends StatelessWidget {
  final String etiket;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  const EtiketliSecim({super.key, required this.etiket, required this.value, required this.items, required this.onChanged});

  @override
  Widget build(BuildContext context) => InputDecorator(
        decoration: InputDecoration(labelText: etiket, contentPadding: const EdgeInsets.fromLTRB(10, 6, 6, 6)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            isExpanded: true,
            isDense: true,
            borderRadius: BorderRadius.circular(8),
            icon: const Icon(Icons.expand_more, size: 18),
            style: Theme.of(context).textTheme.bodyMedium,
            items: items,
            onChanged: onChanged,
          ),
        ),
      );
}

/// Açılır liste görünümünde, tıklayınca aramalı seçim penceresi açan alan.
class SecimAlani extends StatelessWidget {
  final String etiket;
  final String metin;
  final VoidCallback onTap;
  const SecimAlani({super.key, required this.etiket, required this.metin, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: etiket,
            contentPadding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
            suffixIcon: const Icon(Icons.search, size: 18),
            suffixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 20),
          ),
          child: Text(metin, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium),
        ),
      );
}

// ------------------------------------------------------------------ yerleşim
/// Sayfa başlığı: solda başlık (+ alt yazı), sağda eylemler.
class Baslik extends StatelessWidget {
  final String metin;
  final String? alt;
  final List<Widget> sag;
  const Baslik(this.metin, {super.key, this.alt, this.sag = const []});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(metin, style: t.titleLarge),
          if (alt != null) Text(alt!, style: t.bodySmall),
        ]),
        const Spacer(),
        for (final w in sag) Padding(padding: const EdgeInsets.only(left: 8), child: w),
      ]),
    );
  }
}

/// Başlıklı, ince kenarlıklı kutu.
class Kart extends StatelessWidget {
  final String? baslik;
  final List<Widget> sag;
  final Widget child;
  final EdgeInsetsGeometry dolgu;
  const Kart({super.key, this.baslik, this.sag = const [], required this.child, this.dolgu = const EdgeInsets.fromLTRB(14, 4, 14, 14)});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (baslik != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 6),
            child: Row(children: [
              Text(baslik!, style: Theme.of(context).textTheme.titleSmall),
              const Spacer(),
              ...sag,
            ]),
          ),
        Padding(padding: dolgu, child: child),
      ]),
    );
  }
}

/// Küçük gösterge kutusu: etiket + değer.
class Gosterge extends StatelessWidget {
  final String etiket;
  final String deger;
  final bool uyari;
  const Gosterge(this.etiket, this.deger, {super.key, this.uyari = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 110),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: uyari ? cs.errorContainer : cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(etiket, style: t.bodySmall?.copyWith(color: uyari ? cs.onErrorContainer : null)),
        const SizedBox(height: 2),
        Text(deger, style: t.titleSmall?.copyWith(fontSize: 15, color: uyari ? cs.onErrorContainer : null)),
      ]),
    );
  }
}

/// Küçük durum etiketi (ör. "Onaylı", "CN yok").
class Etiket extends StatelessWidget {
  final String metin;
  final Color? renk;
  const Etiket(this.metin, {super.key, this.renk});

  @override
  Widget build(BuildContext context) {
    final c = renk ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: c.withAlpha(28), borderRadius: BorderRadius.circular(6)),
      child: Text(metin, style: TextStyle(fontSize: 11.5, color: c, fontWeight: FontWeight.w600)),
    );
  }
}

// ------------------------------------------------------------------ tablo
class Kolon {
  final String key;
  final String baslik;
  final bool sayi;
  final int ondalik;
  final String Function(Object? v)? bicim;
  final Widget Function(Satir r)? hucre;
  final double? genislik;
  const Kolon(this.key, this.baslik, {this.sayi = false, this.ondalik = 2, this.bicim, this.hucre, this.genislik});
}

class Tablo extends StatelessWidget {
  final List<Kolon> kolonlar;
  final List<Satir> satirlar;
  final void Function(Satir r)? onTap;
  const Tablo({super.key, required this.kolonlar, required this.satirlar, this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (satirlar.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text('Kayıt yok.', style: Theme.of(context).textTheme.bodySmall),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Container(
          decoration: BoxDecoration(
            color: cs.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: cs.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: DataTable(
            showCheckboxColumn: false,
            columns: [for (final k in kolonlar) DataColumn(label: Text(k.baslik), numeric: k.sayi)],
            rows: [
              for (final r in satirlar)
                DataRow(
                  onSelectChanged: onTap == null ? null : (_) => onTap!(r),
                  cells: [for (final k in kolonlar) DataCell(_hucre(k, r))],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hucre(Kolon k, Satir r) {
    if (k.hucre != null) return k.hucre!(r);
    final v = r[k.key];
    final metin = k.bicim != null ? k.bicim!(v) : (k.sayi ? fmt(v as num?, k.ondalik) : (v?.toString() ?? ''));
    if (k.genislik != null) {
      return SizedBox(width: k.genislik, child: Tooltip(message: metin, child: Text(metin, overflow: TextOverflow.ellipsis)));
    }
    return Text(metin);
  }
}
