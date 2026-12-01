import 'package:material_ui/material_ui.dart';

import 'volt_colors.dart';

/// Typography scale for Volt Bento (minimum 12 sp across text; tabular figures for metrics).
class VoltTypography {
  VoltTypography._();

  static const String fontFamily = 'Roboto';

  static TextStyle displayNumber(VoltColors c, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        height: 1.1,
        color: color ?? c.textPrimary,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static TextStyle statNumber(VoltColors c, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 21,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        height: 1.12,
        color: color ?? c.textPrimary,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static TextStyle h1(VoltColors c, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 21,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        height: 1.18,
        color: color ?? c.textPrimary,
      );

  static TextStyle h2(VoltColors c, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        height: 1.25,
        color: color ?? c.textPrimary,
      );

  static TextStyle title(VoltColors c, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 14.5,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        height: 1.28,
        color: color ?? c.textPrimary,
      );

  static TextStyle body(VoltColors c, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.38,
        color: color ?? c.textPrimary,
      );

  static TextStyle bodyStrong(VoltColors c, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        height: 1.38,
        color: color ?? c.textPrimary,
      );

  static TextStyle caption(VoltColors c, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.32,
        color: color ?? c.textMuted,
      );

  static TextStyle label(VoltColors c, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        height: 1.2,
        color: color ?? c.textPrimary,
      );

  static TextStyle tabular(TextStyle? base) => (base ?? const TextStyle(fontFamily: fontFamily)).copyWith(
        fontFamily: fontFamily,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}
