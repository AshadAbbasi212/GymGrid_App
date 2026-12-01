import 'package:material_ui/material_ui.dart';

import 'volt_colors.dart';
import 'volt_spacing.dart';
import 'volt_typography.dart';

class VoltTheme {
  VoltTheme._();

  static ThemeData light() => _build(Brightness.light, VoltColors.light);
  static ThemeData dark() => _build(Brightness.dark, VoltColors.dark);

  static ThemeData _build(Brightness brightness, VoltColors c) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      secondary: c.accent,
      onSecondary: c.onAccent,
      error: c.dangerFg,
      onError: Colors.white,
      surface: c.surface,
      onSurface: c.textPrimary,
      outline: c.border,
      surfaceContainerHighest: c.segmentTrack,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: VoltTypography.fontFamily,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: c.bg,
      extensions: [c],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.bg,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: VoltTypography.h2(c).copyWith(fontSize: 18),
        shape: Border(bottom: BorderSide(color: c.border, width: 1)),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VoltRadius.lg),
          side: BorderSide(color: c.border, width: 1),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        elevation: 0,
        height: VoltSpacing.navHeight,
        indicatorColor: isDark ? c.accent : c.primary,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          if (selected) {
            return IconThemeData(
              color: isDark ? c.onAccent : c.onPrimary,
              size: 21,
            );
          }
          return IconThemeData(color: c.textMuted, size: 21);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: VoltTypography.fontFamily,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? c.textPrimary : c.textMuted,
          );
        }),
      ),
      dividerTheme: DividerThemeData(color: c.track, thickness: 1, space: 1),
      textTheme: TextTheme(
        displaySmall: VoltTypography.displayNumber(c),
        headlineMedium: VoltTypography.h1(c),
        headlineSmall: VoltTypography.h2(c).copyWith(fontSize: 20),
        titleLarge: VoltTypography.h2(c),
        titleMedium: VoltTypography.title(c).copyWith(fontSize: 16),
        titleSmall: VoltTypography.title(c),
        bodyLarge: VoltTypography.body(c).copyWith(fontSize: 15),
        bodyMedium: VoltTypography.body(c),
        bodySmall: VoltTypography.caption(c),
        labelLarge: VoltTypography.bodyStrong(c).copyWith(fontWeight: FontWeight.w700),
        labelMedium: VoltTypography.label(c).copyWith(color: c.textMuted),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        constraints: const BoxConstraints(minHeight: 56),
        labelStyle: VoltTypography.caption(c).copyWith(fontSize: 13),
        floatingLabelStyle: VoltTypography.caption(c).copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: c.textPrimary,
        ),
        hintStyle: VoltTypography.body(c, color: c.textMuted),
        helperStyle: VoltTypography.caption(c).copyWith(fontSize: 12),
        errorStyle: VoltTypography.caption(c, color: c.dangerFg).copyWith(fontSize: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VoltRadius.md),
          borderSide: BorderSide(color: c.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VoltRadius.md),
          borderSide: BorderSide(color: c.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VoltRadius.md),
          borderSide: BorderSide(color: c.focusRing, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VoltRadius.md),
          borderSide: BorderSide(color: c.dangerFg, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VoltRadius.md),
          borderSide: BorderSide(color: c.dangerFg, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VoltRadius.md)),
          textStyle: const TextStyle(
            fontFamily: VoltTypography.fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.textPrimary,
          backgroundColor: Colors.transparent,
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          side: BorderSide(color: c.border, width: 1),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VoltRadius.md)),
          textStyle: const TextStyle(
            fontFamily: VoltTypography.fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.textPrimary,
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          textStyle: const TextStyle(
            fontFamily: VoltTypography.fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.segmentTrack,
        selectedColor: c.segmentActiveBg,
        labelStyle: VoltTypography.label(c).copyWith(fontSize: 13),
        secondaryLabelStyle: VoltTypography.label(c, color: c.segmentActiveFg).copyWith(fontSize: 13),
        checkmarkColor: c.segmentActiveFg,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: c.segmentTrack,
          foregroundColor: c.textPrimary,
          selectedBackgroundColor: c.segmentActiveBg,
          selectedForegroundColor: c.segmentActiveFg,
          side: BorderSide.none,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          textStyle: const TextStyle(
            fontFamily: VoltTypography.fontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return c.onAccent;
          return isDark ? c.textPrimary : c.surface;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return c.accent;
          return c.track;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return c.accent;
          return c.border;
        }),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: c.border,
        dragHandleSize: const Size(36, 4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(VoltRadius.sheetTop)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VoltRadius.hero)),
        titleTextStyle: VoltTypography.h2(c).copyWith(fontSize: 18),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.identityCard,
        contentTextStyle: VoltTypography.body(c, color: c.onIdentityCard).copyWith(fontSize: 13),
        actionTextColor: c.accent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VoltRadius.md)),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}
