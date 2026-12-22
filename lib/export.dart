import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;

import 'db.dart';
import 'models.dart';
import 'util.dart';

/// Sütun tanımı: (anahtar, başlık)
typedef _K = (String, String);

CellValue? _hucre(Object? v) {
  if (v == null) return null;
  if (v is int) return IntCellValue(v);
  if (v is double) return DoubleCellValue(v);
  if (v is num) return DoubleCellValue(v.toDouble());
  if (v is bool) return TextCellValue(v ? 'Evet' : 'Hayır');
  return TextCellValue(v.toString());
}

void _sayfa(Excel x, String ad, List<_K> kolonlar, List<Satir> satirlar) {
  final s = x[ad];
  s.appendRow([for (final k in kolonlar) TextCellValue(k.$2)]);
  final kalin = CellStyle(bold: true);
  for (var i = 0; i < kolonlar.length; i++) {
    s.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0)).cellStyle = kalin;
  }
  for (final r in satirlar) {
    s.appendRow([for (final k in kolonlar) _hucre(r[k.$1])]);
  }
  for (var i = 0; i < kolonlar.length; i++) {
    var en = kolonlar[i].$2.length;
    for (final r in satirlar.take(300)) {
      final l = (r[kolonlar[i].$1]?.toString() ?? '').length;
      if (l > en) en = l;
    }
    s.setColumnWidth(i, (en + 3).clamp(8, 60).toDouble());
  }
}

