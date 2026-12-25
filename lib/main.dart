import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'db.dart';
import 'export.dart';
import 'screens/cn_kodlari.dart';
import 'screens/malzemeler.dart';
import 'screens/musteriler.dart';
import 'screens/ozet.dart';
import 'screens/raporlar.dart';
import 'screens/satislar.dart';
import 'screens/urunler.dart';
import 'theme.dart';
import 'veri_konumu.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Db.i.init();
  temaYukle();
  runApp(const CbamBomApp());
}

/// Temayı açık veritabanındaki ayardan okur.
void temaYukle() {
  temaModu.value = switch (Db.i.ayar('tema')) {
    'acik' => ThemeMode.light,
    'sistem' => ThemeMode.system,
    _ => ThemeMode.dark,
  };
}

class CbamBomApp extends StatelessWidget {
  const CbamBomApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: temaModu,
        builder: (_, mod, __) => MaterialApp(
          title: 'CBAM BOM',
          debugShowCheckedModeBanner: false,
          theme: acikTema(),
          darkTheme: koyuTema(),
          themeMode: mod,
          locale: const Locale('tr', 'TR'),
          supportedLocales: const [Locale('tr', 'TR'), Locale('en', 'US')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          // Veritabanı değişince (başka dosya açma / taşıma) tüm ekranlar baştan kurulur.
          home: ValueListenableBuilder<int>(
            valueListenable: veriSurumu,
            builder: (_, v, __) => AnaKabuk(key: ValueKey(v)),
          ),
        ),
      );
}

class AnaKabuk extends StatefulWidget {
  const AnaKabuk({super.key});
  @override
  State<AnaKabuk> createState() => _AnaKabukState();
}

class _AnaKabukState extends State<AnaKabuk> {
  static final _sayfalar = <(IconData, IconData, String, Widget Function())>[
    (Icons.space_dashboard_outlined, Icons.space_dashboard, 'Özet', () => const OzetEkrani()),
    (Icons.inventory_2_outlined, Icons.inventory_2, 'Ürünler', () => const UrunlerEkrani()),
    (Icons.category_outlined, Icons.category, 'Malzemeler', () => const MalzemelerEkrani()),
    (Icons.tag_outlined, Icons.tag, 'CN kodları', () => const CnKodlariEkrani()),
    (Icons.business_outlined, Icons.business, 'Müşteriler', () => const MusterilerEkrani()),
    (Icons.edit_calendar_outlined, Icons.edit_calendar, 'Satışlar', () => const SatislarEkrani()),
    (Icons.insights_outlined, Icons.insights, 'Raporlar', () => const RaporlarEkrani()),
  ];

  @override
  void initState() {
    super.initState();
    final eski = Db.i.tasinanEskiYol;
    if (eski != null) {
      Db.i.tasinanEskiYol = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        bildir(context, 'Veritabanı sabit konuma kopyalandı: ${Db.i.yol}. Eski dosya yerinde duruyor.');
      });
    }
  }

  Future<void> _yedekAl() async {
    try {
      final yol = await Db.i.yedekAl();
      if (!mounted) return;
      bildir(context, 'Yedek alındı: $yol');
      await klasordeGoster(yol);
    } catch (e) {
      if (mounted) bildir(context, 'Yedek alınamadı: $e');
    }
  }

  void _temaDegistir() {
    final sonraki = switch (temaModu.value) {
      ThemeMode.dark => ThemeMode.light,
      ThemeMode.light => ThemeMode.system,
      ThemeMode.system => ThemeMode.dark,
    };
    temaModu.value = sonraki;
    Db.i.ayarYaz('tema', switch (sonraki) {
      ThemeMode.light => 'acik',
      ThemeMode.system => 'sistem',
      ThemeMode.dark => 'koyu',
    });
  }

  Future<void> _veriKonumu() async {
    final degisti = await veriKonumuGoster(context);
    if (degisti) {
      temaYukle();
      aktifSayfa.value = 0;
      veriSurumu.value++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<int>(
      valueListenable: aktifSayfa,
      builder: (context, sayfa, _) => DecoratedBox(
        decoration: zeminDekorasyonu(context),
        child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Row(children: [
          Container(
            color: Theme.of(context).brightness == Brightness.dark ? Colors.black.withAlpha(40) : cs.surfaceContainerLow,
            child: Column(children: [
              Expanded(
                child: NavigationRail(
                  selectedIndex: sayfa,
                  onDestinationSelected: (i) {
                    if (i == kSayfaUrunler) urunGrupFiltresi.value = null;
                    aktifSayfa.value = i;
                  },
                  leading: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 14, 0, 18),
                    child: Column(children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(10)),
                        child: Text('CB', style: TextStyle(color: cs.onPrimary, fontWeight: FontWeight.w700, fontSize: 13)),
                      ),
                      const SizedBox(height: 4),
                      Text('CBAM BOM', style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  destinations: [
                    for (final s in _sayfalar)
                      NavigationRailDestination(icon: Icon(s.$1), selectedIcon: Icon(s.$2), label: Text(s.$3)),
                  ],
                ),
              ),
              IconButton(
                tooltip: switch (temaModu.value) {
                  ThemeMode.dark => 'Tema: koyu (değiştir)',
                  ThemeMode.light => 'Tema: açık (değiştir)',
                  ThemeMode.system => 'Tema: Windows ayarına göre (değiştir)',
                },
                onPressed: _temaDegistir,
                icon: Icon(
                  switch (temaModu.value) {
                    ThemeMode.dark => Icons.dark_mode_outlined,
                    ThemeMode.light => Icons.light_mode_outlined,
                    ThemeMode.system => Icons.brightness_auto_outlined,
                  },
                  size: 20,
                  color: cs.onSurfaceVariant,
                ),
              ),
              IconButton(tooltip: 'Veritabanı yedeği al', onPressed: _yedekAl, icon: Icon(Icons.backup_outlined, size: 20, color: cs.onSurfaceVariant)),
              IconButton(tooltip: 'Veri konumu', onPressed: _veriKonumu, icon: Icon(Icons.folder_outlined, size: 20, color: cs.onSurfaceVariant)),
              const SizedBox(height: 10),
            ]),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: KeyedSubtree(key: ValueKey(sayfa), child: _sayfalar[sayfa].$4())),
        ]),
        ),
      ),
    );
  }
}
