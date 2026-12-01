import 'package:material_ui/material_ui.dart';

import '../theme/volt_colors.dart';
import '../theme/volt_spacing.dart';
import '../theme/volt_typography.dart';
import 'volt_polish.dart';

enum ButtonSize { large, medium }

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.fullWidth = false,
    this.size = ButtonSize.large,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool fullWidth;
  final ButtonSize size;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final height = size == ButtonSize.large ? 52.0 : 48.0;
    final child = loading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation<Color>(c.onPrimary),
            ),
          )
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: icon != null
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 18),
                      const SizedBox(width: 7),
                      Text(label, maxLines: 1, softWrap: false),
                    ],
                  )
                : Text(label, maxLines: 1, softWrap: false),
          );

    final btn = FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: Size(fullWidth ? double.infinity : 48, height),
      ),
      onPressed: (loading || onPressed == null)
          ? null
          : () {
              triggerVoltHaptic(HapticFeedbackType.light);
              onPressed!();
            },
      child: child,
    );
    return fullWidth ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.fullWidth = false,
    this.size = ButtonSize.medium,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool fullWidth;
  final ButtonSize size;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final height = size == ButtonSize.large ? 52.0 : 48.0;
    final child = loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: c.textPrimary),
          )
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: icon != null
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 18),
                      const SizedBox(width: 7),
                      Text(label, maxLines: 1, softWrap: false),
                    ],
                  )
                : Text(label, maxLines: 1, softWrap: false),
          );

    final btn = OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: Size(fullWidth ? double.infinity : 48, height),
      ),
      onPressed: (loading || onPressed == null)
          ? null
          : () {
              triggerVoltHaptic(HapticFeedbackType.light);
              onPressed!();
            },
      child: child,
    );
    return fullWidth ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}

class DangerButton extends StatelessWidget {
  const DangerButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.fullWidth = false,
    this.size = ButtonSize.medium,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool fullWidth;
  final ButtonSize size;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final height = size == ButtonSize.large ? 56.0 : 48.0;
    final btn = FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: c.dangerSolid,
        foregroundColor: Colors.white,
        minimumSize: Size(fullWidth ? double.infinity : 48, height),
      ),
      onPressed: onPressed,
      child: Text(label),
    );
    return fullWidth ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}

class DangerOutlinedButton extends StatelessWidget {
  const DangerOutlinedButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.fullWidth = false,
    this.size = ButtonSize.large,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool fullWidth;
  final ButtonSize size;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final height = size == ButtonSize.large ? 56.0 : 48.0;
    final btn = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.dangerFg,
        side: BorderSide(color: c.dangerFg, width: 1.5),
        minimumSize: Size(fullWidth ? double.infinity : 48, height),
      ),
      onPressed: onPressed,
      icon: Icon(icon ?? Icons.logout_rounded, size: 19),
      label: Text(label),
    );
    return fullWidth ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}

class TextAction extends StatelessWidget {
  const TextAction({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      child: Text(label),
    );
  }
}

class MonogramAvatar extends StatelessWidget {
  const MonogramAvatar({
    super.key,
    required this.label,
    this.size = 44,
    this.inverted = false,
    this.onIdentity = false,
    this.icon,
  });

  final String label;
  final double size;
  final bool inverted;
  final bool onIdentity;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final bg = onIdentity ? c.accent : (inverted ? c.primary : c.segmentTrack);
    final fg = onIdentity ? c.onAccent : (inverted ? c.onPrimary : c.textPrimary);
    final trimmed = label.trim();
    final initial = trimmed.isEmpty ? 'G' : trimmed[0].toUpperCase();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: icon != null
            ? Icon(icon, size: size * 0.48, color: fg)
            : Text(
                initial,
                style: TextStyle(
                  fontFamily: VoltTypography.fontFamily,
                  color: fg,
                  fontSize: size * 0.4,
                  fontWeight: FontWeight.w800,
                ),
              ),
      ),
    );
  }
}

enum BadgeTone { neutral, success, warning, danger, volt }

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.neutral,
    this.icon,
  });

  final String label;
  final BadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final (bg, fg, defaultIcon) = switch (tone) {
      BadgeTone.success => (c.successBg, c.successFg, Icons.check_circle_outline_rounded),
      BadgeTone.warning => (c.warningBg, c.warningFg, Icons.schedule_rounded),
      BadgeTone.danger => (c.dangerBg, c.dangerFg, Icons.error_outline_rounded),
      BadgeTone.volt => (c.accent, c.onAccent, Icons.bolt_rounded),
      BadgeTone.neutral => (c.segmentTrack, c.textPrimary, null),
    };
    final effectiveIcon = icon ?? defaultIcon;
    return Semantics(
      label: 'Status: $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(VoltRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (effectiveIcon != null) ...[
              Icon(effectiveIcon, size: 14, color: fg),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VoltTypography.label(c, color: fg).copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MetaPill extends StatelessWidget {
  const MetaPill({
    super.key,
    required this.label,
    this.icon,
    this.onDark = false,
  });

  final String label;
  final IconData? icon;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final bg = onDark ? Colors.white.withValues(alpha: 0.12) : c.segmentTrack;
    final fg = onDark ? c.onIdentityCard : c.textPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: VoltTypography.tabular(
                VoltTypography.label(c, color: fg),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return Semantics(
      header: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: VoltTypography.h2(c)),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: VoltTypography.caption(c)),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
