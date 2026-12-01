import 'package:material_ui/material_ui.dart';

import '../theme/volt_colors.dart';
import '../theme/volt_spacing.dart';
import '../theme/volt_typography.dart';
import 'volt_controls.dart';

/// Standard scrollable container enforcing max 600dp centered width, 16dp padding,
/// SafeArea, optional pull-to-refresh, and bottom clearance for FloatingPillNav.
class VoltScrollBody extends StatelessWidget {
  const VoltScrollBody({
    super.key,
    required this.children,
    this.onRefresh,
    this.withFloatingNav = false,
    this.stickyBottom,
    this.header,
  });

  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final bool withFloatingNav;
  final Widget? stickyBottom;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final bottomPad = VoltSpacing.scrollBottomPadding(
      context,
      withFloatingNav: withFloatingNav,
    );

    Widget scrollView = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        VoltSpacing.screen,
        VoltSpacing.gap,
        VoltSpacing.screen,
        bottomPad,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: VoltSpacing.maxContentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );

    if (onRefresh != null) {
      scrollView = RefreshIndicator(
        onRefresh: onRefresh!,
        child: scrollView,
      );
    }

    if (header == null && stickyBottom == null) {
      return SafeArea(bottom: !withFloatingNav, child: scrollView);
    }

    return SafeArea(
      bottom: !withFloatingNav,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: VoltSpacing.maxContentWidth),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    VoltSpacing.screen,
                    VoltSpacing.sm,
                    VoltSpacing.screen,
                    VoltSpacing.sm,
                  ),
                  child: header,
                ),
              ),
            ),
          Expanded(child: scrollView),
          ?stickyBottom,
        ],
      ),
    );
  }
}

/// Wrapper Scaffold for pushed or standalone pages.
class VoltScaffold extends StatelessWidget {
  const VoltScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.floatingNav,
    this.bottomBar,
    this.extendBody = false,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingNav;
  final Widget? bottomBar;
  final bool extendBody;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: appBar,
      extendBody: extendBody || floatingNav != null,
      bottomNavigationBar: bottomBar,
      body: floatingNav == null
          ? body
          : Stack(
              children: [
                body,
                if (!keyboardOpen)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: floatingNav!,
                  ),
              ],
            ),
    );
  }
}

/// Base bento surface tile (radius 20, subtle 1dp border in light mode).
class VoltCard extends StatelessWidget {
  const VoltCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 1,
    this.radius = VoltRadius.lg,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderWidth;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final effectiveBorder = borderColor != null
        ? Border.all(color: borderColor!, width: borderWidth)
        : Border.all(color: c.border, width: borderWidth);

    final content = Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? c.surface,
        borderRadius: BorderRadius.circular(radius),
        border: effectiveBorder,
      ),
      child: Padding(padding: padding, child: child),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        splashColor: c.textPrimary.withValues(alpha: 0.08),
        highlightColor: c.textPrimary.withValues(alpha: 0.04),
        onTap: onTap,
        child: content,
      ),
    );
  }
}

/// Signature Volt lime HeroCard (accent fill + onAccent text + delta pill + sparkline).
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.label,
    required this.value,
    this.deltaText,
    this.caption,
    this.sparklineValues = const [],
    this.onTap,
    this.bottomWidget,
  });

  final String label;
  final String value;
  final String? deltaText;
  final String? caption;
  final List<double> sparklineValues;
  final VoidCallback? onTap;
  final Widget? bottomWidget;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final card = Container(
      decoration: BoxDecoration(
        color: c.accent,
        borderRadius: BorderRadius.circular(VoltRadius.hero),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: VoltTypography.bodyStrong(c, color: c.onAccent).copyWith(fontSize: 13),
                ),
              ),
              if (deltaText != null && deltaText!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: c.onAccent,
                    borderRadius: BorderRadius.circular(VoltRadius.pill),
                  ),
                  child: Text(
                    deltaText!,
                    style: VoltTypography.label(c, color: c.accent).copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: VoltTypography.displayNumber(c, color: c.onAccent),
                ),
              ),
              if (sparklineValues.length >= 2) ...[
                const SizedBox(width: 12),
                Semantics(
                  label: 'Trend sparkline',
                  child: SizedBox(
                    width: 88,
                    height: 34,
                    child: CustomPaint(
                      painter: _SparklinePainter(
                        values: sparklineValues,
                        color: c.onAccent,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (caption != null && caption!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    caption!,
                    style: VoltTypography.caption(c, color: c.onAccent.withValues(alpha: 0.85))
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                if (onTap != null)
                  Icon(Icons.arrow_forward_rounded, size: 16, color: c.onAccent),
              ],
            ),
          ],
          if (bottomWidget != null) ...[
            const SizedBox(height: 14),
            bottomWidget!,
          ],
        ],
      ),
    );

    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(VoltRadius.hero),
        onTap: onTap,
        child: card,
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({required this.values, required this.color});
  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minVal = values.reduce((a, b) => a < b ? a : b);
    final maxVal = values.reduce((a, b) => a > b ? a : b);
    final span = (maxVal - minVal).abs() < 0.001 ? 1.0 : (maxVal - minVal);

    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final norm = (values[i] - minVal) / span;
      final y = size.height - 4 - norm * (size.height - 8);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}

