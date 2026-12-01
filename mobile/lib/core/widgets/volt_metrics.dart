import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/utils/formatters.dart';
import '../../data/models/member_models.dart';
import '../theme/volt_colors.dart';
import '../theme/volt_spacing.dart';
import '../theme/volt_typography.dart';
import 'volt_containers.dart';
import 'volt_controls.dart';
import 'volt_polish.dart';

enum StatTileVariant { standard, warning, highlight }

/// Bento KPI tile with label, optional chevron, large tabular number, unit/caption, and optional progress bar.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.unitSuffix,
    this.caption,
    this.progress,
    this.variant = StatTileVariant.standard,
    this.icon,
    this.onTap,
  });

  final String label;
  final String value;
  final String? unitSuffix;
  final String? caption;
  final double? progress;
  final StatTileVariant variant;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final numberColor = variant == StatTileVariant.warning ? c.warningFg : c.textPrimary;
    final borderColor = variant == StatTileVariant.highlight ? c.accent : null;
    final borderWidth = variant == StatTileVariant.highlight ? 1.5 : 1.0;

    return VoltCard(
      padding: const EdgeInsets.all(12),
      backgroundColor: variant == StatTileVariant.highlight ? c.segmentTrack : c.surface,
      borderColor: borderColor,
      borderWidth: borderWidth,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: variant == StatTileVariant.highlight ? c.primary : c.segmentTrack,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    size: 14,
                    color: variant == StatTileVariant.highlight ? c.onPrimary : c.textPrimary,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: VoltTypography.caption(c).copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 11.5,
                  ),
                ),
              ),
              if (onTap != null)
                Icon(Icons.arrow_outward_rounded, size: 14, color: c.textMuted),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  style: VoltTypography.statNumber(c, color: numberColor),
                ),
                if (unitSuffix != null && unitSuffix!.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Text(
                    unitSuffix!,
                    style: VoltTypography.caption(c),
                  ),
                ],
              ],
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 8),
            VoltProgressBar(value: progress!, semanticsLabel: label),
          ],
          if (caption != null && caption!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              caption!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: VoltTypography.caption(c).copyWith(fontSize: 11.5),
            ),
          ],
        ],
      ),
    );
  }
}

/// 54dp ring indicator tile (used for Lockers occupancy on Admin Home).
class RingTile extends StatelessWidget {
  const RingTile({
    super.key,
    required this.label,
    required this.centerText,
    required this.progress,
    this.subtitle,
    this.onTap,
  });

  final String label;
  final String centerText;
  final double progress;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final clamped = progress.clamp(0.0, 1.0);
    return VoltCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VoltTypography.caption(c).copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right_rounded, size: 18, color: c.textMuted),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: clamped),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 250),
                builder: (context, val, _) {
                  return SizedBox(
                    width: 54,
                    height: 54,
                    child: CustomPaint(
                      painter: _RingPainter(
                        progress: val,
                        fillColor: c.primary,
                        trackColor: c.track,
                      ),
                      child: Center(
                        child: Text(
                          centerText,
                          style: VoltTypography.label(c).copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  subtitle ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: VoltTypography.caption(c).copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.fillColor,
    required this.trackColor,
  });

  final double progress;
  final Color fillColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 6.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - stroke) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final fillPaint = Paint()
        ..color = fillColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        fillPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.trackColor != trackColor;
}

/// 6dp animated progress bar (radius 3, track + fill).
class VoltProgressBar extends StatelessWidget {
  const VoltProgressBar({
    super.key,
    required this.value,
    this.fillColor,
    this.trackColor,
    this.semanticsLabel,
  });

  final double value;
  final Color? fillColor;
  final Color? trackColor;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final clamped = value.clamp(0.0, 1.0);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: semanticsLabel,
      value: '${(clamped * 100).round()}%',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: clamped),
        duration: disableAnim ? Duration.zero : const Duration(milliseconds: 250),
        builder: (context, val, _) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: val,
              minHeight: 6,
              backgroundColor: trackColor ?? c.track,
              valueColor: AlwaysStoppedAnimation<Color>(fillColor ?? c.primary),
            ),
          );
        },
      ),
    );
  }
}

