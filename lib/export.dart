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
    ('urun', 'Ürün'), ('musteri', 'Firma'), ('gtip', 'Ürün GTİP'), ('adet', 'Adet'),
    ('cn', 'CN kodu'), ('cn_aciklama', 'CN açıklama'), ('kapsam', 'CBAM kapsamı'), ('birim', 'Birim'),
    ('birim_miktar', '1 ürün net'), ('birim_brut', '1 ürün brüt'), ('toplam', 'Yıllık net'), ('toplam_brut', 'Yıllık brüt'),
  ], db.raporUrunCn(yil, musteri));
  x.setDefaultSheet(ilk);
  x.delete('Sheet1');

  _sayfa(x, 'CN Özeti $yil', const [
    ('cn', 'CN kodu'), ('aciklama', 'Açıklama'), ('kapsam', 'CBAM kapsamı'), ('onay', 'CN onaylı'),
    ('birim', 'Birim'), ('urun_sayisi', 'Ürün sayısı'), ('toplam', 'Yıllık net'), ('toplam_brut', 'Yıllık brüt'),
    ('ton', 'Brüt ton'), ('em_d', 'Doğrudan tCO2e'), ('em_i', 'Dolaylı tCO2e'),
  ], db.raporCnOzet(yil, musteri));

  _sayfa(x, 'Müşteri-CN $yil', const [
    ('musteri', 'Firma'), ('cn', 'CN kodu'), ('aciklama', 'Açıklama'), ('birim', 'Birim'),
    ('toplam', 'Yıllık net'), ('toplam_brut', 'Yıllık brüt'), ('ton', 'Brüt ton'),
    ('em_d', 'Doğrudan tCO2e'), ('em_i', 'Dolaylı tCO2e'),
  ], db.raporMusteriCn(yil, musteri));

  _sayfa(x, 'Emisyon $yil', _emisyonKolonlari, db.raporEmisyon(yil, musteri));

  _sayfa(x, 'Ürün-Malzeme $yil', const [
    ('urun', 'Ürün'), ('musteri', 'Firma'), ('adet', 'Adet'), ('malzeme', 'Malzeme'), ('grup', 'Grup'),
    ('cn', 'CN kodu'), ('birim', 'Birim'), ('fire', 'Fire %'), ('birim_miktar', '1 ürün net'), ('birim_brut', '1 ürün brüt'),
    ('toplam', 'Yıllık net'), ('toplam_brut', 'Yıllık brüt'), ('ef_d', 'Doğrudan tCO2e/t'), ('ef_i', 'Dolaylı tCO2e/t'),
    ('ef_kaynak', 'Emisyon kaynağı'), ('em_d_kg', 'Doğrudan kgCO2e / ürün'), ('em_i_kg', 'Dolaylı kgCO2e / ürün'),
    ('em_d_yil', 'Yıllık doğrudan tCO2e'), ('em_i_yil', 'Yıllık dolaylı tCO2e'), ('tedarikci', 'Tedarikçi'), ('mense', 'Menşe'),
  ], db.raporUrunMalzeme(yil, musteri));

  _sayfa(x, 'Kaplamalar $yil', const [
    ('urun', 'Ürün'), ('musteri', 'Firma'), ('adet', 'Adet'), ('tur', 'İşlem'), ('malzeme', 'Kaplama malzemesi'),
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
    {'alan': 'Firma filtresi', 'deger': musteriAdi},
    {'alan': 'Not', 'deger': 'Rapor sayfaları (yıl adlı olanlar) filtreye göre; diğer sayfalar tüm veridir.'},
    {'alan': 'Oluşturma', 'deger': '${n.day}.${n.month}.${n.year} ${n.hour}:${n.minute.toString().padLeft(2, '0')}'},
  ]);

  _sayfa(x, 'Reçeteler', const [
    ('urun', 'Ürün'), ('tip', 'Tip'), ('sahip', 'Sahip grup'), ('brut', 'Brüt kg'), ('malzeme', 'Malzeme'), ('grup', 'Malzeme grubu'),
    ('cn', 'CN kodu'), ('birim', 'Birim'), ('miktar', 'Miktar (1 ürün)'),
  ], db.tumReceteler());

  _sayfa(x, 'Ürünler', const [
    ('ad', 'Ürün'), ('tip', 'Tip'), ('sahip', 'Sahip grup'), ('brut', 'Brüt kg'), ('net', 'Net kg (malzeme toplamı)'),
    ('fire', 'Fire % (ürün)'), ('tesis', 'Tesis emisyonu tCO2e/t'), ('gtip', 'GTİP'), ('notu', 'Not'),
  ], [
    for (final u in db.urunListe())
      {
        'ad': u.ad, 'tip': u.tipAdi, 'sahip': u.ozel ? (u.sahipAd ?? '') : '', 'brut': u.brut, 'net': u.netKg, 'fire': u.fire, 'tesis': u.tesisEf,
        'gtip': u.gtip, 'notu': u.notu,
      },
  ]);

  _sayfa(x, 'Malzemeler', const [
    ('ad', 'Malzeme'), ('grup', 'Grup'), ('form', 'Form'), ('olcu', 'Ölçü'), ('birim', 'Birim'), ('cn', 'CN kodu'),
    ('kapsam', 'CBAM kapsamı'), ('onay', 'CN onaylı'), ('tedarikci', 'Tedarikçi'), ('mense', 'Menşe'),
    ('fire', 'Fire %'), ('ef_d', 'Doğrudan tCO2e/t (hesapta)'), ('ef_i', 'Dolaylı tCO2e/t (hesapta)'),
    ('ef_kaynak', 'Emisyon kaynağı'), ('kullanim', 'Ürün sayısı'), ('notu', 'Not'),
  ], [
    for (final m in db.malzemeListe())
      {
        'ad': m.ad, 'grup': m.grup, 'form': m.form, 'olcu': m.olcu, 'birim': m.birim, 'cn': m.cnKod ?? '',
        'kapsam': m.cnId == null ? '' : (m.cnKapsam ? 'Evet' : 'Hayır'), 'onay': m.cnId == null ? '' : (m.cnOnay ? 'Evet' : 'Hayır'),
        'tedarikci': m.tedarikci, 'mense': m.mense, 'kullanim': m.kullanim, 'notu': m.notu,
        'fire': m.fire, 'ef_d': m.efDEtkin, 'ef_i': m.efIEtkin, 'ef_kaynak': m.efKaynakEtkin,
      },
  ]);

  _sayfa(x, 'CN Kodları', const [
    ('kod', 'CN kodu'), ('aciklama', 'Açıklama'), ('kapsam', 'CBAM kapsamı'), ('onay', 'Onaylı'),
    ('ef_d', 'Doğrudan tCO2e/t'), ('ef_i', 'Dolaylı tCO2e/t'), ('ef_kaynak', 'Emisyon kaynağı'),
    ('kullanim', 'Malzeme sayısı'), ('notu', 'Not'),
  ], [
    for (final c in db.cnListe())
      {
        'kod': c.kod, 'aciklama': c.aciklama, 'kapsam': c.kapsam, 'onay': c.onay, 'kullanim': c.kullanim, 'notu': c.notu,
        'ef_d': c.efD, 'ef_i': c.efI, 'ef_kaynak': c.efKaynak,
      },
  ]);

  _sayfa(x, 'Müşteriler', const [
    ('grup', 'Grup'), ('ad', 'Firma'), ('ulke', 'Ülke'), ('eori', 'EORI'), ('ozel', 'Grubun özel ürünleri'),
    ('urun', 'Satılan ürün'), ('fatura', 'Satış satırı'),
  ], [
    for (final m in db.musteriListe())
      {
        'grup': m.grupAd, 'ad': m.ad, 'ulke': m.ulke, 'eori': m.eori, 'ozel': m.ozelUrun, 'urun': m.urunSayisi,
        'fatura': m.faturaSatiri,
      },
  ]);

  _sayfa(x, 'Satışlar', const [
    ('tarih', 'Tarih'), ('fatura', 'Fatura'), ('firma', 'Firma'), ('grup', 'Grup'), ('urun', 'Ürün / malzeme'), ('tip', 'Tür'),
    ('adet', 'Miktar'), ('birim', 'Birim'), ('notu', 'Not'),
  ], db.tumSevkiyatlar());

  _sayfa(x, 'Değişiklik Geçmişi', _gecmisKolonlari, db.degisiklikler(limit: 100000));

  return _kaydet(x, 'CBAM_BOM_$yil${musteri == null ? '' : '_${_dosyaAdi(musteriAdi)}'}');
}

