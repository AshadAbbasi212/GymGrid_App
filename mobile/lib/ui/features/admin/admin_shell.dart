import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_state.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/operations_models.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  InAppNotificationsResponse? _notifs;
  int _pendingMembersCount = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadMeta();
  }

  Future<void> _loadMeta() async {
    final repo = AppScope.of(context).adminRepository;
    try {
      final resp = await repo.getNotifications();
      if (mounted) setState(() => _notifs = resp);
    } catch (_) {
      // Non-blocking badge fetch.
    }
    try {
      final stats = await repo.getDashboardStats();
      if (mounted) setState(() => _pendingMembersCount = stats.pendingActivationCount);
    } catch (_) {
      // Non-blocking badge fetch.
    }
  }

  Future<void> _openNotifications() async {
    final repo = AppScope.of(context).adminRepository;
    final data = _notifs ?? await repo.getNotifications();
    if (!mounted) return;
    await showNotificationsSheet(
      context,
      data: data,
      onMarkRead: (id) async {
        await repo.markNotificationsRead(id);
        await _loadMeta();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context).session;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tabIndex = widget.navigationShell.currentIndex;
    final String? tabTitle = switch (tabIndex) {
      1 => 'Desk Check-In',
      2 => 'Member Directory',
      3 => 'Club Management',
      _ => null,
    };

    return VoltShellActionsScope(
      unreadCount: _notifs?.unreadCount ?? 0,
      onOpenNotifications: _openNotifications,
      onOpenSettings: () => context.push('/settings'),
      child: VoltScaffold(
        appBar: VoltPortalAppBar(
          roleLabel: 'Admin',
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
          items: [
            const PillNavItem(
              icon: Icons.dashboard_outlined,
              selectedIcon: Icons.dashboard_rounded,
              label: 'Home',
            ),
            const PillNavItem(
              icon: Icons.qr_code_scanner_outlined,
              selectedIcon: Icons.qr_code_scanner_rounded,
              label: 'Check-In',
            ),
            PillNavItem(
              icon: Icons.people_outline_rounded,
              selectedIcon: Icons.people_rounded,
              label: 'Members',
              badgeCount: _pendingMembersCount,
            ),
            const PillNavItem(
              icon: Icons.tune_outlined,
              selectedIcon: Icons.tune_rounded,
              label: 'Manage',
            ),
          ],
        ),
      ),
    );
  }
}
