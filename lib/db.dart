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

  Database? _acik;
  Database get _db => _acik!;
  late String yol;

  /// Açılışta eski konumdan kopyalandıysa o yol (bilgi mesajı için).
  String? tasinanEskiYol;

  /// Kullanıcı ayarlarının tutulduğu sabit klasör: Windows'ta %APPDATA%\CBAM_BOM.
  /// Derleme ayarlarına (şirket/ürün adı) bağlı değildir; yeni sürüm ya da yeni klasör veriyi kaybettirmez.
  Future<String> sabitKlasor() async {
    final appData = Platform.isWindows ? Platform.environment['APPDATA'] : null;
    final kok = appData ?? (await getApplicationSupportDirectory()).parent.path;
    final k = Directory(p.join(kok, 'CBAM_BOM'));
    await k.create(recursive: true);
    return k.path;
  }

  Future<String> varsayilanYol() async => p.join(await sabitKlasor(), 'cbam_bom.db');

  Future<File> _konumDosyasi() async => File(p.join(await sabitKlasor(), 'konum.json'));

  Future<String?> _kayitliKonum() async {
    try {
      final f = await _konumDosyasi();
      if (!await f.exists()) return null;
      final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final yol = j['veritabani'] as String?;
      if (yol == null || !await File(yol).exists()) return null;
      return yol;
    } catch (_) {
      return null;
    }
  }

  Future<void> _konumKaydet(String? yol) async {
    final f = await _konumDosyasi();
    if (yol == null) {
      if (await f.exists()) await f.delete();
    } else {
      await f.writeAsString(jsonEncode({'veritabani': yol}));
    }
  }

  Future<void> init() async {
    final secili = await _kayitliKonum();
    final varsayilan = await varsayilanYol();
    if (secili == null && !await File(varsayilan).exists()) {
      // 0.4 ve öncesi: veritabanı derleme ayarlarına bağlı klasördeydi. Varsa oradan kopyala (eskisi yerinde kalır).
      final eski = p.join((await getApplicationSupportDirectory()).path, 'cbam_bom.db');
      if (eski != varsayilan && await File(eski).exists()) {
        await File(eski).copy(varsayilan);
        tasinanEskiYol = eski;
      }
    }
    await _ac(secili ?? varsayilan);
  }

  Future<void> _ac(String dosya) async {
    _acik?.dispose();
    yol = dosya;
    _acik = sqlite3.open(dosya);
    _db.execute('PRAGMA foreign_keys = ON');
    _semaKur();
    final n = _db.select('SELECT COUNT(*) AS n FROM malzemeler').first['n'] as int;
    if (n == 0) await _baslangicVerisiYukle();
  }

  /// Var olan bir veritabanı dosyasını açar ve bundan sonra hep onu kullanır.
  Future<void> baskaVeritabaniAc(String dosya) async {
    await _ac(dosya);
    await _konumKaydet(dosya);
  }

  /// Açık veritabanını verilen klasöre kopyalar ve bundan sonra oradakini kullanır. Eski dosya yerinde kalır.
  Future<String> veritabaniniTasi(String klasor) async {
    final hedef = p.join(klasor, 'cbam_bom.db');
    if (await File(hedef).exists()) {
      throw Exception('Seçilen klasörde zaten cbam_bom.db var. Onu açmak için "Başka veritabanı aç"ı kullan.');
    }
    x('VACUUM INTO ?', [hedef]);
    await _ac(hedef);
    await _konumKaydet(hedef);
    return hedef;
  }

  Future<void> varsayilanaDon() async {
    await _ac(await varsayilanYol());
    await _konumKaydet(null);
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
    if (surum < 4) {
      const komutlar = [
        // Emisyon faktörleri (tCO2e / ton malzeme). Malzemedeki değer, CN kodundakini ezer.
        'ALTER TABLE cn_kodlari ADD COLUMN ef_dogrudan REAL',
        'ALTER TABLE cn_kodlari ADD COLUMN ef_dolayli REAL',
        "ALTER TABLE cn_kodlari ADD COLUMN ef_kaynak TEXT NOT NULL DEFAULT ''",
        'ALTER TABLE malzemeler ADD COLUMN ef_dogrudan REAL',
        'ALTER TABLE malzemeler ADD COLUMN ef_dolayli REAL',
        "ALTER TABLE malzemeler ADD COLUMN ef_kaynak TEXT NOT NULL DEFAULT ''",
        // Fire (%): üründeki değer, malzemedekini ezer.
        'ALTER TABLE malzemeler ADD COLUMN fire REAL',
        'ALTER TABLE urunler ADD COLUMN fire REAL',
        // Kendi tesisin doğrudan emisyonu (tCO2e / ton ürün): kaynak, kesim, fırın vb.
        'ALTER TABLE urunler ADD COLUMN tesis_ef REAL',
        '''CREATE TABLE IF NOT EXISTS degisiklikler(
             id INTEGER PRIMARY KEY,
             zaman TEXT NOT NULL,
             kullanici TEXT NOT NULL,
             urun_id INTEGER,
             urun_ad TEXT NOT NULL DEFAULT '',
             konu TEXT NOT NULL,
             islem TEXT NOT NULL,
             eski TEXT,
             yeni TEXT)''',
        'CREATE INDEX IF NOT EXISTS ix_degisiklik_urun ON degisiklikler(urun_id)',
        'PRAGMA user_version = 4',
      ];
      for (final k in komutlar) {
        _db.execute(k);
      }
    }
    if (surum < 5) {
      islem(() {
        const komutlar = [
          // Müşteri grubu: özel ürünlerin sahibi. Firma (musteriler) = fatura kesilen tüzel kişi.
          'CREATE TABLE IF NOT EXISTS gruplar(id INTEGER PRIMARY KEY, ad TEXT NOT NULL UNIQUE)',
          'ALTER TABLE musteriler ADD COLUMN grup_id INTEGER REFERENCES gruplar(id)',
          "ALTER TABLE musteriler ADD COLUMN eori TEXT NOT NULL DEFAULT ''",
          // Ürün tipi: 'oem' (herkese) | 'ozel' (sahip grubun ürünü)
          "ALTER TABLE urunler ADD COLUMN tip TEXT NOT NULL DEFAULT 'oem'",
          'ALTER TABLE urunler ADD COLUMN sahip_grup_id INTEGER REFERENCES gruplar(id)',
          // Fatura bazında satış (sevkiyat). tarih: YYYY-MM-DD
          '''CREATE TABLE IF NOT EXISTS sevkiyatlar(
               id INTEGER PRIMARY KEY,
               tarih TEXT NOT NULL,
               musteri_id INTEGER REFERENCES musteriler(id) ON DELETE RESTRICT,
               urun_id INTEGER NOT NULL REFERENCES urunler(id) ON DELETE RESTRICT,
               adet REAL NOT NULL,
               fatura TEXT NOT NULL DEFAULT '',
               notu TEXT NOT NULL DEFAULT '')''',
          'CREATE INDEX IF NOT EXISTS ix_sevk_tarih ON sevkiyatlar(tarih)',
          'CREATE INDEX IF NOT EXISTS ix_sevk_urun ON sevkiyatlar(urun_id)',
          'CREATE INDEX IF NOT EXISTS ix_sevk_musteri ON sevkiyatlar(musteri_id)',
          // 0.5 öncesi yıllık adetler: ürünün o anki müşterisine, yılın son gününe tarihli tek satır.
          '''INSERT INTO sevkiyatlar(tarih, musteri_id, urun_id, adet, fatura, notu)
             SELECT s.yil || '-12-31', u.musteri_id, s.urun_id, s.adet, '', 'Yıllık toplamdan aktarıldı (0.5 öncesi)'
             FROM satislar s JOIN urunler u ON u.id = s.urun_id''',
        ];
        for (final k in komutlar) {
          _db.execute(k);
        }
        _gruplariVeUrunleriDonustur();
        _db.execute('PRAGMA user_version = 5');
      });
    }
    if (surum < 6) {
      islem(() {
        const komutlar = [
          // Satış satırı ya bir ürün (adet) ya da bir malzeme (malzemenin biriminde, ör. kg) satışıdır.
          // islenmis = 1: malzeme işlenerek satıldı, malzemenin firesi uygulanır; 0: hammadde satışı.
          '''CREATE TABLE sevkiyatlar_yeni(
               id INTEGER PRIMARY KEY,
               tarih TEXT NOT NULL,
               musteri_id INTEGER REFERENCES musteriler(id) ON DELETE RESTRICT,
               urun_id INTEGER REFERENCES urunler(id) ON DELETE RESTRICT,
               malzeme_id INTEGER REFERENCES malzemeler(id) ON DELETE RESTRICT,
               islenmis INTEGER NOT NULL DEFAULT 0,
               adet REAL NOT NULL,
               fatura TEXT NOT NULL DEFAULT '',
               notu TEXT NOT NULL DEFAULT '',
               CHECK ((urun_id IS NULL) <> (malzeme_id IS NULL)))''',
          '''INSERT INTO sevkiyatlar_yeni(id, tarih, musteri_id, urun_id, adet, fatura, notu)
             SELECT id, tarih, musteri_id, urun_id, adet, fatura, notu FROM sevkiyatlar''',
          'DROP TABLE sevkiyatlar',
          'ALTER TABLE sevkiyatlar_yeni RENAME TO sevkiyatlar',
          'CREATE INDEX IF NOT EXISTS ix_sevk_tarih ON sevkiyatlar(tarih)',
          'CREATE INDEX IF NOT EXISTS ix_sevk_urun ON sevkiyatlar(urun_id)',
          'CREATE INDEX IF NOT EXISTS ix_sevk_malzeme ON sevkiyatlar(malzeme_id)',
          'CREATE INDEX IF NOT EXISTS ix_sevk_musteri ON sevkiyatlar(musteri_id)',
          'PRAGMA user_version = 6',
        ];
        for (final k in komutlar) {
          _db.execute(k);
        }
      });
    }
  }

  /// Grubu olmayan her firmaya kendi adıyla grup açar; müşterisi olan eski ürünleri o grubun özel ürünü yapar.
  void _gruplariVeUrunleriDonustur() {
    for (final m in q('SELECT id, ad FROM musteriler WHERE grup_id IS NULL')) {
      x('UPDATE musteriler SET grup_id = ? WHERE id = ?', [grupBulVeyaOlustur(s(m['ad'])), m['id']]);
    }
    x('''UPDATE urunler SET tip = 'ozel',
           sahip_grup_id = (SELECT grup_id FROM musteriler WHERE id = urunler.musteri_id),
           musteri_id = NULL
         WHERE musteri_id IS NOT NULL''');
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
      _gruplariVeUrunleriDonustur();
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
    final p = [c.kod, c.aciklama, c.kapsam ? 1 : 0, c.onay ? 1 : 0, c.notu, c.efD, c.efI, c.efKaynak];
    if (c.id == null) {
      x('INSERT INTO cn_kodlari(kod, aciklama, cbam_kapsami, onaylandi, notu, ef_dogrudan, ef_dolayli, ef_kaynak) VALUES (?,?,?,?,?,?,?,?)', p);
      return _sonId;
    }
    x('UPDATE cn_kodlari SET kod=?, aciklama=?, cbam_kapsami=?, onaylandi=?, notu=?, ef_dogrudan=?, ef_dolayli=?, ef_kaynak=? WHERE id=?', [...p, c.id]);
    return c.id!;
  }

  void cnOnay(int id, bool v) => x('UPDATE cn_kodlari SET onaylandi=? WHERE id=?', [v ? 1 : 0, id]);
  void cnSil(int id) => x('DELETE FROM cn_kodlari WHERE id=?', [id]);

  // ---------------------------------------------------------------- müşteri
  /// Firmalar (fatura kesilen tüzel kişiler). urun_sayisi: bu firmaya satılmış farklı ürün sayısı.
  List<Musteri> musteriListe() => q('''
      SELECT m.*, g.ad AS grup_ad,
             (SELECT COUNT(DISTINCT sv.urun_id) FROM sevkiyatlar sv WHERE sv.musteri_id = m.id) AS urun_sayisi,
             (SELECT COUNT(*) FROM sevkiyatlar sv WHERE sv.musteri_id = m.id) AS fatura_satiri,
             (SELECT COUNT(*) FROM urunler u WHERE u.tip = 'ozel' AND u.sahip_grup_id = m.grup_id) AS ozel_urun
      FROM musteriler m LEFT JOIN gruplar g ON g.id = m.grup_id
      ORDER BY g.ad COLLATE NOCASE, m.ad COLLATE NOCASE''').map(Musteri.fromRow).toList();

  int musteriKaydet(Musteri m) {
    final grupId = grupBulVeyaOlustur(m.grupAd.trim().isEmpty ? m.ad : m.grupAd.trim());
    final int id;
    if (m.id == null) {
      x('INSERT INTO musteriler(ad, ulke, eori, grup_id) VALUES (?,?,?,?)', [m.ad, m.ulke, m.eori, grupId]);
      id = _sonId;
    } else {
      x('UPDATE musteriler SET ad=?, ulke=?, eori=?, grup_id=? WHERE id=?', [m.ad, m.ulke, m.eori, grupId, m.id]);
      id = m.id!;
    }
    _bosGruplariSil();
    return id;
  }

  void musteriSil(int id) {
    final n = q('SELECT COUNT(*) AS n FROM sevkiyatlar WHERE musteri_id = ?', [id]).first['n'] as int;
    if (n > 0) throw Exception('Bu firmanın $n satış (fatura) satırı var; silinemez.');
    x('DELETE FROM musteriler WHERE id=?', [id]);
    _bosGruplariSil();
  }

  int grupBulVeyaOlustur(String ad) {
    final r = q('SELECT id FROM gruplar WHERE ad = ? COLLATE NOCASE', [ad]).firstOrNull;
    if (r != null) return r['id'] as int;
    x('INSERT INTO gruplar(ad) VALUES (?)', [ad]);
    return _sonId;
  }

  /// Ne firması ne özel ürünü kalan grupları siler.
  void _bosGruplariSil() => x('''
      DELETE FROM gruplar WHERE id NOT IN (SELECT grup_id FROM musteriler WHERE grup_id IS NOT NULL)
        AND id NOT IN (SELECT sahip_grup_id FROM urunler WHERE sahip_grup_id IS NOT NULL)''');

  List<Grup> grupListe() => q('''
      SELECT g.id, g.ad,
             (SELECT COUNT(*) FROM musteriler m WHERE m.grup_id = g.id) AS firma_sayisi,
             (SELECT COUNT(*) FROM urunler u WHERE u.tip = 'ozel' AND u.sahip_grup_id = g.id) AS ozel_urun
      FROM gruplar g ORDER BY g.ad COLLATE NOCASE''').map(Grup.fromRow).toList();

  List<String> grupAdlari() => q('SELECT ad FROM gruplar ORDER BY ad COLLATE NOCASE').map((r) => s(r['ad'])).toList();

  /// Bir grubun firmaları.
  List<Musteri> grupFirmalari(int grupId) => musteriListe().where((m) => m.grupId == grupId).toList();

  /// Bir gruba ait özel ürünler ile o grubun firmalarına satılmış ürünlerin id'leri (Ürünler ekranı filtresi).
  Set<int> grubunUrunleri(int grupId) => q('''
      SELECT id AS u FROM urunler WHERE tip = 'ozel' AND sahip_grup_id = ?
      UNION
      SELECT sv.urun_id FROM sevkiyatlar sv JOIN musteriler m ON m.id = sv.musteri_id
      WHERE m.grup_id = ? AND sv.urun_id IS NOT NULL''',
          [grupId, grupId]).map((r) => r['u'] as int).toSet();

  // ---------------------------------------------------------------- malzeme
  static const _malzemeSql = '''
      SELECT m.*, c.kod AS cn_kod, c.cbam_kapsami AS cn_kapsam, c.onaylandi AS cn_onay,
             c.ef_dogrudan AS cn_ef_dogrudan, c.ef_dolayli AS cn_ef_dolayli, c.ef_kaynak AS cn_ef_kaynak,
             (SELECT COUNT(*) FROM recete r WHERE r.malzeme_id = m.id) AS kullanim
      FROM malzemeler m LEFT JOIN cn_kodlari c ON c.id = m.cn_id''';

  List<Malzeme> malzemeListe() =>
      q('$_malzemeSql ORDER BY m.grup, m.ad COLLATE NOCASE').map(Malzeme.fromRow).toList();

  Malzeme? malzeme(int id) {
    final r = q('$_malzemeSql WHERE m.id = ?', [id]);
    return r.isEmpty ? null : Malzeme.fromRow(r.first);
  }

  int malzemeKaydet(Malzeme m) {
    final p = [m.ad, m.grup, m.form, m.olcu, m.birim, m.cnId, m.tedarikci, m.mense, m.notu, m.efD, m.efI, m.efKaynak, m.fire];
    if (m.id == null) {
      x('''INSERT INTO malzemeler(ad, grup, form, olcu, birim, cn_id, tedarikci, mense, notu, ef_dogrudan, ef_dolayli, ef_kaynak, fire)
           VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)''', p);
      return _sonId;
    }
    x('''UPDATE malzemeler SET ad=?, grup=?, form=?, olcu=?, birim=?, cn_id=?, tedarikci=?, mense=?, notu=?,
         ef_dogrudan=?, ef_dolayli=?, ef_kaynak=?, fire=? WHERE id=?''', [...p, m.id]);
    return m.id!;
  }

  void malzemeSil(int id) {
    final n = q('SELECT COUNT(*) AS n FROM sevkiyatlar WHERE malzeme_id = ?', [id]).first['n'] as int;
    if (n > 0) throw Exception('Bu malzemenin $n satış satırı var; silmek için yerine başka malzeme seçerek değiştir.');
    x('DELETE FROM malzemeler WHERE id=?', [id]);
  }

  int malzemeSatisSayisi(int id) => q('SELECT COUNT(*) AS n FROM sevkiyatlar WHERE malzeme_id = ?', [id]).first['n'] as int;

  /// Malzemeyi kullanan ürünler (ad, 1 ürün için miktar).
  List<Satir> malzemeKullanimi(int id) => q('''
      SELECT u.id, u.ad, r.miktar FROM recete r JOIN urunler u ON u.id = r.urun_id
      WHERE r.malzeme_id = ? ORDER BY u.ad COLLATE NOCASE''', [id]);

  /// Reçetelerde [eskiId] yerine [yeniId] yazar (üründe zaten varsa miktarları toplar), sonra [eskiId]'yi siler.
  void malzemeDegistirVeSil(int eskiId, int yeniId) => islem(() {
        final eski = malzeme(eskiId);
        final yeni = malzeme(yeniId);
        if (eski == null || yeni == null) throw Exception('Malzeme bulunamadı.');
        if (eski.birim != yeni.birim) throw Exception('Birimler farklı.');
        final satirlar = q('''
            SELECT r.id, r.urun_id, r.miktar, u.ad AS urun_ad FROM recete r JOIN urunler u ON u.id = r.urun_id
            WHERE r.malzeme_id = ?''', [eskiId]);
        for (final r in satirlar) {
          final mevcut = q('SELECT id FROM recete WHERE urun_id = ? AND malzeme_id = ?', [r['urun_id'], yeniId]).firstOrNull;
          if (mevcut != null) {
            x('UPDATE recete SET miktar = miktar + ? WHERE id = ?', [r['miktar'], mevcut['id']]);
            x('DELETE FROM recete WHERE id = ?', [r['id']]);
          } else {
            x('UPDATE recete SET malzeme_id = ? WHERE id = ?', [yeniId, r['id']]);
          }
          _log(r['urun_id'] as int, s(r['urun_ad']), 'Reçete: ${eski.ad}', 'Malzeme değiştirildi',
              '${eski.ad} · ${_n(d(r['miktar']))} ${eski.birim}', '${yeni.ad}${mevcut != null ? ' (mevcut miktara eklendi)' : ''}');
        }
        x('UPDATE sevkiyatlar SET malzeme_id = ? WHERE malzeme_id = ?', [yeniId, eskiId]);
        x('DELETE FROM malzemeler WHERE id = ?', [eskiId]);
      });

  List<String> _ayri(String kolon) =>
      q("SELECT DISTINCT $kolon AS v FROM malzemeler WHERE $kolon <> '' ORDER BY $kolon").map((r) => s(r['v'])).toList();
  List<String> malzemeGruplari() => _ayri('grup');
  List<String> malzemeFormlari() => _ayri('form');
  List<String> tedarikciler() => _ayri('tedarikci');
  List<String> menseler() => _ayri('mense');

  // ---------------------------------------------------------------- ürün
  static const _urunSql = '''
      SELECT u.*, g.ad AS sahip_ad,
             COALESCE((SELECT SUM(r.miktar) FROM recete r JOIN malzemeler m ON m.id = r.malzeme_id
                       WHERE r.urun_id = u.id AND m.birim = 'kg'), 0) AS net_kg,
             (SELECT COUNT(*) FROM recete r WHERE r.urun_id = u.id) AS satir,
             (SELECT GROUP_CONCAT(DISTINCT k.tur) FROM kaplamalar k WHERE k.urun_id = u.id) AS kaplama
      FROM urunler u LEFT JOIN gruplar g ON g.id = u.sahip_grup_id''';

  List<Urun> urunListe() => q('$_urunSql ORDER BY u.ad COLLATE NOCASE').map(Urun.fromRow).toList();

  Urun? urun(int id) {
    final r = q('$_urunSql WHERE u.id = ?', [id]);
    return r.isEmpty ? null : Urun.fromRow(r.first);
  }

  int urunKaydet(Urun u) {
    final sahip = u.ozel ? u.sahipGrupId : null;
    final p = [u.ad, u.tip, sahip, u.brut, u.gtip, u.notu, u.fire, u.tesisEf];
    if (u.id == null) {
      x('INSERT INTO urunler(ad, tip, sahip_grup_id, brut_kg, gtip, notu, fire, tesis_ef) VALUES (?,?,?,?,?,?,?,?)', p);
      final id = _sonId;
      _log(id, u.ad, 'Ürün', 'Oluşturuldu', null, null);
      return id;
    }
    final eski = urun(u.id!);
    x('UPDATE urunler SET ad=?, tip=?, sahip_grup_id=?, musteri_id=NULL, brut_kg=?, gtip=?, notu=?, fire=?, tesis_ef=? WHERE id=?', [...p, u.id]);
    if (eski != null) {
      void fark(String alan, String? a, String? b) {
        if ((a ?? '') != (b ?? '')) _log(u.id, u.ad, alan, 'Değiştirildi', a, b);
      }
      String? grupAd(int? id) => id == null ? null : q('SELECT ad FROM gruplar WHERE id=?', [id]).firstOrNull?['ad'] as String?;
      fark('Ürün adı', eski.ad, u.ad);
      fark('Tip', eski.tipAdi, u.tipAdi);
      fark('Sahip', grupAd(eski.ozel ? eski.sahipGrupId : null), grupAd(sahip));
      fark('Brüt kg', _n(eski.brut), _n(u.brut));
      fark('GTİP', eski.gtip, u.gtip);
      fark('Fire %', _n(eski.fire), _n(u.fire));
      fark('Tesis emisyonu', _n(eski.tesisEf), _n(u.tesisEf));
    }
    return u.id!;
  }

  void urunSil(int id) {
    final n = q('SELECT COUNT(*) AS n FROM sevkiyatlar WHERE urun_id = ?', [id]).first['n'] as int;
    if (n > 0) throw Exception('Bu ürünün $n satış (fatura) satırı var. Önce Satışlar ekranından onları sil.');
    final u = urun(id);
    x('DELETE FROM urunler WHERE id=?', [id]);
    _log(id, u?.ad ?? '', 'Ürün', 'Silindi', null, null);
  }

  int urunKopyala(int id, String yeniAd) => islem(() {
        x('''INSERT INTO urunler(ad, tip, sahip_grup_id, brut_kg, gtip, notu, fire, tesis_ef)
             SELECT ?, tip, sahip_grup_id, brut_kg, gtip, notu, fire, tesis_ef FROM urunler WHERE id=?''', [yeniAd, id]);
        final yeni = _sonId;
        _log(yeni, yeniAd, 'Ürün', 'Kopyalandı', null, 'Kaynak: ${urun(id)?.ad ?? ''}');
        x('INSERT INTO recete(urun_id, malzeme_id, miktar) SELECT ?, malzeme_id, miktar FROM recete WHERE urun_id=?', [yeni, id]);
        x('''INSERT INTO kaplamalar(urun_id, tur, malzeme, miktar_kg, alan_m2, kalinlik, renk, uygulayan, notu)
             SELECT ?, tur, malzeme, miktar_kg, alan_m2, kalinlik, renk, uygulayan, notu FROM kaplamalar WHERE urun_id=?''', [yeni, id]);
        return yeni;
      });

  List<ReceteSatir> recete(int urunId) => q('''
      SELECT r.id, r.malzeme_id, r.miktar, m.ad, m.grup, m.birim, m.fire AS malzeme_fire,
             c.kod AS cn_kod, c.aciklama AS cn_aciklama,
             COALESCE(m.ef_dogrudan, c.ef_dogrudan) AS ef_d, COALESCE(m.ef_dolayli, c.ef_dolayli) AS ef_i
      FROM recete r JOIN malzemeler m ON m.id = r.malzeme_id LEFT JOIN cn_kodlari c ON c.id = m.cn_id
      WHERE r.urun_id = ? ORDER BY m.grup, m.ad''', [urunId]).map(ReceteSatir.fromRow).toList();

  Satir? _receteBilgi(int receteId) => q('''
      SELECT r.urun_id, r.miktar, u.ad AS urun_ad, m.ad AS malzeme, m.birim
      FROM recete r JOIN urunler u ON u.id = r.urun_id JOIN malzemeler m ON m.id = r.malzeme_id
      WHERE r.id = ?''', [receteId]).firstOrNull;

  void receteEkle(int urunId, int malzemeId, double miktar) {
    x('INSERT INTO recete(urun_id, malzeme_id, miktar) VALUES (?,?,?)', [urunId, malzemeId, miktar]);
    final b = _receteBilgi(_sonId);
    if (b != null) _log(urunId, s(b['urun_ad']), 'Reçete: ${b['malzeme']}', 'Eklendi', null, '${_n(miktar)} ${b['birim']}');
  }

  void receteGuncelle(int id, double miktar) {
    final b = _receteBilgi(id);
    x('UPDATE recete SET miktar=? WHERE id=?', [miktar, id]);
    if (b != null && d(b['miktar']) != miktar) {
      _log(b['urun_id'] as int, s(b['urun_ad']), 'Reçete: ${b['malzeme']}', 'Miktar değişti',
          '${_n(d(b['miktar']))} ${b['birim']}', '${_n(miktar)} ${b['birim']}');
    }
  }

  void receteSil(int id) {
    final b = _receteBilgi(id);
    x('DELETE FROM recete WHERE id=?', [id]);
    if (b != null) {
      _log(b['urun_id'] as int, s(b['urun_ad']), 'Reçete: ${b['malzeme']}', 'Çıkarıldı', '${_n(d(b['miktar']))} ${b['birim']}', null);
    }
  }

  // ---------------------------------------------------------------- değişiklik geçmişi
  static String? _n(double? v) => v == null ? null : fmtK(v);

  static String get kullanici =>
      Platform.environment['USERNAME'] ?? Platform.environment['USER'] ?? 'kullanıcı';

  void _log(int? urunId, String urunAd, String konu, String islem, String? eski, String? yeni) {
    final n = DateTime.now();
    String i(int v) => v.toString().padLeft(2, '0');
    final zaman = '${n.year}-${i(n.month)}-${i(n.day)} ${i(n.hour)}:${i(n.minute)}:${i(n.second)}';
    x('INSERT INTO degisiklikler(zaman, kullanici, urun_id, urun_ad, konu, islem, eski, yeni) VALUES (?,?,?,?,?,?,?,?)',
        [zaman, kullanici, urunId, urunAd, konu, islem, eski, yeni]);
  }

  List<Satir> degisiklikler({int? urunId, int limit = 500}) => urunId == null
      ? q('SELECT * FROM degisiklikler ORDER BY id DESC LIMIT ?', [limit])
      : q('SELECT * FROM degisiklikler WHERE urun_id = ? ORDER BY id DESC LIMIT ?', [urunId, limit]);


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
    final urunAd = urun(k.urunId)?.ad ?? '';
    String ozet(Kaplama a) => [a.malzeme, if (a.miktarKg != null) '${_n(a.miktarKg)} kg', if (a.alanM2 != null) '${_n(a.alanM2)} m²', a.renk]
        .where((e) => e.isNotEmpty)
        .join(', ');
    if (k.id == null) {
      x('INSERT INTO kaplamalar(urun_id, tur, malzeme, miktar_kg, alan_m2, kalinlik, renk, uygulayan, notu) VALUES (?,?,?,?,?,?,?,?,?)', [k.urunId, ...p]);
      final id = _sonId;
      _log(k.urunId, urunAd, 'Kaplama: ${k.tur}', 'Eklendi', null, ozet(k));
      return id;
    }
    final eski = q('SELECT * FROM kaplamalar WHERE id=?', [k.id]).map(Kaplama.fromRow).firstOrNull;
    x('UPDATE kaplamalar SET tur=?, malzeme=?, miktar_kg=?, alan_m2=?, kalinlik=?, renk=?, uygulayan=?, notu=? WHERE id=?', [...p, k.id]);
    if (eski != null && ozet(eski) != ozet(k)) _log(k.urunId, urunAd, 'Kaplama: ${k.tur}', 'Değiştirildi', ozet(eski), ozet(k));
    return k.id!;
  }

  void kaplamaSil(int id) {
    final eski = q('SELECT * FROM kaplamalar WHERE id=?', [id]).map(Kaplama.fromRow).firstOrNull;
    x('DELETE FROM kaplamalar WHERE id=?', [id]);
    if (eski != null) _log(eski.urunId, urun(eski.urunId)?.ad ?? '', 'Kaplama: ${eski.tur}', 'Silindi', null, null);
  }

  List<String> _kapAyri(String kolon, List<String> varsayilan) {
    final r = q("SELECT DISTINCT $kolon AS v FROM kaplamalar WHERE $kolon <> ''").map((e) => s(e['v']));
    return {...varsayilan, ...r}.toList();
  }

  List<String> kaplamaTurleri() => _kapAyri('tur', kaplamaTurleriVarsayilan);
  List<String> kaplamaMalzemeleri() => _kapAyri('malzeme', kaplamaMalzemeleriVarsayilan);
  List<String> uygulayanlar() => _kapAyri('uygulayan', const ['Kendi tesis', 'Fason']);
  List<String> renkler() => _kapAyri('renk', const []);

  List<Satir> raporKaplama(int yil, [int? musteri]) => q('''
      ${_sv()}
      SELECT u.ad AS urun, COALESCE(mu.ad, '') AS musteri, COALESCE(sv.adet, 0) AS adet,
             k.tur AS tur, k.malzeme AS malzeme, k.renk AS renk, k.kalinlik AS kalinlik, k.uygulayan AS uygulayan,
             k.miktar_kg AS kg_birim, k.miktar_kg * COALESCE(sv.adet, 0) AS kg_toplam,
             k.alan_m2 AS m2_birim, k.alan_m2 * COALESCE(sv.adet, 0) AS m2_toplam
      FROM kaplamalar k
      JOIN urunler u ON u.id = k.urun_id
      LEFT JOIN sv ON sv.urun_id = u.id
      LEFT JOIN musteriler mu ON mu.id = sv.musteri_id
      WHERE 1 = 1${_musteriKosulu(musteri)}
      ORDER BY u.ad COLLATE NOCASE, k.tur''', [yil]);

  List<Satir> raporKaplamaOzet(int yil, [int? musteri]) => q('''
      SELECT k.tur AS tur, k.malzeme AS malzeme, COUNT(DISTINCT u.id) AS urun_sayisi,
             SUM(k.miktar_kg * sv.adet) AS kg_toplam, SUM(k.alan_m2 * sv.adet) AS m2_toplam
      FROM kaplamalar k
      JOIN urunler u ON u.id = k.urun_id
      JOIN (${_svIc()}) sv ON sv.urun_id = u.id
      WHERE 1 = 1${_musteriKosulu(musteri)}
      GROUP BY k.tur, k.malzeme
      ORDER BY k.tur, k.malzeme''', [yil]);

  // ---------------------------------------------------------------- satış (fatura bazında)
  static const _sevkSql = '''
      SELECT sv.*, u.ad AS urun_ad, u.tip AS urun_tip, u.sahip_grup_id AS sahip_grup_id, gs.ad AS sahip_ad,
             ml.ad AS malzeme_ad, ml.birim AS malzeme_birim, ml.fire AS malzeme_fire,
             mu.ad AS musteri_ad, mu.grup_id AS musteri_grup_id, g.ad AS grup_ad
      FROM sevkiyatlar sv
      LEFT JOIN urunler u ON u.id = sv.urun_id
      LEFT JOIN malzemeler ml ON ml.id = sv.malzeme_id
      LEFT JOIN musteriler mu ON mu.id = sv.musteri_id
      LEFT JOIN gruplar g ON g.id = mu.grup_id
      LEFT JOIN gruplar gs ON gs.id = u.sahip_grup_id''';

  /// Satış satırları, yeniden eskiye. Filtreler isteğe bağlı.
  List<Sevkiyat> sevkiyatListe({int? yil, int? musteri, int? urun, int? malzeme}) {
    final kosul = <String>[];
    final p = <Object?>[];
    if (yil != null) {
      kosul.add('CAST(substr(sv.tarih, 1, 4) AS INTEGER) = ?');
      p.add(yil);
    }
    if (musteri != null) {
      kosul.add(musteri == -1 ? 'sv.musteri_id IS NULL' : 'sv.musteri_id = ?');
      if (musteri != -1) p.add(musteri);
    }
    if (urun != null) {
      kosul.add('sv.urun_id = ?');
      p.add(urun);
    }
    if (malzeme != null) {
      kosul.add('sv.malzeme_id = ?');
      p.add(malzeme);
    }
    final w = kosul.isEmpty ? '' : ' WHERE ${kosul.join(' AND ')}';
    return q('$_sevkSql$w ORDER BY sv.tarih DESC, sv.fatura DESC, sv.id DESC', p).map(Sevkiyat.fromRow).toList();
  }

  int sevkiyatKaydet(Sevkiyat v) {
    final p = [v.tarih, v.musteriId, v.urunId, v.malzemeId, v.islenmis ? 1 : 0, v.adet, v.fatura, v.notu];
    if (v.id == null) {
      x('INSERT INTO sevkiyatlar(tarih, musteri_id, urun_id, malzeme_id, islenmis, adet, fatura, notu) VALUES (?,?,?,?,?,?,?,?)', p);
      return _sonId;
    }
    x('UPDATE sevkiyatlar SET tarih=?, musteri_id=?, urun_id=?, malzeme_id=?, islenmis=?, adet=?, fatura=?, notu=? WHERE id=?', [...p, v.id]);
    return v.id!;
  }

  void sevkiyatSil(int id) => x('DELETE FROM sevkiyatlar WHERE id=?', [id]);

  /// Ürünün bir yıldaki toplam satış adedi (tüm firmalar).
  double? satisAdet(int urunId, int yil) {
    final r = q('SELECT SUM(adet) AS a FROM sevkiyatlar WHERE urun_id = ? AND CAST(substr(tarih, 1, 4) AS INTEGER) = ?',
        [urunId, yil]).first;
    return dN(r['a']);
  }

  List<int> yillar() => q('SELECT DISTINCT CAST(substr(tarih, 1, 4) AS INTEGER) AS y FROM sevkiyatlar ORDER BY y')
      .map((r) => r['y'] as int)
      .toList();

  List<String> faturalar() =>
      q("SELECT fatura FROM sevkiyatlar WHERE fatura <> '' GROUP BY fatura ORDER BY MAX(id) DESC LIMIT 30").map((r) => s(r['fatura'])).toList();

  List<Satir> tumSevkiyatlar() => q('''
      SELECT sv.tarih, sv.fatura, COALESCE(mu.ad, '') AS firma, COALESCE(g.ad, '') AS grup,
             COALESCE(u.ad, ml.ad) AS urun,
             CASE WHEN sv.malzeme_id IS NOT NULL THEN (CASE WHEN sv.islenmis = 1 THEN 'Malzeme (işlenmiş)' ELSE 'Malzeme (hammadde)' END)
                  WHEN u.tip = 'ozel' THEN 'Özel ürün' ELSE 'OEM ürün' END AS tip,
             sv.adet, CASE WHEN sv.malzeme_id IS NOT NULL THEN ml.birim ELSE 'adet' END AS birim, sv.notu
      FROM sevkiyatlar sv LEFT JOIN urunler u ON u.id = sv.urun_id LEFT JOIN malzemeler ml ON ml.id = sv.malzeme_id
      LEFT JOIN musteriler mu ON mu.id = sv.musteri_id LEFT JOIN gruplar g ON g.id = mu.grup_id
      ORDER BY sv.tarih, sv.fatura, urun''');

  // ---------------------------------------------------------------- raporlar
  /// Tüm raporların dayandığı satır düzeyi veri: reçete satırı × yıllık adet, fire ve emisyon faktörüyle.
  /// net_miktar / brut_miktar: 1 ürün için; brut = net × (1 + fire/100). fire: ürün > malzeme > 0.
  /// ef_d / ef_i: tCO2e / ton malzeme; malzeme kartındaki değer CN kodundakini ezer.
  /// Yılın satışları, ürün × firma bazında toplanmış.
  static String _svIc() =>
      'SELECT urun_id, musteri_id, SUM(adet) AS adet FROM sevkiyatlar WHERE urun_id IS NOT NULL AND CAST(substr(tarih, 1, 4) AS INTEGER) = ? GROUP BY urun_id, musteri_id';
  static String _sv() => 'WITH sv AS (${_svIc()})';

  /// Rapor tabanı. Ürün satışları reçeteye açılır; malzeme satışları (kg vb.) doğrudan kendi satırıdır:
  /// net_miktar = 1 (birim başına), adet = satılan miktar, urun_id = -(malzeme_id × 2 + işlenmiş) ile ayrışır.
  /// Tek parametre: yıl.
  static String _sat(int? musteri) => '''
      WITH prm AS (SELECT ? AS yil),
      sv AS (
        SELECT urun_id, musteri_id, SUM(adet) AS adet FROM sevkiyatlar
        WHERE urun_id IS NOT NULL AND CAST(substr(tarih, 1, 4) AS INTEGER) = (SELECT yil FROM prm)
        GROUP BY urun_id, musteri_id
      ),
      svm AS (
        SELECT malzeme_id, musteri_id, islenmis, SUM(adet) AS adet FROM sevkiyatlar
        WHERE malzeme_id IS NOT NULL AND CAST(substr(tarih, 1, 4) AS INTEGER) = (SELECT yil FROM prm)
        GROUP BY malzeme_id, musteri_id, islenmis
      ),
      sat AS (
        SELECT u.id AS urun_id, u.ad AS urun, u.gtip AS gtip, u.brut_kg AS brut_kg, u.tesis_ef AS tesis_ef,
               sv.musteri_id AS musteri_id, COALESCE(mu.ad, '') AS musteri, COALESCE(mu.ulke, '') AS ulke,
               COALESCE(mg.ad, '') AS musteri_grup, u.tip AS tip, COALESCE(gs.ad, '') AS sahip,
               m.id AS malzeme_id, m.ad AS malzeme, m.grup AS grup, m.birim AS birim,
               m.tedarikci AS tedarikci, m.mense AS mense,
               c.id AS cn_id, COALESCE(c.kod, '') AS cn, COALESCE(c.aciklama, 'CN tanımsız') AS cn_aciklama,
               c.cbam_kapsami AS kapsam_kod, c.onaylandi AS onay_kod,
               r.miktar AS net_miktar,
               COALESCE(u.fire, m.fire, 0) AS fire,
               r.miktar * (1 + COALESCE(u.fire, m.fire, 0) / 100.0) AS brut_miktar,
               COALESCE(m.ef_dogrudan, c.ef_dogrudan) AS ef_d,
               COALESCE(m.ef_dolayli, c.ef_dolayli) AS ef_i,
               $_efKaynakSql AS ef_kaynak,
               COALESCE(sv.adet, 0) AS adet
        FROM recete r
        JOIN urunler u ON u.id = r.urun_id
        JOIN malzemeler m ON m.id = r.malzeme_id
        LEFT JOIN cn_kodlari c ON c.id = m.cn_id
        LEFT JOIN sv ON sv.urun_id = u.id
        LEFT JOIN musteriler mu ON mu.id = sv.musteri_id
        LEFT JOIN gruplar mg ON mg.id = mu.grup_id
        LEFT JOIN gruplar gs ON gs.id = u.sahip_grup_id
        WHERE 1 = 1${_musteriKosulu(musteri)}
        UNION ALL
        SELECT -(m.id * 2 + svm.islenmis) AS urun_id,
               '[Malzeme] ' || m.ad || CASE WHEN svm.islenmis = 1 THEN ' (işlenmiş)' ELSE '' END AS urun,
               COALESCE(c.kod, '') AS gtip, NULL AS brut_kg, NULL AS tesis_ef,
               svm.musteri_id AS musteri_id, COALESCE(mu.ad, '') AS musteri, COALESCE(mu.ulke, '') AS ulke,
               COALESCE(mg.ad, '') AS musteri_grup, 'malzeme' AS tip, '' AS sahip,
               m.id AS malzeme_id, m.ad AS malzeme, m.grup AS grup, m.birim AS birim,
               m.tedarikci AS tedarikci, m.mense AS mense,
               c.id AS cn_id, COALESCE(c.kod, '') AS cn, COALESCE(c.aciklama, 'CN tanımsız') AS cn_aciklama,
               c.cbam_kapsami AS kapsam_kod, c.onaylandi AS onay_kod,
               1.0 AS net_miktar,
               CASE WHEN svm.islenmis = 1 THEN COALESCE(m.fire, 0) ELSE 0 END AS fire,
               1.0 + (CASE WHEN svm.islenmis = 1 THEN COALESCE(m.fire, 0) ELSE 0 END) / 100.0 AS brut_miktar,
               COALESCE(m.ef_dogrudan, c.ef_dogrudan) AS ef_d,
               COALESCE(m.ef_dolayli, c.ef_dolayli) AS ef_i,
               $_efKaynakSql AS ef_kaynak,
               svm.adet AS adet
        FROM svm
        JOIN malzemeler m ON m.id = svm.malzeme_id
        LEFT JOIN cn_kodlari c ON c.id = m.cn_id
        LEFT JOIN musteriler mu ON mu.id = svm.musteri_id
        LEFT JOIN gruplar mg ON mg.id = mu.grup_id
        WHERE 1 = 1${_musteriKosuluMalzeme(musteri)}
      ),
      sat2 AS (
        SELECT *,
               CASE WHEN kapsam_kod = 1 THEN 'Evet' WHEN cn_id IS NULL THEN '?' ELSE 'Hayır' END AS kapsam,
               CASE WHEN birim = 'kg' THEN brut_miktar / 1000.0 * ef_d END AS em_d,
               CASE WHEN birim = 'kg' THEN brut_miktar / 1000.0 * ef_i END AS em_i,
               CASE WHEN birim = 'kg' AND kapsam_kod = 1 AND ef_d IS NULL THEN 1 ELSE 0 END AS ef_eksik
        FROM sat
      )''';

  /// Ürün başına CN kırılımı: 1 ürün için net/brüt tüketim ve yıllık toplam.
  List<Satir> raporUrunCn(int yil, [int? musteri]) => q('''${_sat(musteri)}
      SELECT urun, musteri, gtip, adet, cn, cn_aciklama, kapsam, birim,
             SUM(net_miktar) AS birim_miktar, SUM(brut_miktar) AS birim_brut,
             SUM(net_miktar) * adet AS toplam, SUM(brut_miktar) * adet AS toplam_brut
      FROM sat2
      GROUP BY urun_id, musteri_id, cn_id, birim
      ORDER BY urun COLLATE NOCASE, musteri, cn''', [yil]);

  /// Ürün başına malzeme kırılımı (en ayrıntılı seviye).
  List<Satir> raporUrunMalzeme(int yil, [int? musteri]) => q('''${_sat(musteri)}
      SELECT urun, musteri, adet, malzeme, grup, cn, birim, fire,
             net_miktar AS birim_miktar, brut_miktar AS birim_brut,
             net_miktar * adet AS toplam, brut_miktar * adet AS toplam_brut,
             ef_d, ef_i, ef_kaynak, em_d * 1000 AS em_d_kg, em_i * 1000 AS em_i_kg,
             em_d * adet AS em_d_yil, em_i * adet AS em_i_yil,
             tedarikci, mense
      FROM sat2
      ORDER BY urun COLLATE NOCASE, grup, malzeme''', [yil]);

  List<Satir> raporCnOzet(int yil, [int? musteri]) => q('''${_sat(musteri)}
      SELECT cn, cn_aciklama AS aciklama, kapsam, CASE WHEN onay_kod = 1 THEN 'Evet' ELSE 'Hayır' END AS onay,
             birim, COUNT(DISTINCT urun_id) AS urun_sayisi,
             SUM(net_miktar * adet) AS toplam, SUM(brut_miktar * adet) AS toplam_brut,
             SUM(brut_miktar * adet) / 1000.0 AS ton,
             SUM(em_d * adet) AS em_d, SUM(em_i * adet) AS em_i
      FROM sat2 WHERE adet > 0
      GROUP BY cn_id, birim
      ORDER BY cn''', [yil]);

  List<Satir> raporMusteriCn(int yil, [int? musteri]) => q('''${_sat(musteri)}
      SELECT CASE WHEN musteri = '' THEN '(firma belirtilmemiş)' ELSE musteri END AS musteri, cn, cn_aciklama AS aciklama, birim,
             SUM(net_miktar * adet) AS toplam, SUM(brut_miktar * adet) AS toplam_brut,
             SUM(brut_miktar * adet) / 1000.0 AS ton, SUM(em_d * adet) AS em_d, SUM(em_i * adet) AS em_i
      FROM sat2 WHERE adet > 0
      GROUP BY musteri_id, cn_id, birim
      ORDER BY musteri, cn''', [yil]);

  /// Ürün başına gömülü emisyon. Birimler: kg ve kgCO2e (1 ürün), tCO2e (yıllık), tCO2e/t ürün (SEE).
  /// Ürün kütlesi = reçetedeki kg malzemelerin net toplamı.
  List<Satir> raporEmisyon(int yil, [int? musteri]) => q('''${_sat(musteri)},
      urn AS (
        SELECT urun_id, musteri_id, urun, musteri, gtip, adet, tesis_ef,
               SUM(CASE WHEN birim = 'kg' THEN net_miktar ELSE 0 END) AS net_kg,
               SUM(CASE WHEN birim = 'kg' THEN brut_miktar ELSE 0 END) AS brut_tuketim_kg,
               SUM(CASE WHEN birim = 'kg' AND kapsam_kod = 1 THEN brut_miktar ELSE 0 END) AS kapsam_kg,
               COALESCE(SUM(em_d), 0) AS oncul_d_t,
               COALESCE(SUM(em_i), 0) AS oncul_i_t,
               SUM(ef_eksik) AS eksik
        FROM sat2 GROUP BY urun_id, musteri_id
      )
      SELECT urun_id, musteri_id, urun, musteri, gtip, adet, net_kg, brut_tuketim_kg, kapsam_kg,
             oncul_d_t * 1000 AS oncul_d_kg,
             oncul_i_t * 1000 AS oncul_i_kg,
             COALESCE(net_kg / 1000.0 * tesis_ef, 0) * 1000 AS tesis_kg,
             (oncul_d_t + COALESCE(net_kg / 1000.0 * tesis_ef, 0)) * 1000 AS toplam_d_kg,
             CASE WHEN net_kg > 0 THEN (oncul_d_t + COALESCE(net_kg / 1000.0 * tesis_ef, 0)) / (net_kg / 1000.0) END AS see_d,
             CASE WHEN net_kg > 0 THEN oncul_i_t / (net_kg / 1000.0) END AS see_i,
             (oncul_d_t + COALESCE(net_kg / 1000.0 * tesis_ef, 0)) * adet AS yil_d_t,
             oncul_i_t * adet AS yil_i_t,
             net_kg * adet / 1000.0 AS yil_ton,
             eksik
      FROM urn
      ORDER BY urun COLLATE NOCASE, musteri''', [yil]);

  /// Tek ürünün 1 adedi için emisyon özeti (ürün sayfası).
  Satir? urunEmisyon(int urunId, int yil) => raporEmisyon(yil).where((r) => r['urun_id'] == urunId).firstOrNull;

  /// Özet panosu verileri.
  Satir panoOzet(int yil) {
    final r = q('''${_sat(null)}
      SELECT COALESCE(SUM(CASE WHEN birim = 'kg' THEN brut_miktar * adet END), 0) / 1000.0 AS ton,
             COALESCE(SUM(CASE WHEN birim = 'kg' AND kapsam_kod = 1 THEN brut_miktar * adet END), 0) / 1000.0 AS ton_kapsam,
             COALESCE(SUM(CASE WHEN birim = 'kg' AND (kapsam_kod IS NULL OR kapsam_kod <> 1) THEN brut_miktar * adet END), 0) / 1000.0 AS ton_disi,
             COALESCE(SUM(em_d * adet), 0) AS em_d, COALESCE(SUM(em_i * adet), 0) AS em_i,
             COALESCE(SUM(CASE WHEN birim = 'kg' AND kapsam_kod = 1 AND ef_d IS NOT NULL THEN brut_miktar * adet END), 0) / 1000.0 AS ton_ef_var,
             COUNT(DISTINCT CASE WHEN adet > 0 THEN urun_id END) AS urun_sayisi
      FROM sat2''', [yil]).first;
    final a = q('SELECT COALESCE(SUM(adet), 0) AS adet FROM sevkiyatlar WHERE CAST(substr(tarih, 1, 4) AS INTEGER) = ?', [yil]).first;
    final tesis = q('''
      SELECT COALESCE(SUM(t.net_kg / 1000.0 * u.tesis_ef * s.adet), 0) AS em
      FROM urunler u JOIN (${_svIc()}) s ON s.urun_id = u.id
      JOIN (SELECT r.urun_id, SUM(r.miktar) AS net_kg FROM recete r JOIN malzemeler m ON m.id = r.malzeme_id
            WHERE m.birim = 'kg' GROUP BY r.urun_id) t ON t.urun_id = u.id
      WHERE u.tesis_ef IS NOT NULL''', [yil]).first;
    return {...r, 'adet': a['adet'], 'em_tesis': tesis['em']};
  }

  List<Satir> panoEnBuyukCn(int yil, {int limit = 5}) => q('''${_sat(null)}
      SELECT cn, cn_aciklama, kapsam, SUM(brut_miktar * adet) / 1000.0 AS ton
      FROM sat2 WHERE birim = 'kg' AND adet > 0
      GROUP BY cn_id ORDER BY ton DESC LIMIT $limit''', [yil]);

  List<Satir> panoMusteriler(int yil, {int limit = 5}) => q('''${_sat(null)}
      SELECT CASE WHEN musteri = '' THEN '(firma belirtilmemiş)' ELSE musteri END AS musteri,
             SUM(CASE WHEN birim = 'kg' THEN brut_miktar * adet ELSE 0 END) / 1000.0 AS ton,
             COALESCE(SUM(em_d * adet), 0) AS em_d
      FROM sat2 WHERE adet > 0
      GROUP BY musteri_id ORDER BY ton DESC LIMIT $limit''', [yil]);

  List<Satir> tumReceteler() => q('''
      SELECT u.ad AS urun, CASE WHEN u.tip = 'ozel' THEN 'Özel' ELSE 'OEM' END AS tip, COALESCE(g.ad, '') AS sahip,
             u.brut_kg AS brut, m.ad AS malzeme, m.grup AS grup,
             COALESCE(c.kod, '') AS cn, m.birim AS birim, r.miktar AS miktar
      FROM recete r JOIN urunler u ON u.id = r.urun_id JOIN malzemeler m ON m.id = r.malzeme_id
      LEFT JOIN cn_kodlari c ON c.id = m.cn_id LEFT JOIN gruplar g ON g.id = u.sahip_grup_id
      ORDER BY u.ad COLLATE NOCASE, m.grup, m.ad''');

  static const _efKaynakSql = '''
               CASE WHEN m.ef_dogrudan IS NOT NULL OR m.ef_dolayli IS NOT NULL THEN COALESCE(NULLIF(m.ef_kaynak, ''), 'Malzeme kartı')
                    WHEN c.ef_dogrudan IS NOT NULL OR c.ef_dolayli IS NOT NULL THEN COALESCE(NULLIF(c.ef_kaynak, ''), 'CN kodu')
                    ELSE '' END''';

  static String _musteriKosuluMalzeme(int? musteri) =>
      musteri == null ? '' : (musteri == -1 ? ' AND svm.musteri_id IS NULL' : ' AND svm.musteri_id = $musteri');

  /// Rapor filtresi (firma): null = tümü, -1 = firması belirtilmemiş satışlar. (int, SQL'e güvenle eklenir.)
  static String _musteriKosulu(int? musteri) => musteri == null
      ? ''
      : (musteri == -1 ? ' AND sv.urun_id IS NOT NULL AND sv.musteri_id IS NULL' : ' AND sv.musteri_id = $musteri');

  List<Satir> uyarilar(int yil, [int? musteri]) {
    final sonuc = <Satir>[];
    void ekle(String tur, String kayit, String detay) => sonuc.add({'tur': tur, 'kayit': kayit, 'detay': detay});

    final yilSatis = sevkiyatListe(yil: yil, musteri: musteri);
    final satilan = yilSatis.map((v) => v.urunId).whereType<int>().toSet();
    final urunler = musteri == null ? urunListe() : urunListe().where((u) => satilan.contains(u.id)).toList();
    final tabanAd = <String, List<String>>{};
    for (final u in urunler) {
      if (u.satir == 0) ekle('Reçete boş', u.ad, 'Ürünün malzeme reçetesi girilmemiş.');
      if (u.brut == null) ekle('Brüt ağırlık yok', u.ad, 'Brüt kg girilmemiş.');
      if (u.netBruttenBuyuk) {
        ekle('Net > brüt', u.ad, 'Net ${fmtK(u.netKg)} kg, brüt ${fmtK(u.brut)} kg (fark ${fmtK(u.netKg - u.brut!)} kg).');
      }
      if (u.ozel && u.sahipGrupId == null) ekle('Özel ürünün sahibi yok', u.ad, 'Ürün kartında sahip grubu seç.');
      final taban = u.ad.replaceAll(RegExp(r' \(\d+\)$'), '');
      tabanAd.putIfAbsent(taban, () => []).add(u.ad);
    }
    for (final v in yilSatis) {
      final yer = '${tarihGoster(v.tarih)} · fatura ${v.fatura.isEmpty ? '—' : v.fatura}';
      if (v.musteriId == null) ekle('Firma belirtilmemiş', v.kalemAd, '$yer · ${fmtK(v.adet)} ${v.birim}');
      if (v.yanlisFirma) {
        ekle('Özel ürün başka firmada', v.kalemAd, '$yer · ürün ${v.sahipAd ?? '?'} grubunun, satış ${v.musteriAd ?? '?'} firmasına.');
      }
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
    for (final r in q('''${_sat(musteri)}
        SELECT malzeme, cn, COUNT(DISTINCT urun_id) AS n FROM sat2 WHERE ef_eksik = 1 GROUP BY malzeme_id ORDER BY malzeme''', [yil])) {
      ekle('Emisyon değeri yok', s(r['malzeme']),
          'CBAM kapsamında (CN ${cnFmt(r['cn'])}), ${r['n']} üründe kullanılıyor; malzeme kartına ya da CN koduna değer gir.');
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
