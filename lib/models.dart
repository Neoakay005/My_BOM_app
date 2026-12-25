import 'util.dart';

typedef Satir = Map<String, Object?>;

class Cn {
  int? id;
  String kod;
  String aciklama;
  bool kapsam;
  bool onay;
  String notu;
  int kullanim;
  double? efD; // tCO2e / t, doğrudan
  double? efI; // tCO2e / t, dolaylı
  String efKaynak;

  Cn({this.id, required this.kod, this.aciklama = '', this.kapsam = true, this.onay = false, this.notu = '', this.kullanim = 0,
      this.efD, this.efI, this.efKaynak = ''});

  factory Cn.fromRow(Satir r) => Cn(
        id: r['id'] as int,
        kod: s(r['kod']),
        aciklama: s(r['aciklama']),
        kapsam: r['cbam_kapsami'] == 1,
        onay: r['onaylandi'] == 1,
        notu: s(r['notu']),
        kullanim: (r['kullanim'] as int?) ?? 0,
        efD: dN(r['ef_dogrudan']),
        efI: dN(r['ef_dolayli']),
        efKaynak: s(r['ef_kaynak']),
      );
}

/// Firma: fatura kesilen tüzel kişi (ithalatçı). Her firma bir gruba bağlıdır.
class Musteri {
  int? id;
  String ad;
  String ulke;
  String eori;
  int? grupId;
  String grupAd;
  int urunSayisi; // bu firmaya satılmış farklı ürün
  int faturaSatiri;
  int ozelUrun; // grubunun özel ürün sayısı

  Musteri({this.id, required this.ad, this.ulke = '', this.eori = '', this.grupId, this.grupAd = '', this.urunSayisi = 0,
      this.faturaSatiri = 0, this.ozelUrun = 0});

  factory Musteri.fromRow(Satir r) => Musteri(
        id: r['id'] as int,
        ad: s(r['ad']),
        ulke: s(r['ulke']),
        eori: s(r['eori']),
        grupId: r['grup_id'] as int?,
        grupAd: s(r['grup_ad']),
        urunSayisi: (r['urun_sayisi'] as int?) ?? 0,
        faturaSatiri: (r['fatura_satiri'] as int?) ?? 0,
        ozelUrun: (r['ozel_urun'] as int?) ?? 0,
      );
}

/// Müşteri grubu (ana müşteri). Özel ürünlerin sahibi.
class Grup {
  final int id;
  final String ad;
  final int firmaSayisi;
  final int ozelUrun;
  const Grup({required this.id, required this.ad, this.firmaSayisi = 0, this.ozelUrun = 0});

  factory Grup.fromRow(Satir r) => Grup(
        id: r['id'] as int,
        ad: s(r['ad']),
        firmaSayisi: (r['firma_sayisi'] as int?) ?? 0,
        ozelUrun: (r['ozel_urun'] as int?) ?? 0,
      );
}

class Malzeme {
  int? id;
  String ad;
  String grup;
  String form;
  String olcu;
  String birim;
  int? cnId;
  String? cnKod;
  bool cnKapsam;
  bool cnOnay;
  String tedarikci;
  String mense;
  String notu;
  int kullanim;
  double? efD;
  double? efI;
  String efKaynak;
  double? fire;
  double? cnEfD;
  double? cnEfI;
  String cnEfKaynak;

  /// Hesapta kullanılan değer: malzemede varsa o, yoksa CN kodundaki.
  double? get efDEtkin => efD ?? cnEfD;
  double? get efIEtkin => efI ?? cnEfI;
  String get efKaynakEtkin => (efD != null || efI != null)
      ? (efKaynak.isEmpty ? 'Malzeme kartı' : efKaynak)
      : ((cnEfD != null || cnEfI != null) ? (cnEfKaynak.isEmpty ? 'CN kodu' : 'CN: $cnEfKaynak') : '');

  Malzeme({
    this.id,
    required this.ad,
    this.grup = '',
    this.form = '',
    this.olcu = '',
    this.birim = 'kg',
    this.cnId,
    this.cnKod,
    this.cnKapsam = false,
    this.cnOnay = false,
    this.tedarikci = '',
    this.mense = '',
    this.notu = '',
    this.kullanim = 0,
    this.efD,
    this.efI,
    this.efKaynak = '',
    this.fire,
    this.cnEfD,
    this.cnEfI,
    this.cnEfKaynak = '',
  });