const List<_K> _emisyonKolonlari = [
  ('urun', 'Ürün'), ('musteri', 'Firma'), ('gtip', 'Ürün GTİP'), ('adet', 'Adet'), ('net_kg', '1 ürün net kg'),
  ('brut_tuketim_kg', 'Brüt malzeme tüketimi kg / ürün'), ('kapsam_kg', 'CBAM kapsamı malzeme kg / ürün'),
  ('oncul_d_kg', 'Öncül doğrudan kgCO2e / ürün'), ('oncul_i_kg', 'Öncül dolaylı kgCO2e / ürün'),
  ('tesis_kg', 'Tesis doğrudan kgCO2e / ürün'), ('toplam_d_kg', 'Toplam doğrudan kgCO2e / ürün'),
  ('see_d', 'SEE doğrudan tCO2e/t'), ('see_i', 'SEE dolaylı tCO2e/t'), ('yil_ton', 'Yıllık ürün tonu'),
  ('yil_d_t', 'Yıllık doğrudan tCO2e'), ('yil_i_t', 'Yıllık dolaylı tCO2e'), ('eksik', 'Emisyon değeri eksik malzeme sayısı'),
];

const List<_K> _gecmisKolonlari = [
  ('zaman', 'Zaman'), ('kullanici', 'Kullanıcı'), ('urun_ad', 'Ürün'), ('konu', 'Konu'), ('islem', 'İşlem'),
  ('eski', 'Eski'), ('yeni', 'Yeni'),
];

