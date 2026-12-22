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

class Musteri {
  int? id;
  String ad;
  String ulke;
  int urunSayisi;

  Musteri({this.id, required this.ad, this.ulke = '', this.urunSayisi = 0});

  factory Musteri.fromRow(Satir r) => Musteri(
        id: r['id'] as int,
        ad: s(r['ad']),
        ulke: s(r['ulke']),
        urunSayisi: (r['urun_sayisi'] as int?) ?? 0,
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
  int? musteriId;
  String? musteriAd;
  double? brut;
  String gtip;
  String notu;
  double netKg;
  int satir;
  String kaplama;
  double? fire; // %, malzeme firesini ezer
  double? tesisEf; // tCO2e / t ürün

  Urun({this.id, required this.ad, this.musteriId, this.musteriAd, this.brut, this.gtip = '', this.notu = '', this.netKg = 0, this.satir = 0, this.kaplama = '',
      this.fire, this.tesisEf});

  bool get netBruttenBuyuk => brut != null && netKg > brut! + 0.0001;

  factory Urun.fromRow(Satir r) => Urun(
        id: r['id'] as int,
        ad: s(r['ad']),
        musteriId: r['musteri_id'] as int?,
        musteriAd: r['musteri_ad'] as String?,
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
