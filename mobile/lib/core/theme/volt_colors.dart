import 'package:material_ui/material_ui.dart';

/// Semantic colour roles for the "Volt Bento" design system (light & dark).
@immutable
class VoltColors extends ThemeExtension<VoltColors> {
  const VoltColors({
    required this.bg,
    required this.surface,
    required this.track,
    required this.segmentTrack,
    required this.border,
    required this.textPrimary,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.primary,
    required this.onPrimary,
    required this.identityCard,
    required this.onIdentityCard,
    required this.onIdentityMuted,
    required this.segmentActiveBg,
    required this.segmentActiveFg,
    required this.navActiveBg,
    required this.navActiveFg,
    required this.navInactive,
    required this.warningFg,
    required this.warningBg,
    required this.warningBorder,
    required this.successFg,
    required this.successBg,
    required this.dangerFg,
    required this.dangerBg,
    required this.dangerSolid,
    required this.focusRing,
  });

  final Color bg;
  final Color surface;
  final Color track;
  final Color segmentTrack;
  final Color border;
  final Color textPrimary;
  final Color textMuted;
  final Color accent;
  final Color onAccent;
  final Color primary;
  final Color onPrimary;
  final Color identityCard;
  final Color onIdentityCard;
  final Color onIdentityMuted;
  final Color segmentActiveBg;
  final Color segmentActiveFg;
  final Color navActiveBg;
  final Color navActiveFg;
  final Color navInactive;
  final Color warningFg;
  final Color warningBg;
  final Color warningBorder;
  final Color successFg;
  final Color successBg;
  final Color dangerFg;
  final Color dangerBg;
  final Color dangerSolid;
  final Color focusRing;

  static const light = VoltColors(
    bg: Color(0xFFF5F4EF),
    surface: Color(0xFFFFFFFF),
    track: Color(0xFFE4E2DA),
    segmentTrack: Color(0xFFE9E7DF),
    border: Color(0xFFE4E2DA),
    textPrimary: Color(0xFF101113),
    textMuted: Color(0xFF5B5F66),
    accent: Color(0xFFD9F99D),
    onAccent: Color(0xFF101113),
    primary: Color(0xFF101113),
    onPrimary: Color(0xFFD9F99D),
    identityCard: Color(0xFF101113),
    onIdentityCard: Color(0xFFFFFFFF),
    onIdentityMuted: Color(0xFFA8ADB5),
    segmentActiveBg: Color(0xFF101113),
    segmentActiveFg: Color(0xFFD9F99D),
    navActiveBg: Color(0xFF101113),
    navActiveFg: Color(0xFFD9F99D),
    navInactive: Color(0xFF5B5F66),
    warningFg: Color(0xFF8A4B00),
    warningBg: Color(0xFFFFF4D6),
    warningBorder: Color(0xFFE8B931),
    successFg: Color(0xFF166534),
    successBg: Color(0xFFDCFCE7),
    dangerFg: Color(0xFFB42318),
    dangerBg: Color(0xFFFEE4E2),
    dangerSolid: Color(0xFFB42318),
    focusRing: Color(0xFF101113),
  );

