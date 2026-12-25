/// Sayı okuma/biçimlendirme yardımcıları (Türkçe: ondalık virgül, binlik nokta).

double? sayiOku(String metin) {
  var t = metin.trim().replaceAll(' ', '');
  if (t.isEmpty) return null;
  if (t.contains(',') && t.contains('.')) {
    t = t.replaceAll('.', '').replaceAll(',', '.');
  } else {
    t = t.replaceAll(',', '.');
  }
  return double.tryParse(t);
}

/// Sabit ondalıklı biçim: 1234.5 -> "1.234,50"
String fmt(num? v, [int ondalik = 2]) {
  if (v == null) return '';
  final negatif = v < 0;
  final s = v.abs().toStringAsFixed(ondalik);
  final parca = s.split('.');
  final tam = parca[0];
  final b = StringBuffer();
  for (var i = 0; i < tam.length; i++) {
    if (i > 0 && (tam.length - i) % 3 == 0) b.write('.');
    b.write(tam[i]);
  }
  var sonuc = b.toString();
  if (ondalik > 0) sonuc = '$sonuc,${parca[1]}';
  return negatif ? '-$sonuc' : sonuc;
}

/// Gereksiz sıfırları atan biçim (en fazla 4 ondalık): 2.10 -> "2,1"
String fmtK(num? v) {
  if (v == null) return '';
  var s = fmt(v, 4);
  if (s.contains(',')) {
    s = s.replaceAll(RegExp(r'0+$'), '');
    if (s.endsWith(',')) s = s.substring(0, s.length - 1);
  }
  return s;
}

/// "76061293" -> "7606 12 93"
String cnFmt(Object? kod) {
  final k = kod?.toString() ?? '';
  if (k.length == 8) return '${k.substring(0, 4)} ${k.substring(4, 6)} ${k.substring(6)}';
  return k;
}

String cnNormal(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

String zamanDamgasi() {
  final n = DateTime.now();
  String i(int v) => v.toString().padLeft(2, '0');
  return '${n.year}${i(n.month)}${i(n.day)}_${i(n.hour)}${i(n.minute)}';
}

double d(Object? v) => v == null ? 0 : (v as num).toDouble();
double? dN(Object? v) => v == null ? null : (v as num).toDouble();
String s(Object? v) => v?.toString() ?? '';

// ------------------------------------------------------------------ tarih (veritabanında YYYY-MM-DD)
String _iki(int v) => v.toString().padLeft(2, '0');

String tarihIso(DateTime t) => '${t.year}-${_iki(t.month)}-${_iki(t.day)}';

/// "2025-03-14" -> "14.03.2025"
String tarihGoster(String iso) {
  final p = iso.split('-');
  return p.length == 3 ? '${p[2]}.${p[1]}.${p[0]}' : iso;
}

/// "14.03.2025", "14.3.25", "14/03/2025" ya da "2025-03-14" -> "2025-03-14". Geçersizse null.
String? tarihOku(String metin) {
  final t = metin.trim();
  if (t.isEmpty) return null;
  final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(t);
  int? g, a, y;
  if (iso != null) {
    y = int.parse(iso.group(1)!);
    a = int.parse(iso.group(2)!);
    g = int.parse(iso.group(3)!);
  } else {
    final m = RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{2,4})$').firstMatch(t);
    if (m == null) return null;
    g = int.parse(m.group(1)!);
    a = int.parse(m.group(2)!);
    y = int.parse(m.group(3)!);
    if (y < 100) y += 2000;
  }
  final dt = DateTime(y, a, g);
  if (dt.year != y || dt.month != a || dt.day != g) return null; // 31.02 gibi
  return tarihIso(dt);
}

DateTime? tarihDt(String iso) => DateTime.tryParse(iso);

/// Tablo sütunu biçimi olarak kullanılabilen fmtK (Object? alır).
String fmtKO(Object? v) => v is num ? fmtK(v) : '';
