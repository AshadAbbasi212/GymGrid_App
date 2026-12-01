import 'package:material_ui/material_ui.dart';

import '../theme/volt_colors.dart';
import '../theme/volt_spacing.dart';
import '../theme/volt_typography.dart';
import 'volt_polish.dart';

/// Top header for tab shells: club/context caption + h1 greeting/title on left;
/// notification bell and Settings avatar button on right (no theme toggle here).
class ShellHeader extends StatelessWidget {
  const ShellHeader({
    super.key,
    required this.overline,
    required this.title,
    this.unreadCount = 0,
    this.avatarLabel = 'U',
    this.onOpenNotifications,
    this.onOpenSettings,
  });

  final String overline;
  final String title;
  final int unreadCount;
  final String avatarLabel;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                overline,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VoltTypography.caption(c).copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: VoltTypography.h1(c),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (onOpenNotifications != null)
          _HeaderIconButton(
            tooltip: unreadCount > 0
                ? 'Notifications, $unreadCount new'
                : 'Notifications',
            onPressed: onOpenNotifications!,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(Icons.notifications_outlined, size: 22, color: c.textPrimary),
                if (unreadCount > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: c.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.surface, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (onOpenSettings != null) ...[
          const SizedBox(width: 8),
          Tooltip(
            message: 'Account settings',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onOpenSettings,
                child: Semantics(
                  button: true,
                  label: 'Account settings',
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: c.primary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      avatarLabel.isEmpty ? 'U' : avatarLabel[0].toUpperCase(),
                      style: VoltTypography.title(c, color: c.onPrimary).copyWith(fontSize: 16),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.tooltip,
    required this.onPressed,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            triggerVoltHaptic(HapticFeedbackType.light);
            onPressed();
          },
          child: Semantics(
            button: true,
            label: tooltip,
            excludeSemantics: true,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: isDark ? null : Border.all(color: c.border, width: 1),
              ),
              alignment: Alignment.center,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// AppBar for pushed screens with back arrow, h2 title, and optional actions.
class VoltAppBar extends StatelessWidget implements PreferredSizeWidget {
  const VoltAppBar({
    super.key,
    required this.title,
    this.actions,
    this.automaticallyImplyLeading = true,
  });

  final String title;
  final List<Widget>? actions;
  final bool automaticallyImplyLeading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return AppBar(
      backgroundColor: c.bg,
      foregroundColor: c.textPrimary,
      automaticallyImplyLeading: automaticallyImplyLeading,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: Text(
        title,
        style: VoltTypography.h2(c).copyWith(fontSize: 18),
      ),
      actions: actions,
    );
  }
}

class PillNavItem {
  const PillNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final int badgeCount;
}

/// Floating pill navigation bar shared across Admin, Member, and Trainer shells.
class FloatingPillNav extends StatelessWidget {
  const FloatingPillNav({
    super.key,
    required this.selectedIndex,
    required this.items,
    required this.onSelected,
  });

  final int selectedIndex;
  final List<PillNavItem> items;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        VoltSpacing.navHorizontalMargin,
        0,
        VoltSpacing.navHorizontalMargin,
        VoltSpacing.navBottomMargin + bottomInset,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: VoltSpacing.maxContentWidth),
          child: Container(
            height: VoltSpacing.navHeight,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(VoltRadius.navPill),
              border: isDark ? null : Border.all(color: c.border, width: 1),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: _PillNavButton(
                      item: items[i],
                      selected: i == selectedIndex,
                      onTap: () => onSelected(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PillNavButton extends StatelessWidget {
  const _PillNavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final PillNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final fg = selected ? c.navActiveFg : c.navInactive;
    return Semantics(
      button: true,
      selected: selected,
      label: item.badgeCount > 0 ? '${item.label}, ${item.badgeCount} pending' : item.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(VoltRadius.navItemPill),
          onTap: onTap,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            constraints: const BoxConstraints(minWidth: 64, minHeight: 52),
            decoration: BoxDecoration(
              color: selected ? c.navActiveBg : Colors.transparent,
              borderRadius: BorderRadius.circular(VoltRadius.navItemPill),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(selected ? item.selectedIcon : item.icon, size: 22, color: fg),
                      if (item.badgeCount > 0)
                        Positioned(
                          right: -5,
                          top: -3,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: selected ? c.navActiveFg : c.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.label,
                    maxLines: 1,
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.25),
                    style: VoltTypography.label(c, color: fg).copyWith(fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SegmentOption<T> {
  const SegmentOption({required this.value, required this.label});
  final T value;
  final String label;
}

/// Pill-style segmented switcher reading segmentTrack / segmentActiveBg / segmentActiveFg.
class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<SegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.segmentTrack,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: options.map((opt) {
          final isSelected = opt.value == selected;
          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              child: InkWell(
                borderRadius: BorderRadius.circular(11),
                onTap: () => onChanged(opt.value),
                child: AnimatedContainer(
                  duration: disableAnim ? Duration.zero : const Duration(milliseconds: 180),
                  constraints: const BoxConstraints(minHeight: 42),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? c.segmentActiveBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    opt.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VoltTypography.label(
                      c,
                      color: isSelected ? c.segmentActiveFg : c.textPrimary,
                    ).copyWith(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class FilterChipItem<T> {
  const FilterChipItem({required this.value, required this.label});
  final T value;
  final String label;
}

/// Horizontally scrollable filter chips with check icon on selected & soft trailing fade.
class FilterChipsRow<T> extends StatelessWidget {
  const FilterChipsRow({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<FilterChipItem<T>> items;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: items.map((item) {
          final isSelected = item.value == selected;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
              button: true,
              selected: isSelected,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onSelected(item.value),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? c.segmentActiveBg : c.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected ? c.segmentActiveBg : c.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected) ...[
                        Icon(Icons.check_rounded, size: 15, color: c.segmentActiveFg),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        item.label,
                        style: VoltTypography.label(
                          c,
                          color: isSelected ? c.segmentActiveFg : c.textPrimary,
                        ).copyWith(fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Branded GymGrid app logo rendered from the bundled vector-crisp PNG asset.
class GymGridLogo extends StatelessWidget {
  const GymGridLogo({super.key, this.size = 32, this.radius = 9});

  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        'assets/images/gymgrid_logo.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}

/// Pinned portal AppBar matching the GymGrid Editorial Volt guide:
/// Streamlined header supporting brand logo on Home, clean title on secondary tabs,
/// and maximum 2 trailing actions per Rule G1.
class VoltPortalAppBar extends StatelessWidget implements PreferredSizeWidget {
  const VoltPortalAppBar({
    super.key,
    required this.roleLabel,
    required this.isDark,
    this.unreadCount = 0,
    this.titleText,
    this.showBrand = true,
    this.onToggleTheme,
    required this.onOpenNotifications,
    required this.onOpenSettings,
    this.actions,
  });

  final String roleLabel;
  final bool isDark;
  final int unreadCount;
  final String? titleText;
  final bool showBrand;
  final VoidCallback? onToggleTheme;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenSettings;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final bool displayBrand = showBrand && (titleText == null);

    return AppBar(
      titleSpacing: VoltSpacing.screen,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: displayBrand
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const GymGridLogo(size: 30, radius: 9),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'GymGrid',
                    overflow: TextOverflow.ellipsis,
                    style: VoltTypography.h2(c).copyWith(fontSize: 17),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: c.segmentTrack,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: c.border),
                  ),
                  child: Text(
                    roleLabel,
                    style: VoltTypography.label(c).copyWith(fontSize: 11),
                  ),
                ),
              ],
            )
          : Text(
              titleText ?? 'GymGrid',
              overflow: TextOverflow.ellipsis,
              style: VoltTypography.h2(c).copyWith(fontSize: 18),
            ),
      actions: actions ??
          [
            IconButton(
              tooltip: unreadCount > 0 ? 'Notifications, $unreadCount new' : 'Notifications',
              onPressed: onOpenNotifications,
              icon: Badge(
                isLabelVisible: unreadCount > 0,
                label: Text('$unreadCount'),
                child: const Icon(Icons.notifications_outlined, size: 21),
              ),
            ),
            IconButton(
              tooltip: 'Account settings',
              onPressed: onOpenSettings,
              icon: const Icon(Icons.settings_outlined, size: 21),
            ),
            const SizedBox(width: 4),
          ],
    );
  }
}

/// Clean docked bottom NavigationBar matching the Editorial Volt PDF guide.
class VoltBottomNav extends StatelessWidget {
  const VoltBottomNav({
    super.key,
    required this.selectedIndex,
    required this.items,
    required this.onSelected,
  });

  final int selectedIndex;
  final List<PillNavItem> items;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      child: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (idx) {
          triggerVoltHaptic(HapticFeedbackType.selection);
          onSelected(idx);
        },
        destinations: [
          for (final item in items)
            NavigationDestination(
              icon: item.badgeCount > 0
                  ? Badge(
                      label: Text('${item.badgeCount}'),
                      child: Icon(item.icon),
                    )
                  : Icon(item.icon),
              selectedIcon: item.badgeCount > 0
                  ? Badge(
                      label: Text('${item.badgeCount}'),
                      child: Icon(item.selectedIcon),
                    )
                  : Icon(item.selectedIcon),
              label: item.label,
            ),
        ],
      ),
    );
  }
}

/// Exposes shell-level notification bell & settings actions to tab screens.
class VoltShellActionsScope extends InheritedWidget {
  const VoltShellActionsScope({
    super.key,
    required this.unreadCount,
    required this.onOpenNotifications,
    required this.onOpenSettings,
    required super.child,
  });

  final int unreadCount;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenSettings;

  static VoltShellActionsScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<VoltShellActionsScope>();

  @override
  bool updateShouldNotify(VoltShellActionsScope oldWidget) =>
      unreadCount != oldWidget.unreadCount;
}
