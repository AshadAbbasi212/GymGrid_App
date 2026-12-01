import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_state.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/operations_models.dart';

class MemberShell extends StatefulWidget {
  const MemberShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<MemberShell> createState() => _MemberShellState();
}

class _MemberShellState extends State<MemberShell> {
  InAppNotificationsResponse? _notifs;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      final resp = await AppScope.of(context).memberRepository.getNotifications();
      if (mounted) setState(() => _notifs = resp);
    } catch (_) {
      // Non-blocking badge fetch.
    }
  }

  Future<void> _openNotifications() async {
    final repo = AppScope.of(context).memberRepository;
    final data = _notifs ?? await repo.getNotifications();
    if (!mounted) return;
    await showNotificationsSheet(
      context,
      data: data,
      onMarkRead: (id) async {
        await repo.markNotificationsRead(id);
        await _loadNotifications();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context).session;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tabIndex = widget.navigationShell.currentIndex;
    final String? tabTitle = switch (tabIndex) {
      1 => 'Daily Workout',
      2 => 'Membership Plans',
      3 => 'Club Store',
      _ => null,
    };

    return VoltShellActionsScope(
      unreadCount: _notifs?.unreadCount ?? 0,
      onOpenNotifications: _openNotifications,
      onOpenSettings: () => context.push('/settings'),
      child: VoltScaffold(
        appBar: VoltPortalAppBar(
          roleLabel: 'Member',
          isDark: isDark,
          titleText: tabTitle,
          showBrand: tabIndex == 0,
          unreadCount: _notifs?.unreadCount ?? 0,
          onToggleTheme: () => session.toggleTheme(Theme.of(context).brightness),
          onOpenNotifications: _openNotifications,
          onOpenSettings: () => context.push('/settings'),
        ),
        body: widget.navigationShell,
        bottomBar: VoltBottomNav(
          selectedIndex: widget.navigationShell.currentIndex,
          onSelected: (idx) => widget.navigationShell.goBranch(
            idx,
            initialLocation: idx == widget.navigationShell.currentIndex,
          ),
          items: const [
            PillNavItem(
              icon: Icons.qr_code_2_outlined,
              selectedIcon: Icons.qr_code_2_rounded,
              label: 'Pass',
            ),
            PillNavItem(
              icon: Icons.fitness_center_outlined,
              selectedIcon: Icons.fitness_center_rounded,
              label: 'Workouts',
            ),
            PillNavItem(
              icon: Icons.layers_outlined,
              selectedIcon: Icons.layers_rounded,
              label: 'Plans',
            ),
            PillNavItem(
              icon: Icons.shopping_bag_outlined,
              selectedIcon: Icons.shopping_bag_rounded,
              label: 'Shop',
            ),
          ],
        ),
      ),
    );
  }
}