  factory Malzeme.fromRow(Satir r) => Malzeme(
        id: r['id'] as int,
        ad: s(r['ad']),
        grup: s(r['grup']),
        form: s(r['form']),
        olcu: s(r['olcu']),
        birim: s(r['birim']).isEmpty ? 'kg' : s(r['birim']),
        cnId: r['cn_id'] as int?,
        cnKod: r['cn_kod'] as String?,
        cnKapsam: r['cn_kapsam'] == 1,
        cnOnay: r['cn_onay'] == 1,
        tedarikci: s(r['tedarikci']),
        mense: s(r['mense']),
        notu: s(r['notu']),
        kullanim: (r['kullanim'] as int?) ?? 0,
        efD: dN(r['ef_dogrudan']),
        efI: dN(r['ef_dolayli']),
        efKaynak: s(r['ef_kaynak']),
        fire: dN(r['fire']),
        cnEfD: dN(r['cn_ef_dogrudan']),
        cnEfI: dN(r['cn_ef_dolayli']),
        cnEfKaynak: s(r['cn_ef_kaynak']),
      );
}

class Urun {
  int? id;
  String ad;
  String tip; // 'oem' | 'ozel'
  int? sahipGrupId;
  String? sahipAd;
  double? brut;
  String gtip;
  String notu;
  double netKg;
  int satir;
  String kaplama;
  double? fire; // %, malzeme firesini ezer
  double? tesisEf; // tCO2e / t ürün

  Urun({this.id, required this.ad, this.tip = 'oem', this.sahipGrupId, this.sahipAd, this.brut, this.gtip = '', this.notu = '', this.netKg = 0, this.satir = 0, this.kaplama = '',
      this.fire, this.tesisEf});

  bool get netBruttenBuyuk => brut != null && netKg > brut! + 0.0001;
  bool get ozel => tip == 'ozel';
  String get tipAdi => ozel ? 'Müşteriye özel' : 'OEM';

  /// Listede gösterilecek kısa etiket: "OEM" ya da "Özel · ATRADI".
  String get tipEtiketi => ozel ? 'Özel · ${sahipAd ?? 'sahip yok'}' : 'OEM';

  factory Urun.fromRow(Satir r) => Urun(
        id: r['id'] as int,
        ad: s(r['ad']),
        tip: s(r['tip']).isEmpty ? 'oem' : s(r['tip']),
        sahipGrupId: r['sahip_grup_id'] as int?,
        sahipAd: r['sahip_ad'] as String?,
        brut: dN(r['brut_kg']),
        gtip: s(r['gtip']),
        notu: s(r['notu']),
        netKg: d(r['net_kg']),
        satir: (r['satir'] as int?) ?? 0,
        kaplama: s(r['kaplama']),
        fire: dN(r['fire']),
        tesisEf: dN(r['tesis_ef']),
      );
}

class ReceteSatir {
  int id;
  int malzemeId;
  String malzemeAd;
  String grup;
  String birim;
  String? cnKod;
  String? cnAciklama;
  double miktar;
  double? malzemeFire;
  double? efD;
  double? efI;

  ReceteSatir({required this.id, required this.malzemeId, required this.malzemeAd, required this.grup, required this.birim, this.cnKod, this.cnAciklama, required this.miktar,
      this.malzemeFire, this.efD, this.efI});

  factory ReceteSatir.fromRow(Satir r) => ReceteSatir(
        id: r['id'] as int,
        malzemeId: r['malzeme_id'] as int,
        malzemeAd: s(r['ad']),
        grup: s(r['grup']),
        birim: s(r['birim']),
        cnKod: r['cn_kod'] as String?,
        cnAciklama: r['cn_aciklama'] as String?,
        miktar: d(r['miktar']),
        malzemeFire: dN(r['malzeme_fire']),
        efD: dN(r['ef_d']),
        efI: dN(r['ef_i']),
      );
}