  static const dark = VoltColors(
    bg: Color(0xFF101113),
    surface: Color(0xFF181A1E),
    track: Color(0xFF2A2D33),
    segmentTrack: Color(0xFF181A1E),
    border: Color(0xFF3A3E45),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFA8ADB5),
    accent: Color(0xFFD9F99D),
    onAccent: Color(0xFF101113),
    primary: Color(0xFFD9F99D),
    onPrimary: Color(0xFF101113),
    identityCard: Color(0xFF181A1E),
    onIdentityCard: Color(0xFFFFFFFF),
    onIdentityMuted: Color(0xFFA8ADB5),
    segmentActiveBg: Color(0xFFFFFFFF),
    segmentActiveFg: Color(0xFF101113),
    navActiveBg: Color(0xFFD9F99D),
    navActiveFg: Color(0xFF101113),
    navInactive: Color(0xFFA8ADB5),
    warningFg: Color(0xFFFBBF24),
    warningBg: Color(0xFF2A2410),
    warningBorder: Color(0xFFFBBF24),
    successFg: Color(0xFF86EFAC),
    successBg: Color(0xFF14301F),
    dangerFg: Color(0xFFFDA29B),
    dangerBg: Color(0xFF3B1514),
    dangerSolid: Color(0xFFB42318),
    focusRing: Color(0xFFD9F99D),
  );

  @override
  VoltColors copyWith({
    Color? bg,
    Color? surface,
    Color? track,
    Color? segmentTrack,
    Color? border,
    Color? textPrimary,
    Color? textMuted,
    Color? accent,
    Color? onAccent,
    Color? primary,
    Color? onPrimary,
    Color? identityCard,
    Color? onIdentityCard,
    Color? onIdentityMuted,
    Color? segmentActiveBg,
    Color? segmentActiveFg,
    Color? navActiveBg,
    Color? navActiveFg,
    Color? navInactive,
    Color? warningFg,
    Color? warningBg,
    Color? warningBorder,
    Color? successFg,
    Color? successBg,
    Color? dangerFg,
    Color? dangerBg,
    Color? dangerSolid,
    Color? focusRing,
  }) {
    return VoltColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      track: track ?? this.track,
      segmentTrack: segmentTrack ?? this.segmentTrack,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      identityCard: identityCard ?? this.identityCard,
      onIdentityCard: onIdentityCard ?? this.onIdentityCard,
      onIdentityMuted: onIdentityMuted ?? this.onIdentityMuted,
      segmentActiveBg: segmentActiveBg ?? this.segmentActiveBg,
      segmentActiveFg: segmentActiveFg ?? this.segmentActiveFg,
      navActiveBg: navActiveBg ?? this.navActiveBg,
      navActiveFg: navActiveFg ?? this.navActiveFg,
      navInactive: navInactive ?? this.navInactive,
      warningFg: warningFg ?? this.warningFg,
      warningBg: warningBg ?? this.warningBg,
      warningBorder: warningBorder ?? this.warningBorder,
      successFg: successFg ?? this.successFg,
      successBg: successBg ?? this.successBg,
      dangerFg: dangerFg ?? this.dangerFg,
      dangerBg: dangerBg ?? this.dangerBg,
      dangerSolid: dangerSolid ?? this.dangerSolid,
      focusRing: focusRing ?? this.focusRing,
    );
  }

  @override
  VoltColors lerp(ThemeExtension<VoltColors>? other, double t) {
    if (other is! VoltColors) return this;
    return VoltColors(
      bg: Color.lerp(bg, other.bg, t) ?? bg,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      track: Color.lerp(track, other.track, t) ?? track,
      segmentTrack: Color.lerp(segmentTrack, other.segmentTrack, t) ?? segmentTrack,
      border: Color.lerp(border, other.border, t) ?? border,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      onAccent: Color.lerp(onAccent, other.onAccent, t) ?? onAccent,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      identityCard: Color.lerp(identityCard, other.identityCard, t) ?? identityCard,
      onIdentityCard: Color.lerp(onIdentityCard, other.onIdentityCard, t) ?? onIdentityCard,
      onIdentityMuted: Color.lerp(onIdentityMuted, other.onIdentityMuted, t) ?? onIdentityMuted,
      segmentActiveBg: Color.lerp(segmentActiveBg, other.segmentActiveBg, t) ?? segmentActiveBg,
      segmentActiveFg: Color.lerp(segmentActiveFg, other.segmentActiveFg, t) ?? segmentActiveFg,
      navActiveBg: Color.lerp(navActiveBg, other.navActiveBg, t) ?? navActiveBg,
      navActiveFg: Color.lerp(navActiveFg, other.navActiveFg, t) ?? navActiveFg,
      navInactive: Color.lerp(navInactive, other.navInactive, t) ?? navInactive,
      warningFg: Color.lerp(warningFg, other.warningFg, t) ?? warningFg,
      warningBg: Color.lerp(warningBg, other.warningBg, t) ?? warningBg,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t) ?? warningBorder,
      successFg: Color.lerp(successFg, other.successFg, t) ?? successFg,
      successBg: Color.lerp(successBg, other.successBg, t) ?? successBg,
      dangerFg: Color.lerp(dangerFg, other.dangerFg, t) ?? dangerFg,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t) ?? dangerBg,
      dangerSolid: Color.lerp(dangerSolid, other.dangerSolid, t) ?? dangerSolid,
      focusRing: Color.lerp(focusRing, other.focusRing, t) ?? focusRing,
    );
  }
}

extension VoltContext on BuildContext {
  VoltColors get volt =>
      Theme.of(this).extension<VoltColors>() ?? VoltColors.light;
}
