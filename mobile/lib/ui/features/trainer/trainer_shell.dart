import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_state.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/operations_models.dart';

class TrainerShell extends StatefulWidget {
  const TrainerShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<TrainerShell> createState() => _TrainerShellState();
}

class _TrainerShellState extends State<TrainerShell> {
  InAppNotificationsResponse? _notifs;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      final resp = await AppScope.of(context).trainerRepository.getNotifications();
      if (mounted) setState(() => _notifs = resp);
    } catch (_) {
      // Non-blocking badge fetch.
    }
  }

  Future<void> _openNotifications() async {
    final repo = AppScope.of(context).trainerRepository;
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
      1 => 'Client Bookings',
      2 => 'Assigned Athletes',
      3 => 'Schedule Slots',
      _ => null,
    };

    return VoltShellActionsScope(
      unreadCount: _notifs?.unreadCount ?? 0,
      onOpenNotifications: _openNotifications,
      onOpenSettings: () => context.push('/settings'),
      child: VoltScaffold(
        appBar: VoltPortalAppBar(
          roleLabel: 'Trainer',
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
              icon: Icons.dashboard_outlined,
              selectedIcon: Icons.dashboard_rounded,
              label: 'Today',
            ),
            PillNavItem(
              icon: Icons.event_note_outlined,
              selectedIcon: Icons.event_note_rounded,
              label: 'Bookings',
            ),
            PillNavItem(
              icon: Icons.groups_outlined,
              selectedIcon: Icons.groups_rounded,
              label: 'Athletes',
            ),
            PillNavItem(
              icon: Icons.schedule_outlined,
              selectedIcon: Icons.schedule_rounded,
              label: 'Slots',
            ),
          ],
        ),
      ),
    );
  }
}
