import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/common_models.dart';
import '../../../data/models/operations_models.dart';

class AdminOpsTab extends StatefulWidget {
  const AdminOpsTab({super.key});

  @override
  State<AdminOpsTab> createState() => _AdminOpsTabState();
}

class _AdminOpsTabState extends State<AdminOpsTab> {
  bool _loading = true;
  String? _error;
  DashboardStats? _stats;
  int _productCount = 0;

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
      final res = await Future.wait([
        repo.getDashboardStats(),
        repo.listStoreProducts(),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = res[0] as DashboardStats;
        _productCount = (res[1] as PaginatedResponse<StoreProductModel>).items.length;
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
          SkeletonLoader(showHero: false, showGrid: true, rowCount: 3),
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

    return VoltScrollBody(
      onRefresh: _load,
      children: [
        // 1. Top Quick Action Bar per Appendix B
        Row(
          children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: c.onAccent,
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => context.push('/admin/store'),
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.point_of_sale_outlined, size: 18),
                      SizedBox(width: 8),
                      Text('Record Sale', style: TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.textPrimary,
                  side: BorderSide(color: c.border),
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => context.push('/admin/store'),
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_shopping_cart_rounded, size: 18),
                      SizedBox(width: 8),
                      Text('Club Store', style: TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: VoltSpacing.gap),

        // 2. Adaptive 2-Column Module Grid with Live KPI metrics per Section 5.2 & Appendix B
        AdaptiveTwoColumnGrid(
          children: [
            _OpsModuleTile(
              icon: Icons.layers_outlined,
              title: 'Plans',
              subtitle: stats != null ? ' active' : 'Membership tiers',
              onTap: () => context.push('/admin/plans'),
            ),
            _OpsModuleTile(
              icon: Icons.lock_outline_rounded,
              title: 'Lockers',
              subtitle: stats != null ? '/ used' : 'Lockers & keys',
              onTap: () => context.push('/admin/lockers'),
            ),
            _OpsModuleTile(
              icon: Icons.payments_outlined,
              title: 'Payments',
              subtitle: stats != null ? ' pending' : 'Billing & receipts',
              onTap: () => context.push('/admin/payments'),
            ),
            _OpsModuleTile(
              icon: Icons.sports_outlined,
              title: 'Trainers',
              subtitle: 'Staff roster & booking',
              onTap: () => context.push('/admin/trainers'),
            ),
            _OpsModuleTile(
              icon: Icons.bar_chart_outlined,
              title: 'Reports',
              subtitle: 'Financials & P&L',
              onTap: () => context.push('/admin/reports'),
            ),
            _OpsModuleTile(
              icon: Icons.history_outlined,
              title: 'Audit',
              subtitle: 'System logs & sweeps',
              onTap: () => context.push('/admin/audits'),
            ),
            _OpsModuleTile(
              icon: Icons.storefront_outlined,
              title: 'Store',
              subtitle: '$_productCount products in stock',
              onTap: () => context.push('/admin/store'),
            ),
          ],
        ),
        const SizedBox(height: VoltSpacing.lg),
      ],
    );
  }
}

class _OpsModuleTile extends StatelessWidget {
  const _OpsModuleTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return VoltCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 22, color: c.accent),
              ),
              Icon(Icons.chevron_right_rounded, size: 20, color: c.textMuted),
            ],
          ),
          const SizedBox(height: 14),
          Text(title, style: VoltTypography.title(c).copyWith(fontSize: 16)),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VoltTypography.caption(c, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}