/// Compact surface chip for horizontal metric rows (e.g., Lockers summary strip).
class KpiChip extends StatelessWidget {
  const KpiChip({
    super.key,
    required this.label,
    required this.value,
    this.icon,
  });

  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: c.textMuted),
            const SizedBox(width: 6),
          ],
          Text(
            '$value ',
            style: VoltTypography.tabular(VoltTypography.bodyStrong(c)),
          ),
          Text(label, style: VoltTypography.caption(c)),
        ],
      ),
    );
  }
}

/// Timeline visit row with dot, connector line, title, caption, and trailing badge.
class TimelineItem extends StatelessWidget {
  const TimelineItem({
    super.key,
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
    this.badgeTone = BadgeTone.neutral,
    this.isActive = false,
    this.showConnector = true,
  });

  final String title;
  final String subtitle;
  final String badgeLabel;
  final BadgeTone badgeTone;
  final bool isActive;
  final bool showConnector;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              const SizedBox(height: 6),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: isActive ? c.primary : c.track,
                  shape: BoxShape.circle,
                ),
              ),
              if (showConnector)
                Expanded(
                  child: Container(
                    width: 1,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: c.track,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: VoltTypography.bodyStrong(c)),
                        const SizedBox(height: 2),
                        Text(subtitle, style: VoltTypography.caption(c)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(label: badgeLabel, tone: badgeTone),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Visual Locker tile: surface when available, dark identityCard when occupied.
class LockerTile extends StatelessWidget {
  const LockerTile({
    super.key,
    required this.lockerNumber,
    required this.isAvailable,
    this.assignedMemberName,
    required this.onAssign,
    required this.onRelease,
  });

  final String lockerNumber;
  final bool isAvailable;
  final String? assignedMemberName;
  final VoidCallback onAssign;
  final VoidCallback onRelease;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    if (isAvailable) {
      return VoltCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                MonogramAvatar(label: 'L', size: 36, icon: Icons.lock_open_rounded),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Locker $lockerNumber', style: VoltTypography.title(c)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Align(
              alignment: Alignment.centerLeft,
              child: StatusBadge(label: 'Available', tone: BadgeTone.success),
            ),
            const SizedBox(height: 12),
            SecondaryButton(
              label: 'Assign',
              size: ButtonSize.medium,
              fullWidth: true,
              onPressed: onAssign,
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.identityCard,
        borderRadius: BorderRadius.circular(VoltRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: c.accent,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(Icons.lock_rounded, size: 18, color: c.onAccent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Locker $lockerNumber',
                  style: VoltTypography.title(c, color: c.onIdentityCard),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: MetaPill(
              label: assignedMemberName ?? 'Assigned',
              icon: Icons.person_outline_rounded,
              onDark: true,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: c.onIdentityCard,
              side: BorderSide(color: c.onIdentityCard.withValues(alpha: 0.45)),
              minimumSize: const Size(48, 48),
            ),
            onPressed: onRelease,
            child: const Text('Release'),
          ),
        ],
      ),
    );
  }
}

/// Digital Member QR Pass hero card (always dark matte with pure white QR tile).
class QrPassCard extends StatefulWidget {
  const QrPassCard({
    super.key,
    required this.member,
    required this.progress,
    required this.statusLabel,
    required this.statusTone,
    this.onRenewTap,
  });

  final MemberModel member;
  final double progress;
  final String statusLabel;
  final BadgeTone statusTone;
  final VoidCallback? onRenewTap;

  @override
  State<QrPassCard> createState() => _QrPassCardState();
}

class _QrPassCardState extends State<QrPassCard> {
  bool _showRawPayload = false;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final member = widget.member;
    final inactiveOrExpired = !member.isActive || member.isExpired;