/// Tüm veriyi ve seçili yılın raporlarını tek Excel dosyasına yazar. Dosya yolunu döndürür.
Future<String> excelAktar(int yil, {int? musteri, String musteriAdi = 'Tüm müşteriler'}) async {
  final db = Db.i;
  final x = Excel.createExcel();
  final ilk = 'Ürün-CN $yil';

  _sayfa(x, ilk, const [
    ('urun', 'Ürün'), ('musteri', 'Müşteri'), ('gtip', 'Ürün GTİP'), ('adet', 'Adet'),
    ('cn', 'CN kodu'), ('cn_aciklama', 'CN açıklama'), ('kapsam', 'CBAM kapsamı'), ('birim', 'Birim'),
    ('birim_miktar', 'Birim ürün miktarı'), ('toplam', 'Yıllık toplam'),
  ], db.raporUrunCn(yil, musteri));
  x.setDefaultSheet(ilk);
  x.delete('Sheet1');

  _sayfa(x, 'CN Özeti $yil', const [
    ('cn', 'CN kodu'), ('aciklama', 'Açıklama'), ('kapsam', 'CBAM kapsamı'), ('onay', 'CN onaylı'),
    ('birim', 'Birim'), ('urun_sayisi', 'Ürün sayısı'), ('toplam', 'Yıllık toplam'), ('ton', 'Ton'),
  ], db.raporCnOzet(yil, musteri));

  _sayfa(x, 'Müşteri-CN $yil', const [
    ('musteri', 'Müşteri'), ('cn', 'CN kodu'), ('aciklama', 'Açıklama'), ('birim', 'Birim'),
    ('toplam', 'Yıllık toplam'), ('ton', 'Ton'),
  ], db.raporMusteriCn(yil, musteri));

  _sayfa(x, 'Ürün-Malzeme $yil', const [
    ('urun', 'Ürün'), ('musteri', 'Müşteri'), ('adet', 'Adet'), ('malzeme', 'Malzeme'), ('grup', 'Grup'),
    ('cn', 'CN kodu'), ('birim', 'Birim'), ('birim_miktar', 'Birim ürün miktarı'), ('toplam', 'Yıllık toplam'),
    ('tedarikci', 'Tedarikçi'), ('mense', 'Menşe'),
  ], db.raporUrunMalzeme(yil, musteri));

  _sayfa(x, 'Kaplamalar $yil', const [
    ('urun', 'Ürün'), ('musteri', 'Müşteri'), ('adet', 'Adet'), ('tur', 'İşlem'), ('malzeme', 'Kaplama malzemesi'),
    ('renk', 'Renk / RAL'), ('kalinlik', 'Kalınlık'), ('uygulayan', 'Uygulayan'), ('kg_birim', 'kg / ürün'),
    ('kg_toplam', 'Yıllık kg'), ('m2_birim', 'm² / ürün'), ('m2_toplam', 'Yıllık m²'),
  ], db.raporKaplama(yil, musteri));

  _sayfa(x, 'Kaplama Özeti $yil', const [
    ('tur', 'İşlem'), ('malzeme', 'Kaplama malzemesi'), ('urun_sayisi', 'Ürün sayısı'), ('kg_toplam', 'Yıllık kg'),
    ('m2_toplam', 'Yıllık m²'),
  ], db.raporKaplamaOzet(yil, musteri));

  _sayfa(x, 'Uyarılar $yil', const [('tur', 'Tür'), ('kayit', 'Kayıt'), ('detay', 'Detay')], db.uyarilar(yil, musteri));

  final n = DateTime.now();
  _sayfa(x, 'Bilgi', const [('alan', 'Alan'), ('deger', 'Değer')], [
    {'alan': 'Yıl', 'deger': yil},
    {'alan': 'Müşteri filtresi', 'deger': musteriAdi},
    {'alan': 'Not', 'deger': 'Rapor sayfaları (yıl adlı olanlar) filtreye göre; diğer sayfalar tüm veridir.'},
    {'alan': 'Oluşturma', 'deger': '${n.day}.${n.month}.${n.year} ${n.hour}:${n.minute.toString().padLeft(2, '0')}'},
  ]);

  _sayfa(x, 'Reçeteler', const [
    ('urun', 'Ürün'), ('musteri', 'Müşteri'), ('brut', 'Brüt kg'), ('malzeme', 'Malzeme'), ('grup', 'Grup'),
    ('cn', 'CN kodu'), ('birim', 'Birim'), ('miktar', 'Miktar (1 ürün)'),
  ], db.tumReceteler());

  _sayfa(x, 'Ürünler', const [
    ('ad', 'Ürün'), ('musteri', 'Müşteri'), ('brut', 'Brüt kg'), ('net', 'Net kg (malzeme toplamı)'),
    ('gtip', 'GTİP'), ('notu', 'Not'),
  ], [
    for (final u in db.urunListe())
      {'ad': u.ad, 'musteri': u.musteriAd, 'brut': u.brut, 'net': u.netKg, 'gtip': u.gtip, 'notu': u.notu},
  ]);

  _sayfa(x, 'Malzemeler', const [
    ('ad', 'Malzeme'), ('grup', 'Grup'), ('form', 'Form'), ('olcu', 'Ölçü'), ('birim', 'Birim'), ('cn', 'CN kodu'),
    ('kapsam', 'CBAM kapsamı'), ('onay', 'CN onaylı'), ('tedarikci', 'Tedarikçi'), ('mense', 'Menşe'),
    ('kullanim', 'Ürün sayısı'), ('notu', 'Not'),
  ], [
    for (final m in db.malzemeListe())
      {
        'ad': m.ad, 'grup': m.grup, 'form': m.form, 'olcu': m.olcu, 'birim': m.birim, 'cn': m.cnKod ?? '',
        'kapsam': m.cnId == null ? '' : (m.cnKapsam ? 'Evet' : 'Hayır'), 'onay': m.cnId == null ? '' : (m.cnOnay ? 'Evet' : 'Hayır'),
        'tedarikci': m.tedarikci, 'mense': m.mense, 'kullanim': m.kullanim, 'notu': m.notu,
      },
  ]);

  _sayfa(x, 'CN Kodları', const [
    ('kod', 'CN kodu'), ('aciklama', 'Açıklama'), ('kapsam', 'CBAM kapsamı'), ('onay', 'Onaylı'),
    ('kullanim', 'Malzeme sayısı'), ('notu', 'Not'),
  ], [
    for (final c in db.cnListe())
      {'kod': c.kod, 'aciklama': c.aciklama, 'kapsam': c.kapsam, 'onay': c.onay, 'kullanim': c.kullanim, 'notu': c.notu},
  ]);

  _sayfa(x, 'Müşteriler', const [('ad', 'Müşteri'), ('ulke', 'Ülke'), ('urun', 'Ürün sayısı')], [
    for (final m in db.musteriListe()) {'ad': m.ad, 'ulke': m.ulke, 'urun': m.urunSayisi},
  ]);

  _sayfa(x, 'Satışlar', const [('yil', 'Yıl'), ('urun', 'Ürün'), ('musteri', 'Müşteri'), ('adet', 'Adet')], db.tumSatislar());

  final bytes = x.encode();
  if (bytes == null) throw Exception('Excel dosyası oluşturulamadı.');
  final ek = musteri == null ? '' : '_${musteriAdi.replaceAll(RegExp(r'[^A-Za-z0-9ÇĞİÖŞÜçğıöşü]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '')}';
  final kisa = ek.length > 31 ? ek.substring(0, 31) : ek;
  final yol = p.join(await db.ciktiKlasoru(), 'CBAM_BOM_$yil${kisa}_${zamanDamgasi()}.xlsx');
  await File(yol).writeAsBytes(bytes, flush: true);
  return yol;
}

Future<void> klasordeGoster(String yol) async {
  if (Platform.isWindows) {
    await Process.start('explorer.exe', ['/select,', yol]);
  } else if (Platform.isMacOS) {
    await Process.start('open', ['-R', yol]);
  }
}
