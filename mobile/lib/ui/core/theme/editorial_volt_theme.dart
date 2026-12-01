import 'package:material_ui/material_ui.dart';

/// Semantic color tokens for the Editorial Volt design system.
@immutable
class EditorialColors extends ThemeExtension<EditorialColors> {
  const EditorialColors({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.outline,
    required this.textPrimary,
    required this.textMuted,
    required this.accent,
    required this.accentText,
    required this.volt,
    required this.voltText,
    required this.passBackground,
    required this.passForeground,
    required this.successBg,
    required this.successText,
    required this.warningBg,
    required this.warningText,
    required this.dangerBg,
    required this.dangerText,
    required this.errorSolid,
    required this.errorOnSolid,
  });

  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color outline;
  final Color textPrimary;
  final Color textMuted;
  final Color accent;
  final Color accentText;
  final Color volt;
  final Color voltText;
  final Color passBackground;
  final Color passForeground;
  final Color successBg;
  final Color successText;
  final Color warningBg;
  final Color warningText;
  final Color dangerBg;
  final Color dangerText;
  final Color errorSolid;
  final Color errorOnSolid;

  static const light = EditorialColors(
    background: Color(0xFFF6F5F1),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFECEAE3),
    border: Color(0xFFE2DFD5),
    outline: Color(0xFF78756D),
    textPrimary: Color(0xFF101113),
    textMuted: Color(0xFF5A5D63),
    accent: Color(0xFF18181B),
    accentText: Color(0xFFD9F99D),
    volt: Color(0xFFD9F99D),
    voltText: Color(0xFF1A2E05),
    passBackground: Color(0xFF101113),
    passForeground: Color(0xFFF6F5F1),
    successBg: Color(0xFFDCFCE7),
    successText: Color(0xFF166534),
    warningBg: Color(0xFFFEF3C7),
    warningText: Color(0xFF92400E),
    dangerBg: Color(0xFFFEE2E2),
    dangerText: Color(0xFF991B1B),
    errorSolid: Color(0xFFB91C1C),
    errorOnSolid: Color(0xFFFFFFFF),
  );

  static const dark = EditorialColors(
    background: Color(0xFF101113),
    surface: Color(0xFF181A1E),
    surfaceAlt: Color(0xFF22252A),
    border: Color(0xFF2B2E35),
    outline: Color(0xFF818894),
    textPrimary: Color(0xFFF6F5F1),
    textMuted: Color(0xFF9CA3AF),
    accent: Color(0xFFD9F99D),
    accentText: Color(0xFF1A2E05),
    volt: Color(0xFFD9F99D),
    voltText: Color(0xFF1A2E05),
    passBackground: Color(0xFF1B1E23),
    passForeground: Color(0xFFF6F5F1),
    successBg: Color(0xFF14532D),
    successText: Color(0xFFBBF7D0),
    warningBg: Color(0xFF451A03),
    warningText: Color(0xFFFDE68A),
    dangerBg: Color(0xFF450A0A),
    dangerText: Color(0xFFFECACA),
    errorSolid: Color(0xFFDC2626),
    errorOnSolid: Color(0xFFFFFFFF),
  );

  @override
  EditorialColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? border,
    Color? outline,
    Color? textPrimary,
    Color? textMuted,
    Color? accent,
    Color? accentText,
    Color? volt,
    Color? voltText,
    Color? passBackground,
    Color? passForeground,
    Color? successBg,
    Color? successText,
    Color? warningBg,
    Color? warningText,
    Color? dangerBg,
    Color? dangerText,
    Color? errorSolid,
    Color? errorOnSolid,
  }) {
    return EditorialColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      border: border ?? this.border,
      outline: outline ?? this.outline,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentText: accentText ?? this.accentText,
      volt: volt ?? this.volt,
      voltText: voltText ?? this.voltText,
      passBackground: passBackground ?? this.passBackground,
      passForeground: passForeground ?? this.passForeground,
      successBg: successBg ?? this.successBg,
      successText: successText ?? this.successText,
      warningBg: warningBg ?? this.warningBg,
      warningText: warningText ?? this.warningText,
      dangerBg: dangerBg ?? this.dangerBg,
      dangerText: dangerText ?? this.dangerText,
      errorSolid: errorSolid ?? this.errorSolid,
      errorOnSolid: errorOnSolid ?? this.errorOnSolid,
    );
  }

  @override
  EditorialColors lerp(ThemeExtension<EditorialColors>? other, double t) {
    if (other is! EditorialColors) return this;
    return EditorialColors(
      background: Color.lerp(background, other.background, t) ?? background,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t) ?? surfaceAlt,
      border: Color.lerp(border, other.border, t) ?? border,
      outline: Color.lerp(outline, other.outline, t) ?? outline,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      accentText: Color.lerp(accentText, other.accentText, t) ?? accentText,
      volt: Color.lerp(volt, other.volt, t) ?? volt,
      voltText: Color.lerp(voltText, other.voltText, t) ?? voltText,
      passBackground: Color.lerp(passBackground, other.passBackground, t) ?? passBackground,
      passForeground: Color.lerp(passForeground, other.passForeground, t) ?? passForeground,
      successBg: Color.lerp(successBg, other.successBg, t) ?? successBg,
      successText: Color.lerp(successText, other.successText, t) ?? successText,
      warningBg: Color.lerp(warningBg, other.warningBg, t) ?? warningBg,
      warningText: Color.lerp(warningText, other.warningText, t) ?? warningText,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t) ?? dangerBg,
      dangerText: Color.lerp(dangerText, other.dangerText, t) ?? dangerText,
      errorSolid: Color.lerp(errorSolid, other.errorSolid, t) ?? errorSolid,
      errorOnSolid: Color.lerp(errorOnSolid, other.errorOnSolid, t) ?? errorOnSolid,
    );
  }
}

