import 'package:flutter/material.dart';

// ------------------------------------------------------------------ durum renkleri
// Açık ve koyu temada okunabilen orta tonlar.
const kRenkHata = Color(0xFFE5534B);
const kRenkBasari = Color(0xFF2EAD5F);
const kRenkUyari = Color(0xFFE08A1E);

// ------------------------------------------------------------------ koyu tema paleti
// Koyu petrol mavisi zemin, koyu kartlar, turkuaz hap düğmeler, sarı vurgu.
class KoyuRenk {
  static const zeminUst = Color(0xFF1E3C4A);
  static const zeminAlt = Color(0xFF132A35);
  static const zemin = Color(0xFF183340);
  static const kart = Color(0xFF12252F);
  static const kartAcik = Color(0xFF16303C);
  static const kenar = Color(0xFF29444F);
  static const metin = Color(0xFFE6EDF0);
  static const metin2 = Color(0xFFA3B4BC);
  static const dugme = Color(0xFF235869);
  static const dugmeMetin = Color(0xFFE3F1F5);
  static const turkuaz = Color(0xFF6CC6D6);
  static const sari = Color(0xFFF2C230);
  static const turuncu = Color(0xFFF47B2A);
}

/// Seçili tema modu (Ayarlar'da saklanır).
final ValueNotifier<ThemeMode> temaModu = ValueNotifier<ThemeMode>(ThemeMode.dark);

ThemeData acikTema() => _tema(ColorScheme.fromSeed(seedColor: const Color(0xFF34557A)));

ThemeData koyuTema() => _tema(const ColorScheme(
      brightness: Brightness.dark,
      primary: KoyuRenk.turkuaz,
      onPrimary: Color(0xFF0B222C),
      primaryContainer: KoyuRenk.dugme,
      onPrimaryContainer: KoyuRenk.dugmeMetin,
      secondary: KoyuRenk.sari,
      onSecondary: Color(0xFF231B00),
      secondaryContainer: Color(0xFF24505F),
      onSecondaryContainer: KoyuRenk.dugmeMetin,
      tertiary: KoyuRenk.turuncu,
      onTertiary: Color(0xFF2A1200),
      error: Color(0xFFFF8A80),
      onError: Color(0xFF3B0A08),
      errorContainer: Color(0xFF5A2326),
      onErrorContainer: Color(0xFFFFDAD6),
      surface: KoyuRenk.zemin,
      onSurface: KoyuRenk.metin,
      onSurfaceVariant: KoyuRenk.metin2,
      surfaceContainerLowest: KoyuRenk.kart,
      surfaceContainerLow: KoyuRenk.kartAcik,
      surfaceContainer: Color(0xFF1B3846),
      surfaceContainerHigh: Color(0xFF21404F),
      surfaceContainerHighest: Color(0xFF274959),
      outline: Color(0xFF55707D),
      outlineVariant: KoyuRenk.kenar,
      inverseSurface: KoyuRenk.metin,
      onInverseSurface: KoyuRenk.kart,
      inversePrimary: KoyuRenk.dugme,
    ));

