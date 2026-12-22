import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'models.dart';
import 'util.dart';

/// Tüm veritabanı işlemleri. Tek dosyalık SQLite: %APPDATA%\...\cbam_bom.db
class Db {
  Db._();
  static final Db i = Db._();

  late Database _db;
  late String yol;

  Future<void> init() async {
    final klasor = await getApplicationSupportDirectory();
    await klasor.create(recursive: true);
    yol = p.join(klasor.path, 'cbam_bom.db');
    _db = sqlite3.open(yol);
    _db.execute('PRAGMA foreign_keys = ON');
    _semaKur();
    final n = _db.select('SELECT COUNT(*) AS n FROM malzemeler').first['n'] as int;
    if (n == 0) await _baslangicVerisiYukle();
  }

  // ---------------------------------------------------------------- yardımcı
  List<Satir> q(String sql, [List<Object?> p = const []]) =>
      _db.select(sql, p).map((r) => Map<String, Object?>.from(r)).toList();

  void x(String sql, [List<Object?> p = const []]) => _db.execute(sql, p);

  int get _sonId => _db.lastInsertRowId;

  T islem<T>(T Function() f) {
    _db.execute('BEGIN');
    try {
      final r = f();
      _db.execute('COMMIT');
      return r;
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  // ---------------------------------------------------------------- şema
  void _semaKur() {
    final surum = _db.select('PRAGMA user_version').first['user_version'] as int;
    if (surum < 1) {
      const komutlar = [
        '''CREATE TABLE IF NOT EXISTS cn_kodlari(
             id INTEGER PRIMARY KEY,
             kod TEXT NOT NULL UNIQUE,
             aciklama TEXT NOT NULL DEFAULT '',
             cbam_kapsami INTEGER NOT NULL DEFAULT 1,
             onaylandi INTEGER NOT NULL DEFAULT 0,
             notu TEXT NOT NULL DEFAULT '')''',
        '''CREATE TABLE IF NOT EXISTS musteriler(
             id INTEGER PRIMARY KEY,
             ad TEXT NOT NULL UNIQUE,
             ulke TEXT NOT NULL DEFAULT '')''',
        '''CREATE TABLE IF NOT EXISTS malzemeler(
             id INTEGER PRIMARY KEY,
             ad TEXT NOT NULL UNIQUE,
             grup TEXT NOT NULL DEFAULT '',
             form TEXT NOT NULL DEFAULT '',
             olcu TEXT NOT NULL DEFAULT '',
             birim TEXT NOT NULL DEFAULT 'kg',
             cn_id INTEGER REFERENCES cn_kodlari(id) ON DELETE SET NULL,
             tedarikci TEXT NOT NULL DEFAULT '',
             mense TEXT NOT NULL DEFAULT '',
             notu TEXT NOT NULL DEFAULT '')''',
        '''CREATE TABLE IF NOT EXISTS urunler(
             id INTEGER PRIMARY KEY,
             ad TEXT NOT NULL,
             musteri_id INTEGER REFERENCES musteriler(id) ON DELETE SET NULL,
             brut_kg REAL,
             gtip TEXT NOT NULL DEFAULT '',
             notu TEXT NOT NULL DEFAULT '')''',
        '''CREATE TABLE IF NOT EXISTS recete(
             id INTEGER PRIMARY KEY,
             urun_id INTEGER NOT NULL REFERENCES urunler(id) ON DELETE CASCADE,
             malzeme_id INTEGER NOT NULL REFERENCES malzemeler(id) ON DELETE RESTRICT,
             miktar REAL NOT NULL,
             UNIQUE(urun_id, malzeme_id))''',
        '''CREATE TABLE IF NOT EXISTS satislar(
             id INTEGER PRIMARY KEY,
             urun_id INTEGER NOT NULL REFERENCES urunler(id) ON DELETE CASCADE,
             yil INTEGER NOT NULL,
             adet REAL NOT NULL,
             UNIQUE(urun_id, yil))''',
        'CREATE INDEX IF NOT EXISTS ix_recete_malzeme ON recete(malzeme_id)',
        'CREATE INDEX IF NOT EXISTS ix_malzeme_cn ON malzemeler(cn_id)',
        'PRAGMA user_version = 1',
      ];
      for (final k in komutlar) {
        _db.execute(k);
      }
    }
    if (surum < 2) {
      _db.execute('''CREATE TABLE IF NOT EXISTS kaplamalar(
             id INTEGER PRIMARY KEY,
             urun_id INTEGER NOT NULL REFERENCES urunler(id) ON DELETE CASCADE,
             tur TEXT NOT NULL,
             malzeme TEXT NOT NULL DEFAULT '',
             miktar_kg REAL,
             alan_m2 REAL,
             kalinlik TEXT NOT NULL DEFAULT '',
             renk TEXT NOT NULL DEFAULT '',
             uygulayan TEXT NOT NULL DEFAULT '',
             notu TEXT NOT NULL DEFAULT '')''');
      _db.execute('CREATE INDEX IF NOT EXISTS ix_kaplama_urun ON kaplamalar(urun_id)');
      _db.execute('PRAGMA user_version = 2');
    }
    if (surum < 3) {
      _db.execute('CREATE TABLE IF NOT EXISTS ayarlar(anahtar TEXT PRIMARY KEY, deger TEXT NOT NULL)');
      _db.execute('PRAGMA user_version = 3');
    }
  }

  Future<void> _baslangicVerisiYukle() async {
    final metin = await rootBundle.loadString('assets/seed.json');
    final j = jsonDecode(metin) as Map<String, dynamic>;
    islem(() {
      final cnId = <String, int>{};
      for (final c in j['cn'] as List) {
        x('INSERT INTO cn_kodlari(kod, aciklama, cbam_kapsami, onaylandi) VALUES (?,?,?,0)',
            [c['kod'], c['aciklama'], c['kapsam']]);
        cnId[c['kod'] as String] = _sonId;
      }
      final musId = <String, int>{};
      for (final m in j['musteriler'] as List) {
        x('INSERT INTO musteriler(ad, ulke) VALUES (?,?)', [m['ad'], m['ulke']]);
        musId[m['ad'] as String] = _sonId;
      }
      final malId = <String, int>{};
      for (final m in j['malzemeler'] as List) {
        x('INSERT INTO malzemeler(ad, grup, form, olcu, birim, cn_id, notu) VALUES (?,?,?,?,?,?,?)', [
          m['ad'], m['grup'], m['form'], m['olcu'], m['birim'],
          m['cn'] == null ? null : cnId[m['cn']], m['not'] ?? '',
        ]);
        malId[m['ad'] as String] = _sonId;
      }
      for (final u in j['urunler'] as List) {
        x('INSERT INTO urunler(ad, musteri_id, brut_kg) VALUES (?,?,?)',
            [u['ad'], u['musteri'] == null ? null : musId[u['musteri']], u['brut']]);
        final uid = _sonId;
        for (final r in u['recete'] as List) {
          x('INSERT INTO recete(urun_id, malzeme_id, miktar) VALUES (?,?,?)', [uid, malId[r['malzeme']], r['miktar']]);
        }
      }
    });
  }

  // ---------------------------------------------------------------- ayarlar
  String? ayar(String anahtar) {
    final r = q('SELECT deger FROM ayarlar WHERE anahtar = ?', [anahtar]);
    return r.isEmpty ? null : s(r.first['deger']);
  }

  void ayarYaz(String anahtar, String deger) => x(
      'INSERT INTO ayarlar(anahtar, deger) VALUES (?,?) ON CONFLICT(anahtar) DO UPDATE SET deger = excluded.deger', [anahtar, deger]);

  // ---------------------------------------------------------------- CN
  List<Cn> cnListe() => q('''
      SELECT c.*, (SELECT COUNT(*) FROM malzemeler m WHERE m.cn_id = c.id) AS kullanim
      FROM cn_kodlari c ORDER BY c.kod''').map(Cn.fromRow).toList();

  int cnKaydet(Cn c) {
    final p = [c.kod, c.aciklama, c.kapsam ? 1 : 0, c.onay ? 1 : 0, c.notu];
    if (c.id == null) {
      x('INSERT INTO cn_kodlari(kod, aciklama, cbam_kapsami, onaylandi, notu) VALUES (?,?,?,?,?)', p);
      return _sonId;
    }
    x('UPDATE cn_kodlari SET kod=?, aciklama=?, cbam_kapsami=?, onaylandi=?, notu=? WHERE id=?', [...p, c.id]);
    return c.id!;
  }

  void cnOnay(int id, bool v) => x('UPDATE cn_kodlari SET onaylandi=? WHERE id=?', [v ? 1 : 0, id]);
  void cnSil(int id) => x('DELETE FROM cn_kodlari WHERE id=?', [id]);

  // ---------------------------------------------------------------- müşteri
  List<Musteri> musteriListe() => q('''
      SELECT m.*, (SELECT COUNT(*) FROM urunler u WHERE u.musteri_id = m.id) AS urun_sayisi
      FROM musteriler m ORDER BY m.ad COLLATE NOCASE''').map(Musteri.fromRow).toList();

  int musteriKaydet(Musteri m) {
    if (m.id == null) {
      x('INSERT INTO musteriler(ad, ulke) VALUES (?,?)', [m.ad, m.ulke]);
      return _sonId;
    }
    x('UPDATE musteriler SET ad=?, ulke=? WHERE id=?', [m.ad, m.ulke, m.id]);
    return m.id!;
  }

  void musteriSil(int id) => x('DELETE FROM musteriler WHERE id=?', [id]);

  // ---------------------------------------------------------------- malzeme
  static const _malzemeSql = '''
      SELECT m.*, c.kod AS cn_kod, c.cbam_kapsami AS cn_kapsam, c.onaylandi AS cn_onay,
             (SELECT COUNT(*) FROM recete r WHERE r.malzeme_id = m.id) AS kullanim
      FROM malzemeler m LEFT JOIN cn_kodlari c ON c.id = m.cn_id''';

  List<Malzeme> malzemeListe() =>
      q('$_malzemeSql ORDER BY m.grup, m.ad COLLATE NOCASE').map(Malzeme.fromRow).toList();

  Malzeme? malzeme(int id) {
    final r = q('$_malzemeSql WHERE m.id = ?', [id]);
    return r.isEmpty ? null : Malzeme.fromRow(r.first);
  }

  int malzemeKaydet(Malzeme m) {
    final p = [m.ad, m.grup, m.form, m.olcu, m.birim, m.cnId, m.tedarikci, m.mense, m.notu];
    if (m.id == null) {
      x('INSERT INTO malzemeler(ad, grup, form, olcu, birim, cn_id, tedarikci, mense, notu) VALUES (?,?,?,?,?,?,?,?,?)', p);
      return _sonId;
    }
    x('UPDATE malzemeler SET ad=?, grup=?, form=?, olcu=?, birim=?, cn_id=?, tedarikci=?, mense=?, notu=? WHERE id=?', [...p, m.id]);
    return m.id!;
  }

  void malzemeSil(int id) => x('DELETE FROM malzemeler WHERE id=?', [id]);

  List<String> _ayri(String kolon) =>
      q("SELECT DISTINCT $kolon AS v FROM malzemeler WHERE $kolon <> '' ORDER BY $kolon").map((r) => s(r['v'])).toList();
  List<String> malzemeGruplari() => _ayri('grup');
  List<String> malzemeFormlari() => _ayri('form');
  List<String> tedarikciler() => _ayri('tedarikci');
  List<String> menseler() => _ayri('mense');

  // ---------------------------------------------------------------- ürün
  static const _urunSql = '''
      SELECT u.*, mu.ad AS musteri_ad,
             COALESCE((SELECT SUM(r.miktar) FROM recete r JOIN malzemeler m ON m.id = r.malzeme_id
                       WHERE r.urun_id = u.id AND m.birim = 'kg'), 0) AS net_kg,
             (SELECT COUNT(*) FROM recete r WHERE r.urun_id = u.id) AS satir,
             (SELECT GROUP_CONCAT(DISTINCT k.tur) FROM kaplamalar k WHERE k.urun_id = u.id) AS kaplama
      FROM urunler u LEFT JOIN musteriler mu ON mu.id = u.musteri_id''';

  List<Urun> urunListe() => q('$_urunSql ORDER BY u.ad COLLATE NOCASE').map(Urun.fromRow).toList();

  Urun? urun(int id) {
    final r = q('$_urunSql WHERE u.id = ?', [id]);
    return r.isEmpty ? null : Urun.fromRow(r.first);
  }

  int urunKaydet(Urun u) {
    final p = [u.ad, u.musteriId, u.brut, u.gtip, u.notu];
    if (u.id == null) {
      x('INSERT INTO urunler(ad, musteri_id, brut_kg, gtip, notu) VALUES (?,?,?,?,?)', p);
      return _sonId;
    }
    x('UPDATE urunler SET ad=?, musteri_id=?, brut_kg=?, gtip=?, notu=? WHERE id=?', [...p, u.id]);
    return u.id!;
  }

  void urunSil(int id) => x('DELETE FROM urunler WHERE id=?', [id]);

  int urunKopyala(int id, String yeniAd) => islem(() {
        x('INSERT INTO urunler(ad, musteri_id, brut_kg, gtip, notu) SELECT ?, musteri_id, brut_kg, gtip, notu FROM urunler WHERE id=?', [yeniAd, id]);
        final yeni = _sonId;
        x('INSERT INTO recete(urun_id, malzeme_id, miktar) SELECT ?, malzeme_id, miktar FROM recete WHERE urun_id=?', [yeni, id]);
        x('''INSERT INTO kaplamalar(urun_id, tur, malzeme, miktar_kg, alan_m2, kalinlik, renk, uygulayan, notu)
             SELECT ?, tur, malzeme, miktar_kg, alan_m2, kalinlik, renk, uygulayan, notu FROM kaplamalar WHERE urun_id=?''', [yeni, id]);
        return yeni;
      });

  List<ReceteSatir> recete(int urunId) => q('''
      SELECT r.id, r.malzeme_id, r.miktar, m.ad, m.grup, m.birim, c.kod AS cn_kod, c.aciklama AS cn_aciklama
      FROM recete r JOIN malzemeler m ON m.id = r.malzeme_id LEFT JOIN cn_kodlari c ON c.id = m.cn_id
      WHERE r.urun_id = ? ORDER BY m.grup, m.ad''', [urunId]).map(ReceteSatir.fromRow).toList();

  void receteEkle(int urunId, int malzemeId, double miktar) =>
      x('INSERT INTO recete(urun_id, malzeme_id, miktar) VALUES (?,?,?)', [urunId, malzemeId, miktar]);
  void receteGuncelle(int id, double miktar) => x('UPDATE recete SET miktar=? WHERE id=?', [miktar, id]);
  void receteSil(int id) => x('DELETE FROM recete WHERE id=?', [id]);


  // ---------------------------------------------------------------- kaplama
  static const kaplamaTurleriVarsayilan = [
    'Sıcak daldırma galvaniz', 'Elektro galvaniz', 'Toz boya', 'Yaş boya', 'Kataforez (KTL)',
    'Eloksal', 'Kumlama / raspa', 'Pasivasyon', 'Krom kaplama', 'Nikel kaplama',
  ];
  static const kaplamaMalzemeleriVarsayilan = [
    'Çinko', 'Polyester toz boya', 'Epoksi toz boya', 'Epoksi-polyester toz boya', 'Solvent bazlı boya',
    'Su bazlı boya', 'Astar', 'Nikel', 'Krom',
  ];

  List<Kaplama> kaplamalar(int urunId) =>
      q('SELECT * FROM kaplamalar WHERE urun_id = ? ORDER BY id', [urunId]).map(Kaplama.fromRow).toList();

  int kaplamaKaydet(Kaplama k) {
    final p = [k.tur, k.malzeme, k.miktarKg, k.alanM2, k.kalinlik, k.renk, k.uygulayan, k.notu];
    if (k.id == null) {
      x('INSERT INTO kaplamalar(urun_id, tur, malzeme, miktar_kg, alan_m2, kalinlik, renk, uygulayan, notu) VALUES (?,?,?,?,?,?,?,?,?)', [k.urunId, ...p]);
      return _sonId;
    }
    x('UPDATE kaplamalar SET tur=?, malzeme=?, miktar_kg=?, alan_m2=?, kalinlik=?, renk=?, uygulayan=?, notu=? WHERE id=?', [...p, k.id]);
    return k.id!;
  }

  void kaplamaSil(int id) => x('DELETE FROM kaplamalar WHERE id=?', [id]);

  List<String> _kapAyri(String kolon, List<String> varsayilan) {
    final r = q("SELECT DISTINCT $kolon AS v FROM kaplamalar WHERE $kolon <> ''").map((e) => s(e['v']));
    return {...varsayilan, ...r}.toList();
  }

  List<String> kaplamaTurleri() => _kapAyri('tur', kaplamaTurleriVarsayilan);
  List<String> kaplamaMalzemeleri() => _kapAyri('malzeme', kaplamaMalzemeleriVarsayilan);
  List<String> uygulayanlar() => _kapAyri('uygulayan', const ['Kendi tesis', 'Fason']);
  List<String> renkler() => _kapAyri('renk', const []);

  List<Satir> raporKaplama(int yil, [int? musteri]) => q('''
      SELECT u.ad AS urun, COALESCE(mu.ad, '') AS musteri, COALESCE(s.adet, 0) AS adet,
             k.tur AS tur, k.malzeme AS malzeme, k.renk AS renk, k.kalinlik AS kalinlik, k.uygulayan AS uygulayan,
             k.miktar_kg AS kg_birim, k.miktar_kg * COALESCE(s.adet, 0) AS kg_toplam,
             k.alan_m2 AS m2_birim, k.alan_m2 * COALESCE(s.adet, 0) AS m2_toplam
      FROM kaplamalar k
      JOIN urunler u ON u.id = k.urun_id
      LEFT JOIN musteriler mu ON mu.id = u.musteri_id
      LEFT JOIN satislar s ON s.urun_id = u.id AND s.yil = ?
      WHERE 1 = 1${_musteriKosulu(musteri)}
      ORDER BY u.ad COLLATE NOCASE, k.tur''', [yil]);

  List<Satir> raporKaplamaOzet(int yil, [int? musteri]) => q('''
      SELECT k.tur AS tur, k.malzeme AS malzeme, COUNT(DISTINCT u.id) AS urun_sayisi,
             SUM(k.miktar_kg * s.adet) AS kg_toplam, SUM(k.alan_m2 * s.adet) AS m2_toplam
      FROM kaplamalar k
      JOIN urunler u ON u.id = k.urun_id
      JOIN satislar s ON s.urun_id = u.id AND s.yil = ?
      WHERE 1 = 1${_musteriKosulu(musteri)}
      GROUP BY k.tur, k.malzeme
      ORDER BY k.tur, k.malzeme''', [yil]);

  // ---------------------------------------------------------------- satış
  List<Satir> satisListe(int yil) => q('''
      SELECT u.id, u.ad, mu.ad AS musteri, s.adet
      FROM urunler u LEFT JOIN musteriler mu ON mu.id = u.musteri_id
      LEFT JOIN satislar s ON s.urun_id = u.id AND s.yil = ?
      ORDER BY u.ad COLLATE NOCASE''', [yil]);

  double? satisAdet(int urunId, int yil) {
    final r = q('SELECT adet FROM satislar WHERE urun_id = ? AND yil = ?', [urunId, yil]);
    return r.isEmpty ? null : dN(r.first['adet']);
  }

  void satisYaz(int urunId, int yil, double? adet) {
    if (adet == null || adet == 0) {
      x('DELETE FROM satislar WHERE urun_id=? AND yil=?', [urunId, yil]);
    } else {
      x('''INSERT INTO satislar(urun_id, yil, adet) VALUES (?,?,?)
           ON CONFLICT(urun_id, yil) DO UPDATE SET adet = excluded.adet''', [urunId, yil, adet]);
    }
  }

  int satisKopyala(int kaynakYil, int hedefYil) {
    x('INSERT OR IGNORE INTO satislar(urun_id, yil, adet) SELECT urun_id, ?, adet FROM satislar WHERE yil = ?', [hedefYil, kaynakYil]);
    return q('SELECT changes() AS n').first['n'] as int;
  }

  List<int> yillar() => q('SELECT DISTINCT yil FROM satislar ORDER BY yil').map((r) => r['yil'] as int).toList();

  List<Satir> tumSatislar() => q('''
      SELECT s.yil, u.ad AS urun, mu.ad AS musteri, s.adet
      FROM satislar s JOIN urunler u ON u.id = s.urun_id LEFT JOIN musteriler mu ON mu.id = u.musteri_id
      ORDER BY s.yil, u.ad''');

  // ---------------------------------------------------------------- raporlar
  /// Ürün başına CN kırılımı: birim ürün tüketimi ve yıllık toplam.
  List<Satir> raporUrunCn(int yil, [int? musteri]) => q('''
      SELECT u.ad AS urun, COALESCE(mu.ad, '') AS musteri, u.gtip AS gtip, COALESCE(s.adet, 0) AS adet,
             COALESCE(c.kod, '') AS cn, COALESCE(c.aciklama, 'CN tanımsız') AS cn_aciklama,
             CASE WHEN c.cbam_kapsami = 1 THEN 'Evet' WHEN c.id IS NULL THEN '?' ELSE 'Hayır' END AS kapsam,
             m.birim AS birim, SUM(r.miktar) AS birim_miktar, SUM(r.miktar) * COALESCE(s.adet, 0) AS toplam
      FROM recete r
      JOIN urunler u ON u.id = r.urun_id
      JOIN malzemeler m ON m.id = r.malzeme_id
      LEFT JOIN cn_kodlari c ON c.id = m.cn_id
      LEFT JOIN musteriler mu ON mu.id = u.musteri_id
      LEFT JOIN satislar s ON s.urun_id = u.id AND s.yil = ?
      WHERE 1 = 1${_musteriKosulu(musteri)}
      GROUP BY u.id, c.id, m.birim
      ORDER BY u.ad COLLATE NOCASE, c.kod''', [yil]);

  /// Ürün başına malzeme kırılımı (en ayrıntılı seviye).
  List<Satir> raporUrunMalzeme(int yil, [int? musteri]) => q('''
      SELECT u.ad AS urun, COALESCE(mu.ad, '') AS musteri, COALESCE(s.adet, 0) AS adet,
             m.ad AS malzeme, m.grup AS grup, COALESCE(c.kod, '') AS cn, m.birim AS birim,
             r.miktar AS birim_miktar, r.miktar * COALESCE(s.adet, 0) AS toplam,
             m.tedarikci AS tedarikci, m.mense AS mense
      FROM recete r
      JOIN urunler u ON u.id = r.urun_id
      JOIN malzemeler m ON m.id = r.malzeme_id
      LEFT JOIN cn_kodlari c ON c.id = m.cn_id
      LEFT JOIN musteriler mu ON mu.id = u.musteri_id
      LEFT JOIN satislar s ON s.urun_id = u.id AND s.yil = ?
      WHERE 1 = 1${_musteriKosulu(musteri)}
      ORDER BY u.ad COLLATE NOCASE, m.grup, m.ad''', [yil]);

  List<Satir> raporCnOzet(int yil, [int? musteri]) => q('''
      SELECT COALESCE(c.kod, '') AS cn, COALESCE(c.aciklama, 'CN tanımsız') AS aciklama,
             CASE WHEN c.cbam_kapsami = 1 THEN 'Evet' WHEN c.id IS NULL THEN '?' ELSE 'Hayır' END AS kapsam,
             CASE WHEN c.onaylandi = 1 THEN 'Evet' ELSE 'Hayır' END AS onay,
             m.birim AS birim, COUNT(DISTINCT u.id) AS urun_sayisi,
             SUM(r.miktar * s.adet) AS toplam, SUM(r.miktar * s.adet) / 1000.0 AS ton
      FROM recete r
      JOIN urunler u ON u.id = r.urun_id
      JOIN malzemeler m ON m.id = r.malzeme_id
      LEFT JOIN cn_kodlari c ON c.id = m.cn_id
      JOIN satislar s ON s.urun_id = u.id AND s.yil = ?
      WHERE 1 = 1${_musteriKosulu(musteri)}
      GROUP BY c.id, m.birim
      ORDER BY c.kod''', [yil]);

  List<Satir> raporMusteriCn(int yil, [int? musteri]) => q('''
      SELECT COALESCE(mu.ad, '(müşteri yok)') AS musteri, COALESCE(c.kod, '') AS cn,
             COALESCE(c.aciklama, 'CN tanımsız') AS aciklama, m.birim AS birim,
             SUM(r.miktar * s.adet) AS toplam, SUM(r.miktar * s.adet) / 1000.0 AS ton
      FROM recete r
      JOIN urunler u ON u.id = r.urun_id
      JOIN malzemeler m ON m.id = r.malzeme_id
      LEFT JOIN cn_kodlari c ON c.id = m.cn_id
      LEFT JOIN musteriler mu ON mu.id = u.musteri_id
      JOIN satislar s ON s.urun_id = u.id AND s.yil = ?
      WHERE 1 = 1${_musteriKosulu(musteri)}
      GROUP BY mu.id, c.id, m.birim
      ORDER BY musteri, c.kod''', [yil]);

  List<Satir> tumReceteler() => q('''
      SELECT u.ad AS urun, COALESCE(mu.ad, '') AS musteri, u.brut_kg AS brut, m.ad AS malzeme, m.grup AS grup,
             COALESCE(c.kod, '') AS cn, m.birim AS birim, r.miktar AS miktar
      FROM recete r JOIN urunler u ON u.id = r.urun_id JOIN malzemeler m ON m.id = r.malzeme_id
      LEFT JOIN cn_kodlari c ON c.id = m.cn_id LEFT JOIN musteriler mu ON mu.id = u.musteri_id
      ORDER BY u.ad COLLATE NOCASE, m.grup, m.ad''');

  /// Rapor filtresi: null = tüm müşteriler, -1 = müşterisi olmayan ürünler. (int, SQL'e güvenle eklenir.)
  static String _musteriKosulu(int? musteri) =>
      musteri == null ? '' : (musteri == -1 ? ' AND u.musteri_id IS NULL' : ' AND u.musteri_id = $musteri');

  static bool musteriUyar(int? filtre, int? musteriId) =>
      filtre == null || (filtre == -1 ? musteriId == null : musteriId == filtre);

  List<Satir> uyarilar(int yil, [int? musteri]) {
    final sonuc = <Satir>[];
    void ekle(String tur, String kayit, String detay) => sonuc.add({'tur': tur, 'kayit': kayit, 'detay': detay});

    final urunler = urunListe().where((u) => musteriUyar(musteri, u.musteriId)).toList();
    final satis = {for (final r in satisListe(yil)) r['id'] as int: r['adet']};
    final tabanAd = <String, List<String>>{};
    for (final u in urunler) {
      if (u.satir == 0) ekle('Reçete boş', u.ad, 'Ürünün malzeme reçetesi girilmemiş.');
      if (u.brut == null) ekle('Brüt ağırlık yok', u.ad, 'Brüt kg girilmemiş.');
      if (u.netBruttenBuyuk) {
        ekle('Net > brüt', u.ad, 'Net ${fmtK(u.netKg)} kg, brüt ${fmtK(u.brut)} kg (fark ${fmtK(u.netKg - u.brut!)} kg).');
      }
      if (satis[u.id] == null) ekle('Satış adeti yok', u.ad, '$yil için adet girilmemiş.');
      final taban = u.ad.replaceAll(RegExp(r' \(\d+\)$'), '');
      tabanAd.putIfAbsent(taban, () => []).add(u.ad);
    }
    tabanAd.forEach((taban, adlar) {
      if (adlar.length > 1) ekle('Olası tekrar', taban, '${adlar.length} kayıt: ${adlar.join(' / ')}');
    });
    for (final m in malzemeListe()) {
      if (m.kullanim > 0 && m.cnId == null && m.birim == 'kg') ekle('CN kodu yok', m.ad, '${m.kullanim} üründe kullanılıyor.');
    }
    for (final c in cnListe()) {
      if (c.kullanim > 0 && !c.onay) ekle('CN onaylanmadı', cnFmt(c.kod), c.aciklama);
    }
    return sonuc;
  }

  // ---------------------------------------------------------------- yedek
  Future<String> yedekAl() async {
    final klasor = await ciktiKlasoru();
    final hedef = p.join(klasor, 'yedek_cbam_bom_${zamanDamgasi()}.db');
    x('VACUUM INTO ?', [hedef]);
    return hedef;
  }

  Future<String> ciktiKlasoru() async {
    final belgeler = await getApplicationDocumentsDirectory();
    final k = Directory(p.join(belgeler.path, 'CBAM_BOM'));
    await k.create(recursive: true);
    return k.path;
  }
}