/// Dark matte "identity" card (stays dark in both light & dark themes).
class IdentityCard extends StatelessWidget {
  const IdentityCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final card = Container(
      decoration: BoxDecoration(
        color: c.identityCard,
        borderRadius: BorderRadius.circular(VoltRadius.hero),
        border: Border.all(color: c.border.withValues(alpha: 0.25)),
      ),
      child: Padding(padding: padding, child: child),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(VoltRadius.hero),
        onTap: onTap,
        child: card,
      ),
    );
  }
}

/// Grouped container for divider-separated list rows.
class ListCard extends StatelessWidget {
  const ListCard({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return VoltCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: c.track),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Reusable list row with optional leading widget, title, subtitle, trailing, and chevron.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.showChevron = false,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(vertical: 12),
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final bool showChevron;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final row = Padding(
      padding: padding,
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: VoltTypography.title(c)),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: VoltTypography.caption(c)),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
          if (showChevron) ...[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: c.textMuted),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(VoltRadius.md),
      onTap: onTap,
      child: row,
    );
  }
}

class AttentionItem {
  const AttentionItem({
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
    this.primaryAction = true,
  });

  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;
  final bool primaryAction;
}

/// "Needs attention" card with actionable rows or a calm "All clear" fallback.
class AttentionCard extends StatelessWidget {
  const AttentionCard({
    super.key,
    this.title = 'Needs attention',
    required this.items,
    this.emptyText = 'All clear — nothing urgent right now.',
  });

  final String title;
  final List<AttentionItem> items;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return VoltCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: VoltTypography.h2(c).copyWith(fontSize: 15)),
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            Row(
              children: [
                Icon(Icons.check_circle_outline_rounded, size: 20, color: c.successFg),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(emptyText, style: VoltTypography.caption(c)),
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _AttentionRowWidget(item: items[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _AttentionRowWidget extends StatelessWidget {
  const _AttentionRowWidget({required this.item});
  final AttentionItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(VoltRadius.md),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: VoltTypography.bodyStrong(c)),
                const SizedBox(height: 2),
                Text(item.subtitle, style: VoltTypography.caption(c)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (item.primaryAction)
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 44),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              onPressed: item.onAction,
              child: Text(item.actionLabel),
            )
          else
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 44),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              onPressed: item.onAction,
              child: Text(item.actionLabel),
            ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return VoltCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: c.segmentTrack,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 26, color: c.textPrimary),
          ),
          const SizedBox(height: 14),
          Text(title, style: VoltTypography.h2(c), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(message, style: VoltTypography.caption(c), textAlign: TextAlign.center),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            PrimaryButton(label: actionLabel!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}

enum BannerTone { error, success, warning, info }

class StatusBanner extends StatelessWidget {
  const StatusBanner({
    super.key,
    required this.message,
    this.tone = BannerTone.info,
    this.onRetry,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final BannerTone tone;
  final VoidCallback? onRetry;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final (bg, fg, icon) = switch (tone) {
      BannerTone.error => (c.dangerBg, c.dangerFg, Icons.error_outline_rounded),
      BannerTone.success => (c.successBg, c.successFg, Icons.check_circle_outline_rounded),
      BannerTone.warning => (c.warningBg, c.warningFg, Icons.warning_amber_rounded),
      BannerTone.info => (c.segmentTrack, c.textPrimary, Icons.info_outline_rounded),
    };
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(VoltRadius.md),
          border: tone == BannerTone.warning ? Border.all(color: c.warningBorder) : null,
        ),
        child: Row(
          children: [
            Icon(icon, color: fg, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: VoltTypography.bodyStrong(c, color: fg).copyWith(fontSize: 13),
              ),
            ),
            if (onRetry != null)
              TextButton(
                onPressed: onRetry,
                child: Text('Retry', style: VoltTypography.bodyStrong(c, color: fg)),
              )
            else if (actionLabel != null && onAction != null)
              TextButton(
                onPressed: onAction,
                child: Text(actionLabel!, style: VoltTypography.bodyStrong(c, color: fg)),
              ),
          ],
        ),
      ),
    );
  }
}

