import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/common_models.dart';
import '../../../data/models/gym_models.dart';
import '../../../data/models/operations_models.dart';

class AdminDashboardTab extends StatefulWidget {
  const AdminDashboardTab({super.key});

  @override
  State<AdminDashboardTab> createState() => _AdminDashboardTabState();
}

class _AdminDashboardTabState extends State<AdminDashboardTab> {
  bool _loading = true;
  String? _error;
  GymModel? _gym;
  DashboardStats? _stats;
  String _period = 'month';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = AppScope.of(context).adminRepository;
    try {
      final results = await Future.wait([
        repo.getMyGym(),
        repo.getDashboardStats(),
      ]);
      if (!mounted) return;
      setState(() {
        _gym = results[0] as GymModel?;
        _stats = results[1] as DashboardStats;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;

    if (_loading) {
      return const VoltScrollBody(
        children: [
          SkeletonLoader(showHero: true, showGrid: true, rowCount: 2),
        ],
      );
    }

    if (_error != null) {
      return VoltScrollBody(
        onRefresh: _load,
        children: [
          ErrorBanner(message: _error!, onRetry: _load),
        ],
      );
    }

    final stats = _stats;
    if (stats == null) return const SizedBox.shrink();

    final user = AppScope.of(context).session.user;
    final userName = user?.fullName.split(' ').first ?? 'Admin';
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : (hour < 17 ? 'Good afternoon' : 'Good evening');

    return VoltScrollBody(
      onRefresh: _load,
      children: [
        // 1. Context Header & Greeting
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$greeting, $userName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VoltTypography.h2(c).copyWith(fontSize: 20),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _gym?.name ?? 'Gym Operations',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VoltTypography.caption(c),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PulseDot(size: 6),
                  const SizedBox(width: 6),
                  Text(
                    'LIVE',
                    style: VoltTypography.label(c).copyWith(fontSize: 10, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Period selector (Today / Week / Month)
        SegmentedTabs<String>(
          selected: _period,
          onChanged: (p) => setState(() => _period = p),
          options: const [
            SegmentOption(value: 'today', label: 'Today'),
            SegmentOption(value: 'week', label: 'This Week'),
            SegmentOption(value: 'month', label: 'This Month'),
          ],
        ),
        const SizedBox(height: VoltSpacing.gap),

        // 2. Revenue Hero Card with Trend Sparkline
        VoltCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    _period == 'today'
                        ? 'Estimated Revenue (Today)'
                        : (_period == 'week'
                            ? 'Revenue This Week'
                            : 'Revenue This Month'),
                    style: VoltTypography.caption(c, color: c.textMuted).copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const StatusBadge(label: '+18% Peak', tone: BadgeTone.success),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatMoney(stats.revenueThisMonth, stats.currency),
                  style: VoltTypography.tabular(
                    VoltTypography.statNumber(c).copyWith(fontSize: 32),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              VoltSparkline(
                data: const [18.0, 24.0, 22.0, 32.0, 39.0, 36.0, 52.0],
                height: 44,
                lineColor: Theme.of(context).brightness == Brightness.dark
                    ? c.accent
                    : c.primary,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${stats.pendingPaymentsCount} pending desk verification',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: VoltTypography.caption(c, color: c.textMuted).copyWith(fontSize: 11),
                    ),
                  ),
                  InkWell(
                    onTap: () => context.push('/admin/payments'),
                    child: Text(
                      'View Ledger →',
                      style: VoltTypography.caption(c, color: c.accent).copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: VoltSpacing.gap),

        // 3. Needs Attention Card (Actionable high priority item)
        if (stats.pendingPaymentsCount > 0)
          UrgentAttentionCard(
            title: 'Fee Confirmations Pending',
            description: '${stats.pendingPaymentsCount} payment(s) awaiting front desk confirmation.',
            actionLabel: 'Review Payments',
            badgeText: '${stats.pendingPaymentsCount} Pending',
            tone: BadgeTone.warning,
            icon: Icons.payments_outlined,
            onAction: () => context.push('/admin/payments'),
          )
        else if (stats.expiringSoon > 0)
          UrgentAttentionCard(
            title: 'Memberships Expiring Soon',
            description: '${stats.expiringSoon} member(s) expiring within 7 days.',
            actionLabel: 'View Members',
            badgeText: '${stats.expiringSoon} Expiring',
            tone: BadgeTone.neutral,
            icon: Icons.schedule_rounded,
            onAction: () => StatefulNavigationShell.of(context).goBranch(2),
          )
        else
          UrgentAttentionCard(
            title: 'All Clear · Operations Normal',
            description: 'All member accounts, dues, and lockers are up to date.',
            actionLabel: 'View Directory',
            badgeText: 'All Clear',
            tone: BadgeTone.success,
            icon: Icons.check_circle_outline_rounded,
            onAction: () => StatefulNavigationShell.of(context).goBranch(2),
          ),
        const SizedBox(height: VoltSpacing.gap),

        // 4. Primary Quick Actions Shortcuts
        const SectionHeader(
          title: 'Quick Actions',
          subtitle: 'Desk shortcuts & high-frequency workflows',
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _QuickActionCard(
                icon: Icons.qr_code_scanner_rounded,
                label: 'Scan QR',
                onTap: () => StatefulNavigationShell.of(context).goBranch(1),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickActionCard(
                icon: Icons.person_add_alt_1_rounded,
                label: 'Enroll Member',
                onTap: () => StatefulNavigationShell.of(context).goBranch(2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickActionCard(
                icon: Icons.point_of_sale_rounded,
                label: 'Record Sale',
                onTap: () => StatefulNavigationShell.of(context).goBranch(3),
              ),
            ),
          ],
        ),
        const SizedBox(height: VoltSpacing.gap),

        // 5. Club Pulse 2x2 Metric Grid
        const SectionHeader(
          title: 'Club Pulse',
          subtitle: 'Live membership & billing snapshot',
        ),
        const SizedBox(height: 10),
        AdaptiveTwoColumnGrid(
          children: [
            StatTile(
              icon: Icons.people_outline_rounded,
              label: 'Active Members',
              value: '${stats.activeMembers}',
              caption: 'of ${stats.totalMembers} total',
              onTap: () => StatefulNavigationShell.of(context).goBranch(2),
            ),
            StatTile(
              icon: Icons.lock_outline_rounded,
              label: 'Locker Occupancy',
              value: '${stats.occupiedLockers} / ${stats.totalLockers}',
              caption: '${stats.availableLockers} open lockers',
              onTap: () => context.push('/admin/lockers'),
            ),
            StatTile(
              icon: Icons.schedule_rounded,
              label: 'Expiring in 7 days',
              value: '${stats.expiringSoon}',
              caption: '${stats.expiredMembers} expired',
              onTap: () => StatefulNavigationShell.of(context).goBranch(2),
            ),
            StatTile(
              icon: Icons.warning_amber_rounded,
              label: 'Unpaid / Overdue',
              value: '${stats.unpaidOrOverdueCount}',
              caption: formatMoney(stats.pendingPaymentsAmount, stats.currency),
              variant: stats.unpaidOrOverdueCount > 0
                  ? StatTileVariant.warning
                  : StatTileVariant.standard,
              onTap: () => context.push('/admin/payments'),
            ),
          ],
        ),
        const SizedBox(height: VoltSpacing.gap),

        // 6. Weekly Floor Traffic Sparkline Card
        VoltCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 200),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const PulseDot(size: 6),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Weekly Floor Traffic',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VoltTypography.title(c).copyWith(fontSize: 13.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const StatusBadge(label: '+18% Peak', tone: BadgeTone.success),
                ],
              ),
              const SizedBox(height: 12),
              VoltSparkline(
                data: const [18.0, 26.0, 22.0, 38.0, 42.0, 35.0, 56.0],
                height: 44,
                lineColor: c.accent,
              ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text('Mon', style: VoltTypography.caption(c, color: c.textMuted)),
                  Text('Wed', style: VoltTypography.caption(c, color: c.textMuted)),
                  Text('Fri', style: VoltTypography.caption(c, color: c.textMuted)),
                  Text('Sun (Peak)', style: VoltTypography.caption(c, color: c.accent)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: VoltSpacing.gap),

      ],
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          triggerVoltHaptic(HapticFeedbackType.light);
          onTap();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22, color: c.textPrimary),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: VoltTypography.label(c).copyWith(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
