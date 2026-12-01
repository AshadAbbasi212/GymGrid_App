import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/common_models.dart';
import '../../../data/models/member_models.dart';

class TrainerAthletesTab extends StatefulWidget {
  const TrainerAthletesTab({super.key});

  @override
  State<TrainerAthletesTab> createState() => _TrainerAthletesTabState();
}

class _TrainerAthletesTabState extends State<TrainerAthletesTab> {
  bool _loading = true;
  String? _error;
  String _search = '';
  List<MemberModel> _members = const [];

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
    try {
      final res = await AppScope.of(context).trainerRepository.listAssignedMembers();
      if (mounted) setState(() => _members = res.items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _inspectAthlete(MemberModel m) async {
    try {
      final progress = await AppScope.of(context).trainerRepository.getMemberProgress(m.id);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (ctx) {
          final c = ctx.volt;
          final bp = progress.bodyProfile;
          return DraggableScrollableSheet(
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.9,
            expand: false,
            builder: (context, scroll) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: ListView(
                controller: scroll,
                children: [
                  Row(
                    children: [
                      MonogramAvatar(label: progress.memberName, inverted: true),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(progress.memberName, style: VoltTypography.h2(c)),
                            Text(
                              '${progress.memberEmail} · ${progress.planName ?? 'No plan'}',
                              style: VoltTypography.caption(c),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AdaptiveTwoColumnGrid(
                    children: [
                      StatTile(
                        label: 'Streak',
                        value: '${progress.stats.currentStreakDays}d',
                        caption: '${progress.stats.workoutsThisWeek} this week',
                        variant: StatTileVariant.highlight,
                      ),
                      StatTile(
                        label: 'BMI',
                        value: bp != null ? bp.bmi.toStringAsFixed(1) : '—',
                        caption: bp?.bmiCategory ?? 'Profile unset',
                      ),
                    ],
                  ),
                  if (bp != null) ...[
                    const SizedBox(height: 12),
                    VoltCard(
                      backgroundColor: c.segmentTrack,
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        'Body goal: ${bp.weightKg.toStringAsFixed(1)} kg · ${bp.heightCm.toStringAsFixed(0)} cm · ${bp.fitnessGoal.replaceAll('_', ' ')} (${bp.experienceLevel})',
                        style: VoltTypography.bodyStrong(c),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  const SectionHeader(title: 'Recent Workouts'),
                  const SizedBox(height: 8),
                  if (progress.recentWorkouts.isEmpty)
                    const EmptyState(
                      icon: Icons.fitness_center_outlined,
                      title: 'No Workouts Logged',
                      message: 'This athlete has not logged workouts yet.',
                    )
                  else
                    ...progress.recentWorkouts.map((w) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: VoltCard(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${w.workoutType} · ${formatShortDate(w.workoutDate)}',
                                  style: VoltTypography.title(c),
                                ),
                                if (w.exercisesSummary.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(w.exercisesSummary, style: VoltTypography.body(c)),
                                ],
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  children: [
                                    MetaPill(label: '${w.durationMinutes} min'),
                                    if (w.caloriesBurned != null)
                                      MetaPill(label: '${w.caloriesBurned} kcal'),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        )),
                ],
              ),
            ),
          );
        },
      );
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true, withFloatingNav: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;

    if (_loading) {
      return const VoltScrollBody(
        children: [
          SkeletonLoader(showHero: false, showGrid: false, rowCount: 4),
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

    final filtered = _search.isEmpty
        ? _members
        : _members.where((m) =>
            m.fullName.toLowerCase().contains(_search) ||
            m.email.toLowerCase().contains(_search)).toList();

    return VoltScrollBody(
      onRefresh: _load,
      children: [
        SectionHeader(
          title: 'Assigned Athletes (${_members.length})',
          subtitle: 'Tap an athlete to inspect body metrics and workout logs',
        ),
        const SizedBox(height: 12),
        if (_members.length > 6) ...[
          VoltTextField(
            controller: TextEditingController(text: _search),
            label: 'Search Athletes',
            hint: 'Filter by name or email',
            prefixIcon: Icons.search_rounded,
            onChanged: (q) => setState(() => _search = q.trim().toLowerCase()),
          ),
          const SizedBox(height: 12),
        ],
        if (filtered.isEmpty)
          const EmptyState(
            icon: Icons.groups_outlined,
            title: 'No Assigned Athletes',
            message: 'Members assigned to you by the Gym Admin appear here.',
          )
        else
          ...filtered.map((m) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: VoltCard(
                  padding: const EdgeInsets.all(14),
                  onTap: () => _inspectAthlete(m),
                  child: Row(
                    children: [
                      MonogramAvatar(label: m.fullName, inverted: m.isActive),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.fullName, style: VoltTypography.title(c)),
                            const SizedBox(height: 2),
                            Text(
                              m.endDate != null
                                  ? 'Plan ends ${formatShortDate(m.endDate!)}'
                                  : m.email,
                              style: VoltTypography.caption(c),
                            ),
                            const SizedBox(height: 6),
                            MetaPill(
                              label: m.membershipPlanName ?? 'No plan',
                              icon: Icons.layers_outlined,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(
                        label: m.isActive ? 'Active' : 'Inactive',
                        tone: m.isActive ? BadgeTone.success : BadgeTone.warning,
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded, color: c.textMuted),
                    ],
                  ),
                ),
              )),
      ],
    );
  }
}