class ErrorBanner extends StatelessWidget {
  const ErrorBanner({
    super.key,
    required this.message,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return StatusBanner(message: message, tone: BannerTone.error, onRetry: onRetry);
  }
}

/// Shimmer-style placeholder blocks matching bento hero + 2x2 tiles + list rows.
class SkeletonLoader extends StatefulWidget {
  const SkeletonLoader({
    super.key,
    this.showHero = true,
    this.showGrid = true,
    this.rowCount = 3,
  });

  final bool showHero;
  final bool showGrid;
  final int rowCount;

  @override
  State<SkeletonLoader> createState() => _SkeletonLoaderState();
}

class _SkeletonLoaderState extends State<SkeletonLoader> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final alpha = disableAnim ? 0.5 : (0.35 + _ctrl.value * 0.4);
        final blockColor = c.track.withValues(alpha: alpha);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.showHero) ...[
              Container(
                height: 152,
                decoration: BoxDecoration(
                  color: blockColor,
                  borderRadius: BorderRadius.circular(VoltRadius.hero),
                ),
              ),
              const SizedBox(height: VoltSpacing.gap),
            ],
            if (widget.showGrid) ...[
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 108,
                      decoration: BoxDecoration(
                        color: blockColor,
                        borderRadius: BorderRadius.circular(VoltRadius.lg),
                      ),
                    ),
                  ),
                  const SizedBox(width: VoltSpacing.md),
                  Expanded(
                    child: Container(
                      height: 108,
                      decoration: BoxDecoration(
                        color: blockColor,
                        borderRadius: BorderRadius.circular(VoltRadius.lg),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: VoltSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 108,
                      decoration: BoxDecoration(
                        color: blockColor,
                        borderRadius: BorderRadius.circular(VoltRadius.lg),
                      ),
                    ),
                  ),
                  const SizedBox(width: VoltSpacing.md),
                  Expanded(
                    child: Container(
                      height: 108,
                      decoration: BoxDecoration(
                        color: blockColor,
                        borderRadius: BorderRadius.circular(VoltRadius.lg),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: VoltSpacing.gap),
            ],
            for (var i = 0; i < widget.rowCount; i++) ...[
              Container(
                height: 74,
                decoration: BoxDecoration(
                  color: blockColor,
                  borderRadius: BorderRadius.circular(VoltRadius.md),
                ),
              ),
              if (i + 1 < widget.rowCount) const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

/// Consistent 2-column Bento grid that holds 2 columns across phones so
/// layouts stay uniform across screen sizes and aspect ratios.
class AdaptiveTwoColumnGrid extends StatelessWidget {
  const AdaptiveTwoColumnGrid({
    super.key,
    required this.children,
    this.spacing = VoltSpacing.md,
  });

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      final hasSecond = i + 1 < children.length;
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[i]),
              SizedBox(width: spacing),
              Expanded(child: hasSecond ? children[i + 1] : const SizedBox.shrink()),
            ],
          ),
        ),
      );
      if (i + 2 < children.length) {
        rows.add(SizedBox(height: spacing));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

/// Consistent 3-column horizontal KPI strip across phones.
class ThreeColumnStrip extends StatelessWidget {
  const ThreeColumnStrip({
    super.key,
    required this.children,
    this.spacing = VoltSpacing.sm,
  });

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(width: spacing),
            Expanded(child: children[i]),
          ],
        ],
      ),
    );
  }
}
