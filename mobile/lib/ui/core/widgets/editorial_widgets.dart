import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/constants/currencies.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/operations_models.dart';
import '../theme/editorial_volt_theme.dart';

enum BadgeTone { neutral, success, warning, danger, volt }

class EditorialCard extends StatelessWidget {
  const EditorialCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.backgroundColor,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.editorial;
    final card = Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor ?? c.border),
      ),
      child: Padding(padding: padding, child: child),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: card,
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.neutral,
  });

  final String label;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.editorial;
    final (bg, fg) = switch (tone) {
      BadgeTone.success => (c.successBg, c.successText),
      BadgeTone.warning => (c.warningBg, c.warningText),
      BadgeTone.danger => (c.dangerBg, c.dangerText),
      BadgeTone.volt => (c.volt, c.voltText),
      BadgeTone.neutral => (c.surfaceAlt, c.textPrimary),
    };
    return Semantics(
      label: 'Status: $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: fg,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    this.subtitle,
    this.icon,
    this.highlight = false,
    this.compact = false,
    this.onTap,
  });

  final String label;
  final String value;
  final String? subtitle;
  final IconData? icon;
  final bool highlight;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.editorial;
    final textTheme = Theme.of(context).textTheme;
    final stackedHeader = compact || MediaQuery.sizeOf(context).width < 380;
    return EditorialCard(
      padding: const EdgeInsets.all(14),
      backgroundColor: highlight ? c.surfaceAlt : c.surface,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (stackedHeader) ...[
            if (icon != null || onTap != null) ...[
              Row(
                children: [
                  if (icon != null)
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: highlight ? c.accent : c.surfaceAlt,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        icon,
                        size: 15,
                        color: highlight ? c.accentText : c.textPrimary,
                      ),
                    ),
                  const Spacer(),
                  if (onTap != null)
                    Icon(Icons.arrow_outward_rounded, size: 15, color: c.textMuted),
                ],
              ),
              const SizedBox(height: 8),
            ],
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.textMuted,
              ),
            ),
          ] else
            Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: highlight ? c.accent : c.surfaceAlt,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      icon,
                      size: 16,
                      color: highlight ? c.accentText : c.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: c.textMuted,
                    ),
                  ),
                ),
                if (onTap != null)
                  Icon(Icons.arrow_outward_rounded, size: 15, color: c.textMuted),
              ],
            ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: tabularStyle(
              textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

/// Signature dark matte card matching the Digital Pass visual language.
class EditorialHeroCard extends StatelessWidget {
  const EditorialHeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.editorial;
    final box = Container(
      decoration: BoxDecoration(
        color: c.passBackground,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.border),
      ),
      child: Padding(padding: padding, child: child),
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: box,
      ),
    );
  }
}

/// Compact rounded monogram badge for members, trainers, products, and alerts.
class EditorialMonogram extends StatelessWidget {
  const EditorialMonogram({
    super.key,
    required this.label,
    this.size = 44,
    this.inverted = false,
    this.icon,
  });

  final String label;
  final double size;
  final bool inverted;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.editorial;
    final trimmed = label.trim();
    final initial = trimmed.isEmpty ? 'G' : trimmed[0].toUpperCase();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: inverted ? c.accent : c.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: inverted ? null : Border.all(color: c.border),
        ),
        alignment: Alignment.center,
        child: icon != null
            ? Icon(
                icon,
                size: size * 0.48,
                color: inverted ? c.accentText : c.textPrimary,
              )
            : Text(
                initial,
                style: TextStyle(
                  color: inverted ? c.accentText : c.textPrimary,
                  fontSize: size * 0.4,
                  fontWeight: FontWeight.w800,
                ),
              ),
      ),
    );
  }
}

/// Subtle metadata chip for compact 1-line specs (duration, locker, coach, calories).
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
    final c = context.editorial;
    final bg = onDark ? Colors.white.withValues(alpha: 0.1) : c.surfaceAlt;
    final fg = onDark ? c.passForeground : c.textPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: tabularStyle(
                TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Branded AppBar title with Volt monogram and role pill.
class BrandAppBarTitle extends StatelessWidget {
  const BrandAppBarTitle({super.key, required this.roleLabel});
  final String roleLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.editorial;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: c.accent,
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: Text(
              'G',
              style: TextStyle(
                color: c.accentText,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        const Flexible(
          child: Text(
            'GymGrid',
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: c.surfaceAlt,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: c.border),
          ),
          child: Text(
            roleLabel,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
              color: c.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

/// Intrinsic-height 2-column grid (collapses to 1 column on narrow phones or very large text scaling).
class AdaptiveTwoColumnGrid extends StatelessWidget {
  const AdaptiveTwoColumnGrid({
    super.key,
    required this.children,
    this.spacing = 10,
  });

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaledBase = MediaQuery.textScalerOf(context).scale(14);
        final singleColumn = constraints.maxWidth < 340 || scaledBase >= 22;
        if (singleColumn) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: spacing),
                children[i],
              ],
            ],
          );
        }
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
      },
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
    final c = context.editorial;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(subtitle!, style: TextStyle(fontSize: 12, color: c.textMuted)),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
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
    final c = context.editorial;
    return EditorialCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: c.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: c.textPrimary),
          ),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            message,
            style: TextStyle(fontSize: 13, color: c.textMuted),
            textAlign: TextAlign.center,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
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
    final c = context.editorial;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.dangerBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: c.dangerText),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(fontSize: 13, color: c.dangerText, fontWeight: FontWeight.w500),
              ),
            ),
            if (onRetry != null)
              TextButton(
                onPressed: onRetry,
                child: Text('Retry', style: TextStyle(color: c.dangerText, fontWeight: FontWeight.w700)),
              ),
          ],
        ),
      ),
    );
  }
}

