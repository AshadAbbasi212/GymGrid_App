import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/common_models.dart';
import '../../../data/models/gym_models.dart';
import '../../../data/models/member_models.dart';

class MemberPlansTab extends StatefulWidget {
  const MemberPlansTab({super.key});

  @override
  State<MemberPlansTab> createState() => _MemberPlansTabState();
}

class _MemberPlansTabState extends State<MemberPlansTab> {
  bool _loading = true;
  bool _submitting = false;
  bool _requestSubmitted = false;
  String? _error;
  MemberModel? _member;
  List<MembershipPlanModel> _plans = const [];
  int? _selectedPlanId;
  String _paymentMethod = 'cash';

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
    final repo = AppScope.of(context).memberRepository;
    try {
      final results = await Future.wait([
        repo.getMyProfile(),
        repo.getMyGymPlans(),
      ]);
      if (!mounted) return;
      final profile = results[0] as MemberSelfProfile;
      final plans = results[1] as List<MembershipPlanModel>;
      setState(() {
        _member = profile.member;
        _plans = plans;
        _selectedPlanId ??=
            profile.member?.membershipPlanId ?? (plans.isNotEmpty ? plans.first.id : null);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitPlanChange() async {
    if (_selectedPlanId == null) return;
    setState(() {
      _submitting = true;
      _requestSubmitted = false;
    });
    try {
      final updated = await AppScope.of(context).memberRepository.changePlan(
            membershipPlanId: _selectedPlanId!,
            paymentMethod: _paymentMethod,
          );
      if (!mounted) return;
      setState(() {
        _member = updated;
        _requestSubmitted = true;
      });
      showAppSnack(
        context,
        'Plan change requested. Payment is pending front-desk confirmation.',
        withFloatingNav: true,
      );
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true, withFloatingNav: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;

    if (_loading) {
      return const VoltScrollBody(
        children: [
          SkeletonLoader(showHero: true, showGrid: false, rowCount: 3),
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

    if (_member == null) {
      return const VoltScrollBody(
        children: [
          EmptyState(
            icon: Icons.layers_outlined,
            title: 'No Assigned Gym',
            message: 'Ask your Gym Admin to add your membership first.',
          ),
        ],
      );
    }

    final selectedPlan = _plans.where((p) => p.id == _selectedPlanId).firstOrNull;
    final ctaLabel = selectedPlan != null
        ? 'Request ${selectedPlan.name} · ${formatMoney(selectedPlan.price, selectedPlan.gymCurrency)}'
        : 'Request Plan Update';

    return Column(
      children: [
        Expanded(
          child: VoltScrollBody(
            onRefresh: _load,
            children: [
              IdentityCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const MonogramAvatar(
                      label: 'L',
                      icon: Icons.lock_outline_rounded,
                      onIdentity: true,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_member!.gymName} Plans',
                            style: VoltTypography.title(c, color: c.onIdentityCard),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'You can renew or switch plans within ${_member!.gymName}. Changing gyms is disabled.',
                            style: VoltTypography.caption(c, color: c.onIdentityMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_requestSubmitted) ...[
                const SizedBox(height: VoltSpacing.md),
                const StatusBanner(
                  tone: BannerTone.success,
                  message: 'Request sent — awaiting gym confirmation',
                ),
              ],
              const SizedBox(height: VoltSpacing.gap),
              if (_plans.isEmpty)
                const EmptyState(
                  icon: Icons.layers_clear_outlined,
                  title: 'No Active Plans',
                  message: 'Your gym has not published active plans yet.',
                )
              else ...[
                const SectionHeader(
                  title: 'Available Tiers',
                  subtitle: 'Select a membership tier to renew or switch',
                ),
                const SizedBox(height: 10),
                ..._plans.map((plan) {
                  final isCurrent = _member!.membershipPlanId == plan.id;
                  final isSelected = _selectedPlanId == plan.id;
                  final perDay = plan.durationInDays > 0 ? plan.price / plan.durationInDays : 0.0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Semantics(
                      selected: isSelected,
                      button: true,
                      child: VoltCard(
                        borderColor: isSelected ? c.primary : c.border,
                        borderWidth: isSelected ? 2 : 1,
                        onTap: () => setState(() => _selectedPlanId = plan.id),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  isSelected
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 22,
                                  color: isSelected ? c.primary : c.textMuted,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(plan.name, style: VoltTypography.title(c)),
                                ),
                                if (isCurrent) ...[
                                  const StatusBadge(label: 'Current', tone: BadgeTone.volt),
                                  const SizedBox(width: 8),
                                ],
                                Text(
                                  formatMoney(plan.price, plan.gymCurrency),
                                  style: VoltTypography.tabular(VoltTypography.title(c)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                MetaPill(
                                  label: '${plan.durationInDays} days',
                                  icon: Icons.schedule_outlined,
                                ),
                                MetaPill(
                                  label: '${formatMoney(perDay, plan.gymCurrency)}/day',
                                  icon: Icons.trending_down_outlined,
                                ),
                              ],
                            ),
                            if (plan.description != null && plan.description!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(plan.description!, style: VoltTypography.caption(c)),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 8),
                VoltCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader(
                        title: 'Payment Method',
                        subtitle: 'Plan updates create a pending fee until confirmed at reception',
                      ),
                      const SizedBox(height: 12),
                      SegmentedTabs<String>(
                        selected: _paymentMethod,
                        onChanged: (v) => setState(() => _paymentMethod = v),
                        options: const [
                          SegmentOption(value: 'cash', label: 'Cash'),
                          SegmentOption(value: 'bank', label: 'Bank'),
                          SegmentOption(value: 'card', label: 'Card'),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ],
          ),
        ),
        if (_plans.isNotEmpty)
          StickyActionBar(
            child: PrimaryButton(
              label: ctaLabel,
              fullWidth: true,
              loading: _submitting,
              onPressed: _selectedPlanId == null ? null : _submitPlanChange,
            ),
          ),
      ],
    );
  }
}
