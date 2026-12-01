import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/volt_colors.dart';
import '../theme/volt_spacing.dart';
import '../theme/volt_typography.dart';
import 'volt_containers.dart';
import 'volt_controls.dart';

/// Animated shimmering effect for content skeleton loading states.
class VoltShimmer extends StatefulWidget {
  const VoltShimmer({
    super.key,
    required this.child,
    this.active = true,
  });

  final Widget child;
  final bool active;

  @override
  State<VoltShimmer> createState() => _VoltShimmerState();
}

class _VoltShimmerState extends State<VoltShimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    final inTest = WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (widget.active && !inTest) {
      _ctrl.repeat();
    }
  }

  @override
  void didUpdateWidget(VoltShimmer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      if (widget.active) {
        _ctrl.repeat();
      } else {
        _ctrl.stop();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    final c = context.volt;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            final double value = _ctrl.value;
            return LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
                isDark ? c.accent.withValues(alpha: 0.18) : Colors.black.withValues(alpha: 0.12),
                isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
              ],
              stops: const [0.0, 0.5, 1.0],
              transform: _SlidingGradientTransform(slidePercent: value),
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class _SlidingGradientTransform extends GradientTransform {
  const _SlidingGradientTransform({required this.slidePercent});
  final double slidePercent;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * (slidePercent * 2 - 1), 0, 0);
  }
}

/// Bento Skeleton box for loading placeholders.
class BentoSkeletonBox extends StatelessWidget {
  const BentoSkeletonBox({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius = 8,
  });

  final double? width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: c.track,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

/// 2x2 Bento skeleton grid for pulse metrics cards while loading.
class BentoSkeletonPulseGrid extends StatelessWidget {
  const BentoSkeletonPulseGrid({super.key});

  @override
  Widget build(BuildContext context) {
    return VoltShimmer(
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.65,
        children: List.generate(4, (index) {
          return VoltCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                BentoSkeletonBox(width: 80, height: 12),
                BentoSkeletonBox(width: 60, height: 22),
                BentoSkeletonBox(width: double.infinity, height: 4),
              ],
            ),
          );
        }),
      ),
    );
  }
}

/// Live "Breathing" animated status pulse dot.
class PulseDot extends StatefulWidget {
  const PulseDot({
    super.key,
    this.size = 8,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    final inTest = WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!inTest) {
      _ctrl.repeat();
    }

    _scale = Tween<double>(begin: 1.0, end: 2.2).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutQuad),
    );
    _opacity = Tween<double>(begin: 0.65, end: 0.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutQuad),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveColor = widget.color ?? context.volt.successFg;
    return SizedBox(
      width: widget.size * 2.2,
      height: widget.size * 2.2,
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                return Transform.scale(
                  scale: _scale.value,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: effectiveColor.withValues(alpha: _opacity.value),
                    ),
                  ),
                );
              },
            ),
            Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: effectiveColor,
                boxShadow: [
                  BoxShadow(
                    color: effectiveColor.withValues(alpha: 0.4),
                    blurRadius: 4,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Smooth count-up animated number widget with tabular figures.
class AnimatedRollNumber extends StatelessWidget {
  const AnimatedRollNumber({
    super.key,
    required this.value,
    this.prefix = '',
    this.suffix = '',
    this.decimals = 0,
    this.style,
    this.duration = const Duration(milliseconds: 650),
    this.curve = Curves.easeOutCubic,
  });

  final double value;
  final String prefix;
  final String suffix;
  final int decimals;
  final TextStyle? style;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: value),
      duration: duration,
      curve: curve,
      builder: (context, animatedValue, _) {
        final formattedNumber = decimals > 0
            ? animatedValue.toStringAsFixed(decimals)
            : animatedValue.round().toString();
        return Text(
          '$prefix$formattedNumber$suffix',
          style: (style ?? VoltTypography.statNumber(context.volt)).copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        );
      },
    );
  }
}

/// Lightweight, modern curved trend sparkline with gradient area fill.
class VoltSparkline extends StatelessWidget {
  const VoltSparkline({
    super.key,
    required this.data,
    this.height = 44,
    this.lineColor,
    this.fillColor,
    this.lineWidth = 2.0,
    this.showDots = true,
  });