extension EditorialContext on BuildContext {
  EditorialColors get editorial =>
      Theme.of(this).extension<EditorialColors>() ?? EditorialColors.light;
}

class EditorialVoltTheme {
  EditorialVoltTheme._();

  static ThemeData light() => _build(Brightness.light, EditorialColors.light);
  static ThemeData dark() => _build(Brightness.dark, EditorialColors.dark);

  static ThemeData _build(Brightness brightness, EditorialColors palette) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.accent,
      onPrimary: palette.accentText,
      secondary: palette.volt,
      onSecondary: palette.voltText,
      error: palette.errorSolid,
      onError: palette.errorOnSolid,
      surface: palette.surface,
      onSurface: palette.textPrimary,
      outline: palette.outline,
      surfaceContainerHighest: palette.surfaceAlt,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Roboto',
          color: palette.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
        shape: Border(bottom: BorderSide(color: palette.border, width: 1)),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(color: palette.border, thickness: 1, space: 1),
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          color: palette.textPrimary,
        ),
        headlineSmall: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
          color: palette.textPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: palette.textPrimary,
        ),
        titleSmall: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: palette.textPrimary,
        ),
        bodyLarge: TextStyle(fontSize: 15, color: palette.textPrimary),
        bodyMedium: TextStyle(fontSize: 14, color: palette.textPrimary),
        bodySmall: TextStyle(fontSize: 12, color: palette.textMuted),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: palette.textPrimary,
        ),
        labelMedium: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: palette.textMuted,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        labelStyle: TextStyle(fontSize: 13, color: palette.textMuted),
        hintStyle: TextStyle(fontSize: 14, color: palette.textMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.dangerText),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: palette.accentText,
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 14, fontWeight: FontWeight.w600),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.textPrimary,
          backgroundColor: palette.surface,
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          side: BorderSide(color: palette.outline),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.surface,
        selectedColor: palette.accent,
        labelStyle: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: palette.textPrimary,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: palette.accentText,
        ),
        checkmarkColor: palette.accentText,
        side: BorderSide(color: palette.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        indicatorColor: palette.surfaceAlt,
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 0,
        height: 70,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? (isDark ? palette.volt : palette.textPrimary)
                : palette.textMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected
                ? (isDark ? palette.volt : palette.textPrimary)
                : palette.textMuted,
          );
        }),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: palette.surface,
          foregroundColor: palette.textPrimary,
          selectedBackgroundColor: palette.accent,
          selectedForegroundColor: palette.accentText,
          side: BorderSide(color: palette.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.passBackground,
        contentTextStyle: TextStyle(
          fontFamily: 'Roboto',
          color: palette.passForeground,
          fontSize: 13,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

TextStyle tabularStyle(TextStyle? base) => (base ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
