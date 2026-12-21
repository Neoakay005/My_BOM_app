import 'package:flutter/material.dart';

/// Sade, kompakt masaüstü teması.
ThemeData uygulamaTemasi() {
  final cs = ColorScheme.fromSeed(seedColor: const Color(0xFF34557A));
  final base = ThemeData(useMaterial3: true, colorScheme: cs, visualDensity: VisualDensity.compact);
  final t = base.textTheme;
  final yazi = t.copyWith(
    titleLarge: t.titleLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w600),
    titleMedium: t.titleMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
    titleSmall: t.titleSmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
    bodyLarge: t.bodyLarge?.copyWith(fontSize: 14),
    bodyMedium: t.bodyMedium?.copyWith(fontSize: 13),
    bodySmall: t.bodySmall?.copyWith(fontSize: 12, color: cs.onSurfaceVariant),
    labelLarge: t.labelLarge?.copyWith(fontSize: 13),
  );
  final kenar = OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: cs.outlineVariant));
  final butonSekli = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
  const butonDolgu = EdgeInsets.symmetric(horizontal: 14, vertical: 12);

  return base.copyWith(
    textTheme: yazi,
    scaffoldBackgroundColor: cs.surface,
    dividerTheme: DividerThemeData(color: cs.outlineVariant, space: 1, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: cs.surfaceContainerLowest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      border: kenar,
      enabledBorder: kenar,
      focusedBorder: kenar.copyWith(borderSide: BorderSide(color: cs.primary, width: 1.4)),
      labelStyle: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
      hintStyle: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(padding: butonDolgu, shape: butonSekli, textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(padding: butonDolgu, shape: butonSekli, textStyle: const TextStyle(fontSize: 13)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: butonSekli, textStyle: const TextStyle(fontSize: 13)),
    ),
    listTileTheme: ListTileThemeData(
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      selectedColor: cs.onSecondaryContainer,
      selectedTileColor: cs.secondaryContainer,
    ),
    dataTableTheme: DataTableThemeData(
      headingRowHeight: 34,
      dataRowMinHeight: 30,
      dataRowMaxHeight: 40,
      horizontalMargin: 14,
      columnSpacing: 20,
      dividerThickness: 0.6,
      headingRowColor: WidgetStatePropertyAll(cs.surfaceContainerLow),
      headingTextStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant),
      dataTextStyle: TextStyle(fontSize: 13, color: cs.onSurface),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: cs.surfaceContainerLow,
      indicatorColor: cs.secondaryContainer,
      labelType: NavigationRailLabelType.all,
      minWidth: 84,
      selectedIconTheme: IconThemeData(color: cs.onSecondaryContainer, size: 22),
      unselectedIconTheme: IconThemeData(color: cs.onSurfaceVariant, size: 22),
      selectedLabelTextStyle: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: cs.onSurface),
      unselectedLabelTextStyle: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
    ),
    chipTheme: base.chipTheme.copyWith(
      labelStyle: const TextStyle(fontSize: 12),
      side: BorderSide(color: cs.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, width: 520),
    tooltipTheme: const TooltipThemeData(waitDuration: Duration(milliseconds: 400)),
  );
}