ThemeData _tema(ColorScheme cs) {
  final koyu = cs.brightness == Brightness.dark;
  final base = ThemeData(useMaterial3: true, colorScheme: cs, visualDensity: VisualDensity.compact);
  final t = base.textTheme.apply(bodyColor: cs.onSurface, displayColor: cs.onSurface);
  final yazi = t.copyWith(
    titleLarge: t.titleLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
    titleMedium: t.titleMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
    titleSmall: t.titleSmall?.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600),
    bodyLarge: t.bodyLarge?.copyWith(fontSize: 14),
    bodyMedium: t.bodyMedium?.copyWith(fontSize: 13),
    bodySmall: t.bodySmall?.copyWith(fontSize: 12, color: cs.onSurfaceVariant),
    labelLarge: t.labelLarge?.copyWith(fontSize: 13),
  );
  final kenar = OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: cs.outlineVariant));
  const hap = StadiumBorder();
  const butonDolgu = EdgeInsets.symmetric(horizontal: 18, vertical: 13);
  final dugmeArka = koyu ? KoyuRenk.dugme : cs.primary;
  final dugmeOn = koyu ? KoyuRenk.dugmeMetin : cs.onPrimary;

  return base.copyWith(
    textTheme: yazi,
    scaffoldBackgroundColor: cs.surface,
    dividerTheme: DividerThemeData(color: cs.outlineVariant, space: 1, thickness: 1),
    iconTheme: IconThemeData(color: cs.onSurfaceVariant),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: koyu ? KoyuRenk.kart : cs.surfaceContainerLowest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: kenar,
      enabledBorder: kenar,
      focusedBorder: kenar.copyWith(borderSide: BorderSide(color: cs.primary, width: 1.4)),
      labelStyle: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
      hintStyle: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
      prefixIconColor: cs.onSurfaceVariant,
      suffixIconColor: cs.onSurfaceVariant,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: dugmeArka,
        foregroundColor: dugmeOn,
        padding: butonDolgu,
        shape: hap,
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: koyu ? KoyuRenk.metin : cs.primary,
        side: BorderSide(color: cs.outline),
        padding: butonDolgu,
        shape: hap,
        textStyle: const TextStyle(fontSize: 13),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: hap, textStyle: const TextStyle(fontSize: 13)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? (koyu ? KoyuRenk.sari : cs.secondaryContainer) : (koyu ? KoyuRenk.kart : null)),
        foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? (koyu ? const Color(0xFF231B00) : cs.onSecondaryContainer) : cs.onSurface),
        side: WidgetStatePropertyAll(BorderSide(color: cs.outlineVariant)),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
      ),
    ),
    listTileTheme: ListTileThemeData(
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      textColor: cs.onSurface,
      iconColor: cs.onSurfaceVariant,
      selectedColor: cs.onSecondaryContainer,
      selectedTileColor: cs.secondaryContainer,
    ),
    dataTableTheme: DataTableThemeData(
      headingRowHeight: 36,
      dataRowMinHeight: 32,
      dataRowMaxHeight: 42,
      horizontalMargin: 14,
      columnSpacing: 20,
      dividerThickness: 0.6,
      headingRowColor: WidgetStatePropertyAll(cs.surfaceContainerLow),
      headingTextStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant),
      dataTextStyle: TextStyle(fontSize: 13, color: cs.onSurface),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: koyu ? Colors.transparent : cs.surfaceContainerLow,
      indicatorColor: cs.secondaryContainer,
      labelType: NavigationRailLabelType.all,
      minWidth: 84,
      selectedIconTheme: IconThemeData(color: cs.onSecondaryContainer, size: 22),
      unselectedIconTheme: IconThemeData(color: cs.onSurfaceVariant, size: 22),
      selectedLabelTextStyle: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: cs.onSurface),
      unselectedLabelTextStyle: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: koyu ? KoyuRenk.kartAcik : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: cs.outlineVariant)),
    ),
    chipTheme: base.chipTheme.copyWith(
      labelStyle: const TextStyle(fontSize: 12),
      side: BorderSide(color: cs.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      width: 520,
      backgroundColor: koyu ? KoyuRenk.kartAcik : null,
      contentTextStyle: koyu ? const TextStyle(color: KoyuRenk.metin) : null,
    ),
    tooltipTheme: const TooltipThemeData(waitDuration: Duration(milliseconds: 400)),
  );
}

/// Koyu temada zemin degradesi (açık temada düz renk).
BoxDecoration zeminDekorasyonu(BuildContext context) {
  final tema = Theme.of(context);
  if (tema.brightness == Brightness.dark) {
    return const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [KoyuRenk.zeminUst, KoyuRenk.zeminAlt],
      ),
    );
  }
  return BoxDecoration(color: tema.colorScheme.surface);
}