class AdaptiveBody extends StatelessWidget {
  const AdaptiveBody({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: child,
      ),
    );
  }
}

class AppHeaderActions extends StatelessWidget {
  const AppHeaderActions({
    super.key,
    this.unreadCount = 0,
    this.onOpenNotifications,
    this.onOpenSettings,
  });

  final int unreadCount;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final c = context.editorial;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
          onPressed: () => deps.session.toggleTheme(Theme.of(context).brightness),
          icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
        ),
        if (onOpenNotifications != null)
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                tooltip: unreadCount > 0
                    ? 'Notifications ($unreadCount unread)'
                    : 'Notifications',
                onPressed: onOpenNotifications,
                icon: const Icon(Icons.notifications_outlined),
              ),
              if (unreadCount > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: c.accent,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: c.background, width: 1.5),
                        ),
                        child: Text(
                          unreadCount > 9 ? '9+' : '$unreadCount',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.accentText,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        if (onOpenSettings != null)
          IconButton(
            tooltip: 'Account settings',
            onPressed: onOpenSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
      ],
    );
  }
}

Future<String?> showCurrencyPickerSheet(
  BuildContext context, {
  required String currentCurrency,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _CurrencyPickerModal(currentCurrency: currentCurrency),
  );
}

class _CurrencyPickerModal extends StatefulWidget {
  const _CurrencyPickerModal({required this.currentCurrency});
  final String currentCurrency;

  @override
  State<_CurrencyPickerModal> createState() => _CurrencyPickerModalState();
}

class _CurrencyPickerModalState extends State<_CurrencyPickerModal> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = context.editorial;
    final filtered = kWorldCurrencies.where((item) {
      final q = _query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return item.code.toLowerCase().contains(q) || item.name.toLowerCase().contains(q);
    }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Select Club Currency',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search code or name (e.g. USD, PKR, EUR, AED)',
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  controller: scrollController,
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, idx) {
                    final item = filtered[idx];
                    final selected = item.code == widget.currentCurrency.toUpperCase();
                    return ListTile(
                      selected: selected,
                      minTileHeight: 48,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: selected ? c.accent : c.outline),
                      ),
                      tileColor: selected ? c.surfaceAlt : c.surface,
                      title: Text('${item.code} · ${item.name}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item.symbol,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                          if (selected) ...[
                            const SizedBox(width: 8),
                            Icon(Icons.check_circle, size: 18, color: c.textPrimary),
                          ],
                        ],
                      ),
                      onTap: () => Navigator.pop(context, item.code),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> showNotificationsSheet(
  BuildContext context, {
  required InAppNotificationsResponse data,
  required Future<void> Function(int? notificationId) onMarkRead,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) {
      final c = ctx.editorial;
      return DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Notifications (${data.unreadCount} unread)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (data.unreadCount > 0)
                      TextButton(
                        onPressed: () async {
                          await onMarkRead(null);
                          if (context.mounted) Navigator.pop(context);
                        },
                        child: const Text('Mark all read'),
                      ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (data.items.isEmpty)
                  const Expanded(
                    child: Center(
                      child: EmptyStateView(
                        icon: Icons.notifications_none,
                        title: 'All caught up',
                        message: 'No notifications at the moment.',
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      itemCount: data.items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final item = data.items[idx];
                        return EditorialCard(
                          backgroundColor: item.isRead ? c.surface : c.surfaceAlt,
                          onTap: item.isRead
                              ? null
                              : () async {
                                  await onMarkRead(item.id);
                                  if (context.mounted) Navigator.pop(context);
                                },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (!item.isRead)
                                    const StatusBadge(label: 'New', tone: BadgeTone.volt),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(item.message, style: TextStyle(fontSize: 13, color: c.textMuted)),
                              const SizedBox(height: 6),
                              Text(
                                formatDateTime(item.sentAt),
                                style: TextStyle(fontSize: 12, color: c.textMuted),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      );
    },
  );
}

class EditorialPasswordField extends StatefulWidget {
  const EditorialPasswordField({
    super.key,
    required this.controller,
    required this.labelText,
    this.helperText,
    this.prefixIcon,
    this.validator,
    this.textInputAction,
    this.onFieldSubmitted,
  });

  final TextEditingController controller;
  final String labelText;
  final String? helperText;
  final IconData? prefixIcon;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  State<EditorialPasswordField> createState() => _EditorialPasswordFieldState();
}

class _EditorialPasswordFieldState extends State<EditorialPasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscure,
      textInputAction: widget.textInputAction,
      onFieldSubmitted: widget.onFieldSubmitted,
      validator: widget.validator,
      decoration: InputDecoration(
        labelText: widget.labelText,
        helperText: widget.helperText,
        prefixIcon: widget.prefixIcon != null ? Icon(widget.prefixIcon) : null,
        suffixIcon: IconButton(
          tooltip: _obscure ? 'Show ${widget.labelText.toLowerCase()}' : 'Hide ${widget.labelText.toLowerCase()}',
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: Icon(
            _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          ),
        ),
      ),
    );
  }
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final c = ctx.editorial;
      return AlertDialog(
        backgroundColor: c.surface,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: c.errorSolid,
                    foregroundColor: c.errorOnSolid,
                  )
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