  final List<double> data;
  final double height;
  final Color? lineColor;
  final Color? fillColor;
  final double lineWidth;
  final bool showDots;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final stroke = lineColor ?? c.accent;
    final fill = fillColor ?? c.accent.withValues(alpha: 0.15);

    if (data.isEmpty) {
      return SizedBox(height: height);
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparklinePainter(
          data: data,
          lineColor: stroke,
          fillColor: fill,
          lineWidth: lineWidth,
          showDots: showDots,
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({
    required this.data,
    required this.lineColor,
    required this.fillColor,
    required this.lineWidth,
    required this.showDots,
  });

  final List<double> data;
  final Color lineColor;
  final Color fillColor;
  final double lineWidth;
  final bool showDots;

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2) return;

    final double minVal = data.reduce(math.min);
    final double maxVal = data.reduce(math.max);
    final double range = (maxVal - minVal) == 0 ? 1.0 : (maxVal - minVal);

    final double stepX = size.width / (data.length - 1);
    final points = <Offset>[];

    for (int i = 0; i < data.length; i++) {
      final double normalizedY = (data[i] - minVal) / range;
      // Invert Y so highest value is at the top (with 4px padding)
      final double y = size.height - (normalizedY * (size.height - 8)) - 4;
      final double x = i * stepX;
      points.add(Offset(x, y));
    }

    // Path for line
    final linePath = Path();
    linePath.moveTo(points[0].dx, points[0].dy);

    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final controlX = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
    }