    return IdentityCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Inactive or Expired Warning Alert
          if (inactiveOrExpired) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.warningBg,
                borderRadius: BorderRadius.circular(VoltRadius.md),
                border: Border.all(color: c.warningBorder),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: c.warningFg, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      member.isExpired
                          ? 'Membership expired — renew to check in'
                          : 'Pending front-desk activation',
                      style: VoltTypography.bodyStrong(c, color: c.warningFg).copyWith(fontSize: 13),
                    ),
                  ),
                  if (widget.onRenewTap != null) ...[
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: c.onAccent,
                        foregroundColor: c.accent,
                        minimumSize: const Size(48, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      onPressed: widget.onRenewTap,
                      child: const Text('Renew plan'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // 2. Card Header: Club name + Status badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: MetaPill(
                  label: member.gymName,
                  icon: Icons.fitness_center_rounded,
                  onDark: true,
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: widget.statusLabel, tone: widget.statusTone),
            ],
          ),
          const SizedBox(height: 16),

          // 3. Hero Element: Prominent Centered Optical QR Code (200-220dp)
          Center(
            child: Semantics(
              label: 'Scannable club pass QR code for ${member.fullName}',
              image: true,
              excludeSemantics: true,
              child: Opacity(
                opacity: inactiveOrExpired ? 0.6 : 1.0,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: inactiveOrExpired ? Colors.white24 : c.accent,
                      width: 2.0,
                    ),
                    boxShadow: [
                      if (!inactiveOrExpired)
                        BoxShadow(
                          color: c.accent.withValues(alpha: 0.30),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                    ],
                  ),
                  child: QrImageView(
                    data: member.qrPayload,
                    size: 210,
                    padding: EdgeInsets.zero,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 4. Turnstile Ready Indicator with Live Pulse
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PulseDot(size: 7, color: inactiveOrExpired ? c.warningFg : c.accent),
                  const SizedBox(width: 8),
                  Text(
                    inactiveOrExpired
                        ? 'PASS INACTIVE · VISIT FRONT DESK'
                        : 'READY FOR TURNSTILE SCAN',
                    style: TextStyle(
                      fontFamily: VoltTypography.fontFamily,
                      color: inactiveOrExpired ? c.warningFg : c.accent,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 5. Member Identity & Active Plan (Centered)
          Center(
            child: Column(
              children: [
                Text(
                  member.fullName,
                  textAlign: TextAlign.center,
                  style: VoltTypography.h1(c, color: c.onIdentityCard).copyWith(fontSize: 22),
                ),
                const SizedBox(height: 4),
                Text(
                  '${member.membershipPlanName ?? 'Standard Pass'} · ${member.username}',
                  textAlign: TextAlign.center,
                  style: VoltTypography.body(c, color: c.onIdentityMuted).copyWith(fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 6. Term & Days Remaining Progress Bar
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Term: ${formatShortDate(member.startDate)} – ${formatShortDate(member.endDate)}',
                        style: VoltTypography.caption(c, color: c.onIdentityMuted),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        member.daysRemaining == null
                            ? 'No active expiry'
                            : (member.daysRemaining! >= 0
                                ? '${member.daysRemaining} days left'
                                : '${member.daysRemaining!.abs()} days overdue'),
                        textAlign: TextAlign.end,
                        style: VoltTypography.tabular(
                          VoltTypography.caption(c, color: c.accent).copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                VoltProgressBar(
                  value: widget.progress,
                  fillColor: c.accent,
                  trackColor: Colors.white.withValues(alpha: 0.16),
                  semanticsLabel: 'Membership term progress',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 7. Toggle Barcode Payload
          Align(
            alignment: Alignment.center,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _showRawPayload = !_showRawPayload),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _showRawPayload ? Icons.keyboard_arrow_up_rounded : Icons.qr_code_rounded,
                      size: 16,
                      color: c.onIdentityMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _showRawPayload ? 'Hide code' : 'Show code',
                      style: VoltTypography.caption(c, color: c.onIdentityMuted).copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_showRawPayload) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                member.qrPayload,
                textAlign: TextAlign.center,
                style: VoltTypography.caption(c, color: c.onIdentityMuted).copyWith(
                  fontFamily: 'monospace',
                  letterSpacing: 0.5,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