/// Ürüne uygulanan yüzey işlem / kaplama (galvaniz, toz boya vb.). Miktarlar 1 ürün içindir.
class Kaplama {
  int? id;
  int urunId;
  String tur;
  String malzeme;
  double? miktarKg;
  double? alanM2;
  String kalinlik;
  String renk;
  String uygulayan;
  String notu;

  Kaplama({this.id, required this.urunId, required this.tur, this.malzeme = '', this.miktarKg, this.alanM2, this.kalinlik = '', this.renk = '', this.uygulayan = '', this.notu = ''});

  factory Kaplama.fromRow(Satir r) => Kaplama(
        id: r['id'] as int,
        urunId: r['urun_id'] as int,
        tur: s(r['tur']),
        malzeme: s(r['malzeme']),
        miktarKg: dN(r['miktar_kg']),
        alanM2: dN(r['alan_m2']),
        kalinlik: s(r['kalinlik']),
        renk: s(r['renk']),
        uygulayan: s(r['uygulayan']),
        notu: s(r['notu']),
      );
}

/// Fatura bazında satış satırı: ya bir ürün (adet) ya da bir malzeme (malzemenin biriminde, ör. kg). tarih: YYYY-MM-DD.
class Sevkiyat {
  int? id;
  String tarih;
  int? musteriId;
  int? urunId;
  int? malzemeId;
  bool islenmis; // malzeme satışında: işlenerek satıldı (fire uygulanır)
  double adet; // ürün: adet; malzeme: malzemenin biriminde miktar
  String fatura;
  String notu;
  // gösterim
  String urunAd;
  String urunTip;
  int? sahipGrupId;
  String? sahipAd;
  String? musteriAd;
  int? musteriGrupId;
  String? grupAd;
  String? malzemeAd;
  String malzemeBirim;
  double? malzemeFire;

  Sevkiyat({
    this.id,
    required this.tarih,
    this.musteriId,
    this.urunId,
    this.malzemeId,
    this.islenmis = false,
    required this.adet,
    this.fatura = '',
    this.notu = '',
    this.urunAd = '',
    this.urunTip = 'oem',
    this.sahipGrupId,
    this.sahipAd,
    this.musteriAd,
    this.musteriGrupId,
    this.grupAd,
    this.malzemeAd,
    this.malzemeBirim = 'kg',
    this.malzemeFire,
  });

  bool get malzemeSatisi => malzemeId != null;

  /// Listede gösterilecek ad.
  String get kalemAd => malzemeSatisi ? (malzemeAd ?? '?') : urunAd;

  /// Miktarın birimi: ürün satışında adet, malzeme satışında malzemenin birimi.
  String get birim => malzemeSatisi ? malzemeBirim : 'adet';

  String get turEtiketi => malzemeSatisi
      ? (islenmis ? 'Malzeme · işlenmiş' : 'Malzeme · hammadde')
      : (urunTip == 'ozel' ? 'Özel · ${sahipAd ?? '?'}' : 'OEM');

  /// Özel ürün, sahibi olmayan bir gruba satılmış mı?
  bool get yanlisFirma => urunTip == 'ozel' && musteriId != null && sahipGrupId != null && musteriGrupId != sahipGrupId;

  factory Sevkiyat.fromRow(Satir r) => Sevkiyat(
        id: r['id'] as int,
        tarih: s(r['tarih']),
        musteriId: r['musteri_id'] as int?,
        urunId: r['urun_id'] as int?,
        malzemeId: r['malzeme_id'] as int?,
        islenmis: r['islenmis'] == 1,
        malzemeAd: r['malzeme_ad'] as String?,
        malzemeBirim: s(r['malzeme_birim']).isEmpty ? 'kg' : s(r['malzeme_birim']),
        malzemeFire: dN(r['malzeme_fire']),
        adet: d(r['adet']),
        fatura: s(r['fatura']),
        notu: s(r['notu']),
        urunAd: s(r['urun_ad']),
        urunTip: s(r['urun_tip']),
        sahipGrupId: r['sahip_grup_id'] as int?,
        sahipAd: r['sahip_ad'] as String?,
        musteriAd: r['musteri_ad'] as String?,
        musteriGrupId: r['musteri_grup_id'] as int?,
        grupAd: r['grup_ad'] as String?,
      );
}