String _dosyaAdi(String s) {
  final t = s.replaceAll(RegExp(r'[^A-Za-z0-9ÇĞİÖŞÜçğıöşü]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  return t.length > 30 ? t.substring(0, 30) : t;
}

Future<String> _kaydet(Excel x, String ad) async {
  final bytes = x.encode();
  if (bytes == null) throw Exception('Excel dosyası oluşturulamadı.');
  final yol = p.join(await Db.i.ciktiKlasoru(), '${ad}_${zamanDamgasi()}.xlsx');
  await File(yol).writeAsBytes(bytes, flush: true);
  return yol;
}

/// Tek müşteri için sade veri paketi: ithalatçının isteyeceği ürün, GTİP, adet, CN bazında tüketim ve emisyon.
Future<String> musteriPaketi(int yil, int musteriId) async {
  final db = Db.i;
  final mus = db.musteriListe().where((m) => m.id == musteriId).firstOrNull;
  if (mus == null) throw Exception('Müşteri bulunamadı.');
  final emisyon = db.raporEmisyon(yil, musteriId).where((r) => d(r['adet']) > 0).toList();
  final cn = db.raporUrunCn(yil, musteriId).where((r) => d(r['adet']) > 0).toList();
  final detay = db.raporUrunMalzeme(yil, musteriId).where((r) => d(r['adet']) > 0).toList();
  double top(String k) => emisyon.fold<double>(0, (a, r) => a + d(r[k]));
  final eksik = emisyon.where((r) => d(r['eksik']) > 0).length;

  final x = Excel.createExcel();
  const ilk = 'Özet';
  final n = DateTime.now();
  _sayfa(x, ilk, const [('alan', 'Alan'), ('deger', 'Değer')], [
    {'alan': 'Firma (ithalatçı)', 'deger': mus.ad},
    {'alan': 'Grup', 'deger': mus.grupAd},
    {'alan': 'Ülke', 'deger': mus.ulke},
    {'alan': 'EORI', 'deger': mus.eori},
    {'alan': 'Dönem (yıl)', 'deger': yil},
    {'alan': 'Ürün çeşidi', 'deger': emisyon.length},
    {'alan': 'Toplam adet', 'deger': top('adet')},
    {'alan': 'Toplam ürün ağırlığı (ton)', 'deger': top('yil_ton')},
    {'alan': 'Gömülü emisyon, doğrudan (tCO2e)', 'deger': top('yil_d_t')},
    {'alan': 'Gömülü emisyon, dolaylı (tCO2e)', 'deger': top('yil_i_t')},
    {'alan': 'Emisyon değeri eksik ürün sayısı', 'deger': eksik},
    {'alan': 'Hazırlanma', 'deger': '${n.day}.${n.month}.${n.year}'},
    {
      'alan': 'Not',
      'deger': 'Değerler bu uygulamaya girilen reçete, fire ve emisyon faktörlerinden hesaplanmıştır. '
          'Emisyon kaynağı (tedarikçi beyanı / AB varsayılan değer / tahmini) "Öncül tüketimi" sayfasında belirtilmiştir.',
    },
  ]);
  x.setDefaultSheet(ilk);
  x.delete('Sheet1');

  _sayfa(x, 'Ürünler', const [
    ('urun', 'Ürün'), ('gtip', 'Ürün GTİP / CN'), ('adet', 'Adet'), ('net_kg', 'Birim ağırlık kg'), ('yil_ton', 'Toplam ton'),
    ('see_d', 'SEE doğrudan tCO2e/t'), ('see_i', 'SEE dolaylı tCO2e/t'), ('yil_d_t', 'Toplam doğrudan tCO2e'),
    ('yil_i_t', 'Toplam dolaylı tCO2e'), ('eksik', 'Eksik emisyon değeri'),
  ], emisyon);

  _sayfa(x, 'Faturalar', const [
    ('tarih', 'Tarih'), ('fatura', 'Fatura'), ('urun', 'Ürün / malzeme'), ('tur', 'Tür'), ('adet', 'Miktar'), ('birim', 'Birim'),
  ], [
    for (final v in db.sevkiyatListe(yil: yil, musteri: musteriId).reversed)
      {
        'tarih': tarihGoster(v.tarih), 'fatura': v.fatura, 'urun': v.kalemAd, 'tur': v.turEtiketi, 'adet': v.adet,
        'birim': v.birim,
      },
  ]);

  _sayfa(x, 'CN tüketimi', const [
    ('urun', 'Ürün'), ('adet', 'Adet'), ('cn', 'Öncül CN kodu'), ('cn_aciklama', 'Açıklama'), ('kapsam', 'CBAM kapsamı'),
    ('birim', 'Birim'), ('birim_brut', 'Tüketim / ürün (brüt)'), ('toplam_brut', 'Yıllık tüketim (brüt)'),
  ], cn);

  _sayfa(x, 'Öncül tüketimi', const [
    ('urun', 'Ürün'), ('malzeme', 'Malzeme'), ('cn', 'CN kodu'), ('birim', 'Birim'), ('fire', 'Fire %'),
    ('birim_brut', 'Tüketim / ürün (brüt)'), ('toplam_brut', 'Yıllık tüketim (brüt)'), ('ef_d', 'Doğrudan tCO2e/t'),
    ('ef_i', 'Dolaylı tCO2e/t'), ('ef_kaynak', 'Emisyon kaynağı'), ('em_d_yil', 'Yıllık doğrudan tCO2e'),
    ('em_i_yil', 'Yıllık dolaylı tCO2e'), ('mense', 'Menşe'),
  ], detay);

  return _kaydet(x, 'CBAM_Paket_${_dosyaAdi(mus.ad)}_$yil');
}

Future<void> klasordeGoster(String yol) async {
  if (Platform.isWindows) {
    await Process.start('explorer.exe', ['/select,', yol]);
  } else if (Platform.isMacOS) {
    await Process.start('open', ['-R', yol]);
  }
}