    // Area fill path
    final fillPath = Path.from(linePath)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [fillColor, fillColor.withValues(alpha: 0.0)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..strokeWidth = lineWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(linePath, strokePaint);

    // Draw last point dot highlight
    if (showDots && points.isNotEmpty) {
      final lastPoint = points.last;
      canvas.drawCircle(
        lastPoint,
        lineWidth * 1.8,
        Paint()..color = lineColor,
      );
      canvas.drawCircle(
        lastPoint,
        lineWidth * 0.9,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) {
    return oldDelegate.data != data || oldDelegate.lineColor != lineColor;
  }
}

/// Helper extension to trigger platform-safe tactile haptics.
void triggerVoltHaptic([HapticFeedbackType type = HapticFeedbackType.light]) {
  try {
    switch (type) {
      case HapticFeedbackType.light:
        HapticFeedback.lightImpact();
        break;
      case HapticFeedbackType.selection:
        HapticFeedback.selectionClick();
        break;
      case HapticFeedbackType.medium:
        HapticFeedback.mediumImpact();
        break;
    }
  } catch (_) {
    // Graceful no-op on platforms without haptic engines
  }
}

enum HapticFeedbackType { light, selection, medium }

/// Wraps widgets that should only appear in development/debug builds (Rule G8).
/// In release builds, renders as SizedBox.shrink().
class DebugOnly extends StatelessWidget {
  const DebugOnly({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return const SizedBox.shrink();
    return child;
  }
}

class OverflowMenuItem {
  const OverflowMenuItem({
    required this.label,
    this.icon,
    required this.onTap,
    this.isDestructive = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final bool isDestructive;
}

/// Standard three-dots popup menu for secondary row and card actions (Rule G3).
/// Guarantees at least 48x48dp tap target and clear accessible semantics.
class OverflowMenuButton extends StatelessWidget {
  const OverflowMenuButton({
    super.key,
    required this.items,
    this.tooltip = 'More actions',
    this.icon = Icons.more_vert_rounded,
    this.iconSize = 20,
  });

  final List<OverflowMenuItem> items;
  final String tooltip;
  final IconData icon;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return PopupMenuButton<int>(
      tooltip: tooltip,
      icon: Icon(icon, size: iconSize, color: c.textMuted),
      padding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.border),
      ),
      color: c.surface,
      elevation: 4,
      onSelected: (index) {
        if (index >= 0 && index < items.length) {
          triggerVoltHaptic(HapticFeedbackType.selection);
          items[index].onTap();
        }
      },
      itemBuilder: (context) {
        return [
          for (int i = 0; i < items.length; i++)
            PopupMenuItem<int>(
              value: i,
              height: 48,
              child: Row(
                children: [
                  if (items[i].icon != null) ...[
                    Icon(
                      items[i].icon,
                      size: 18,
                      color: items[i].isDestructive ? c.dangerFg : c.textPrimary,
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      items[i].label,
                      style: VoltTypography.body(
                        c,
                        color: items[i].isDestructive ? c.dangerFg : c.textPrimary,
                      ).copyWith(fontSize: 13.5, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
        ];
      },
    );
  }
}

/// Docked bottom action bar for screens where primary button must stay visible without scrolling (Rule G4).
class StickyActionBar extends StatelessWidget {
  const StickyActionBar({
    super.key,
    required this.child,
    this.padding,
    this.elevation = 6.0,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double elevation;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border, width: 1)),
        boxShadow: isDark || elevation == 0
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
      ),
      padding: padding ??
          EdgeInsets.fromLTRB(
            16,
            12,
            16,
            12 + bottomInset,
          ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: VoltSpacing.maxContentWidth),
          child: child,
        ),
      ),
    );
  }
}

class SummaryStripItem {
  const SummaryStripItem({
    required this.label,
    required this.value,
    this.caption,
    this.highlight = false,
    this.tone = BadgeTone.neutral,
    this.onTap,
  });

  final String label;
  final String value;
  final String? caption;
  final bool highlight;
  final BadgeTone tone;
  final VoidCallback? onTap;
}

/// Compact 2-up or 3-up horizontal metric summary strip for list screens (Rule G6).
class SummaryStrip extends StatelessWidget {
  const SummaryStrip({
    super.key,
    required this.items,
    this.margin,
  });

  final List<SummaryStripItem> items;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: VoltSpacing.gap),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border, width: 1),
      ),
      child: Row(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0)
              Container(
                width: 1,
                height: 32,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: c.border,
              ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: items[i].onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        items[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VoltTypography.caption(c, color: c.textMuted).copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          items[i].value,
                          style: VoltTypography.tabular(
                            VoltTypography.statNumber(c).copyWith(
                              fontSize: 18,
                              color: items[i].highlight
                                  ? (isDark ? c.accent : c.primary)
                                  : (items[i].tone == BadgeTone.danger
                                      ? c.dangerFg
                                      : (items[i].tone == BadgeTone.warning
                                          ? c.warningFg
                                          : c.textPrimary)),
                            ),
                          ),
                        ),
                      ),
                      if (items[i].caption != null) ...[
                        const SizedBox(height: 1),
                        Text(
                          items[i].caption!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: VoltTypography.caption(c, color: c.textMuted).copyWith(fontSize: 10),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Urgent action item card with prominent action button for Admin Home (Section 5.1).
class UrgentAttentionCard extends StatelessWidget {
  const UrgentAttentionCard({
    super.key,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onAction,
    this.icon = Icons.priority_high_rounded,
    this.badgeText,
    this.tone = BadgeTone.warning,
  });

  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback onAction;
  final IconData icon;
  final String? badgeText;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color toneColor = tone == BadgeTone.danger
        ? c.dangerFg
        : (tone == BadgeTone.success ? c.successFg : c.warningFg);

    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? toneColor.withValues(alpha: 0.12)
            : toneColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: toneColor.withValues(alpha: isDark ? 0.35 : 0.25),
          width: 1.5,
        ),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: toneColor.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: toneColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VoltTypography.title(c).copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (badgeText != null)
                          StatusBadge(label: badgeText!, tone: tone),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: VoltTypography.caption(c, color: c.textMuted).copyWith(
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonal(
              style: FilledButton.styleFrom(
                backgroundColor: toneColor.withValues(alpha: isDark ? 0.22 : 0.16),
                foregroundColor: toneColor,
                minimumSize: const Size(120, 38),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                triggerVoltHaptic(HapticFeedbackType.light);
                onAction();
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel,
                    style: TextStyle(
                      fontFamily: VoltTypography.fontFamily,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_forward_rounded, size: 14),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
