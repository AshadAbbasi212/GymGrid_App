import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/coaching_models.dart';
import '../../../data/models/common_models.dart';

class MemberWorkoutsTab extends StatefulWidget {
  const MemberWorkoutsTab({super.key});

  @override
  State<MemberWorkoutsTab> createState() => _MemberWorkoutsTabState();
}

class _MemberWorkoutsTabState extends State<MemberWorkoutsTab> {
  bool _loading = true;
  int _tabIndex = 0;
  String? _error;
  FitnessDashboardModel? _dashboard;
  FitnessRecommendationModel? _recommendations;
  List<WorkoutLogModel> _logs = const [];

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
        repo.getFitnessProfile(),
        repo.getRecommendations(),
        repo.listWorkouts(),
      ]);
      if (!mounted) return;
      setState(() {
        _dashboard = results[0] as FitnessDashboardModel;
        _recommendations = results[1] as FitnessRecommendationModel;
        _logs = (results[2] as PaginatedResponse<WorkoutLogModel>).items;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _logSplit(WorkoutSplitRecommendation split) async {
    try {
      await AppScope.of(context).memberRepository.logWorkout(
            workoutType: split.workoutType,
            muscleGroups: split.muscleGroups,
            exercisesSummary: split.exercisesSummary,
            durationMinutes: split.durationMinutes,
            caloriesBurned: split.estimatedCalories,
          );
      if (mounted) {
        showAppSnack(context, 'Logged ${split.workoutType}!', withFloatingNav: true);
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true, withFloatingNav: true);
    }
  }

  Future<void> _openBodyProfileSheet() async {
    final existing = _dashboard?.profile;
    final weightCtrl = TextEditingController(
      text: existing != null ? existing.weightKg.toStringAsFixed(1) : '72',
    );
    final heightCtrl = TextEditingController(
      text: existing != null ? existing.heightCm.toStringAsFixed(1) : '175',
    );
    final ageCtrl = TextEditingController(text: existing?.age?.toString() ?? '26');
    final notesCtrl = TextEditingController(text: existing?.injuriesOrNotes ?? '');
    String goal = existing?.fitnessGoal ?? 'general_fitness';
    String level = existing?.experienceLevel ?? 'beginner';
    int daysPerWeek = existing?.workoutDaysPerWeek ?? 4;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Body Profile & Goals', style: VoltTypography.h2(ctx.volt)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: VoltTextField(
                        controller: weightCtrl,
                        label: 'Weight (kg)',
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: VoltTextField(
                        controller: heightCtrl,
                        label: 'Height (cm)',
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: VoltTextField(
                        controller: ageCtrl,
                        label: 'Age',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: goal,
                  decoration: const InputDecoration(labelText: 'Fitness Goal'),
                  items: const [
                    DropdownMenuItem(value: 'fat_loss', child: Text('Fat Loss')),
                    DropdownMenuItem(value: 'muscle_gain', child: Text('Muscle Gain')),
                    DropdownMenuItem(value: 'strength', child: Text('Strength')),
                    DropdownMenuItem(value: 'endurance', child: Text('Endurance')),
                    DropdownMenuItem(value: 'general_fitness', child: Text('General Fitness')),
                  ],
                  onChanged: (v) => setModalState(() => goal = v ?? goal),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: level,
                        decoration: const InputDecoration(labelText: 'Experience'),
                        items: const [
                          DropdownMenuItem(value: 'beginner', child: Text('Beginner')),
                          DropdownMenuItem(value: 'intermediate', child: Text('Intermediate')),
                          DropdownMenuItem(value: 'advanced', child: Text('Advanced')),
                        ],
                        onChanged: (v) => setModalState(() => level = v ?? level),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: daysPerWeek,
                        decoration: const InputDecoration(labelText: 'Days / Week'),
                        items: List.generate(
                          7,
                          (i) => DropdownMenuItem(value: i + 1, child: Text('${i + 1} days')),
                        ),
                        onChanged: (v) => setModalState(() => daysPerWeek = v ?? daysPerWeek),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                VoltTextField(controller: notesCtrl, label: 'Injuries / Notes (optional)'),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Save Body Profile',
                  fullWidth: true,
                  onPressed: () async {
                    final w = double.tryParse(weightCtrl.text) ?? 0;
                    final h = double.tryParse(heightCtrl.text) ?? 0;
                    if (w <= 15 || h <= 80) {
                      showAppSnack(
                        ctx,
                        'Enter weight (> 15 kg) and height (> 80 cm).',
                        isError: true,
                      );
                      return;
                    }
                    await AppScope.of(context).memberRepository.saveBodyProfile(
                          weightKg: w,
                          heightCm: h,
                          age: int.tryParse(ageCtrl.text),
                          fitnessGoal: goal,
                          experienceLevel: level,
                          workoutDaysPerWeek: daysPerWeek,
                          injuriesOrNotes: notesCtrl.text,
                        );
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved == true) await _load();
  }

  Future<void> _openLogWorkoutSheet() async {
    final typeCtrl = TextEditingController(text: 'Full Body');
    final musclesCtrl = TextEditingController(text: 'Chest, Back, Legs');
    final summaryCtrl = TextEditingController();
    final durationCtrl = TextEditingController(text: '45');
    final caloriesCtrl = TextEditingController(text: '320');

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Log Daily Workout', style: VoltTypography.h2(ctx.volt)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ('Leg Day', 'Quads, Hamstrings, Glutes'),
                  ('Chest Day', 'Chest, Shoulders, Triceps'),
                  ('Back + Biceps', 'Lats, Mid-back, Biceps'),
                  ('Cardio', 'Heart Rate Zone 2-3'),
                  ('Full Body', 'Compound Push/Pull/Legs'),
                ].map((preset) {
                  return ActionChip(
                    label: Text(preset.$1),
                    onPressed: () {
                      typeCtrl.text = preset.$1;
                      musclesCtrl.text = preset.$2;
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              VoltTextField(controller: typeCtrl, label: 'Workout Type'),
              const SizedBox(height: 10),
              VoltTextField(controller: musclesCtrl, label: 'Muscle Groups'),
              const SizedBox(height: 10),
              VoltTextField(
                controller: summaryCtrl,
                label: 'Exercises & Sets',
                hint: 'Squat 4x8, RDL 3x10, Calf Raises 4x15',
                maxLines: 2,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: VoltTextField(
                      controller: durationCtrl,
                      label: 'Duration (min)',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: VoltTextField(
                      controller: caloriesCtrl,
                      label: 'Calories (optional)',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Save Workout',
                fullWidth: true,
                onPressed: () async {
                  if (typeCtrl.text.trim().length < 2) {
                    showAppSnack(ctx, 'Enter a workout type (min 2 characters).', isError: true);
                    return;
                  }
                  await AppScope.of(context).memberRepository.logWorkout(
                        workoutType: typeCtrl.text,
                        muscleGroups: musclesCtrl.text,
                        exercisesSummary: summaryCtrl.text,
                        durationMinutes: int.tryParse(durationCtrl.text) ?? 45,
                        caloriesBurned: int.tryParse(caloriesCtrl.text),
                      );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
              ),
            ],
          ),
        ),
      ),
    );
    if (created == true) await _load();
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

    final stats = _dashboard?.stats;
    final profile = _dashboard?.profile;
    final rec = _recommendations;

    return VoltScrollBody(
      onRefresh: _load,
      children: [
        SegmentedTabs<int>(
          selected: _tabIndex,
          onChanged: (v) => setState(() => _tabIndex = v),
          options: const [
            SegmentOption(value: 0, label: 'Today'),
            SegmentOption(value: 1, label: 'Log'),
            SegmentOption(value: 2, label: 'Progress'),
          ],
        ),
        const SizedBox(height: VoltSpacing.gap),

        // TAB 0: TODAY (Streak, BMI, AI Coach Focus)
        if (_tabIndex == 0) ...[
          AdaptiveTwoColumnGrid(
            children: [
              StatTile(
                label: 'Workout Streak',
                value: '${stats?.currentStreakDays ?? 0} days',
                caption: '${stats?.workoutsThisWeek ?? 0} this week',
                icon: Icons.local_fire_department_outlined,
                variant: StatTileVariant.highlight,
              ),
              StatTile(
                label: 'Body BMI',
                value: profile != null ? profile.bmi.toStringAsFixed(1) : 'Set up',
                caption: profile?.bmiCategory ?? 'Tap to configure',
                icon: Icons.monitor_weight_outlined,
                onTap: _openBodyProfileSheet,
              ),
            ],
          ),
          const SizedBox(height: VoltSpacing.gap),
          if (rec != null) ...[
            IdentityCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(
                        'AI Coach · Today\'s Focus',
                        style: VoltTypography.title(c, color: c.onIdentityCard).copyWith(fontSize: 16),
                      ),
                      StatusBadge(
                        label: '${rec.dailyCalorieTarget} kcal · ${rec.proteinTargetG}g protein',
                        tone: BadgeTone.volt,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    rec.todaysFocus.title,
                    style: VoltTypography.h1(c, color: c.onIdentityCard).copyWith(fontSize: 22),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    rec.todaysFocus.exercisesSummary,
                    style: VoltTypography.body(c, color: c.onIdentityMuted),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      MetaPill(
                        label: '${rec.todaysFocus.durationMinutes} min',
                        icon: Icons.schedule_outlined,
                        onDark: true,
                      ),
                      MetaPill(
                        label: '~${rec.todaysFocus.estimatedCalories} kcal',
                        icon: Icons.local_fire_department_outlined,
                        onDark: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    rec.todaysFocus.rationale,
                    style: VoltTypography.caption(c, color: c.onIdentityMuted),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: c.accent,
                            foregroundColor: c.onAccent,
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          ),
                          onPressed: () => _logSplit(rec.todaysFocus),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('1-Tap Log Workout', maxLines: 1, softWrap: false),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.onIdentityCard,
                          side: BorderSide(color: c.onIdentityCard.withValues(alpha: 0.45)),
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                        onPressed: _openBodyProfileSheet,
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Body Profile', maxLines: 1, softWrap: false),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],

        // TAB 1: LOG (Daily workout history with + Log button & overflow menu)
        if (_tabIndex == 1) ...[
          SectionHeader(
            title: 'Daily Workout Log',
            subtitle: 'Total sessions: ${stats?.totalWorkouts ?? _logs.length}',
            trailing: PrimaryButton(
              label: '+ Log',
              size: ButtonSize.medium,
              onPressed: _openLogWorkoutSheet,
            ),
          ),
          const SizedBox(height: 10),
          if (_logs.isEmpty)
            const EmptyState(
              icon: Icons.fitness_center_outlined,
              title: 'No Workouts Logged',
              message: 'Log your first session or tap 1-Tap Log Workout on the Today tab.',
            )
          else
            ..._logs.map((w) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: VoltCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const MonogramAvatar(
                        label: 'W',
                        icon: Icons.fitness_center_outlined,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${w.workoutType} · ${formatShortDate(w.workoutDate)}',
                              style: VoltTypography.title(c),
                            ),
                            if (w.muscleGroups.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(w.muscleGroups, style: VoltTypography.caption(c)),
                            ],
                            if (w.exercisesSummary.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(w.exercisesSummary, style: VoltTypography.body(c)),
                            ],
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                MetaPill(
                                  label: '${w.durationMinutes} min',
                                  icon: Icons.schedule_outlined,
                                ),
                                if (w.caloriesBurned != null)
                                  MetaPill(
                                    label: '${w.caloriesBurned} kcal',
                                    icon: Icons.local_fire_department_outlined,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      OverflowMenuButton(
                        tooltip: 'Options for ${w.workoutType}',
                        items: [
                          OverflowMenuItem(
                            label: 'Delete workout log',
                            icon: Icons.delete_outline_rounded,
                            isDestructive: true,
                            onTap: () async {
                              final ok = await showConfirmDialog(
                                context,
                                title: 'Delete workout log?',
                                message: 'Remove ${w.workoutType} from your training history?',
                                confirmLabel: 'Delete log',
                                destructive: true,
                              );
                              if (!ok || !context.mounted) return;
                              await AppScope.of(context).memberRepository.deleteWorkout(w.id);
                              if (context.mounted) {
                                showAppSnack(context, 'Removed workout log.', withFloatingNav: true);
                              }
                              await _load();
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],

        // TAB 2: PROGRESS (Weekly Volume Trend sparkline & Body Profile summary)
        if (_tabIndex == 2) ...[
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
                              'Weekly Volume Trend',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VoltTypography.title(c).copyWith(fontSize: 13.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const StatusBadge(label: '4,850 kg · +12%', tone: BadgeTone.success),
                  ],
                ),
                const SizedBox(height: 12),
                VoltSparkline(
                  data: const [2400.0, 3100.0, 2850.0, 4200.0, 3900.0, 4600.0, 4850.0],
                  height: 44,
                  lineColor: c.accent,
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('4 wks ago', style: VoltTypography.caption(c, color: c.textMuted)),
                    Text('2 wks ago', style: VoltTypography.caption(c, color: c.textMuted)),
                    Text('This Week (PR)', style: VoltTypography.caption(c, color: c.accent)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: VoltSpacing.gap),
          VoltCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Body Profile & Composition', style: VoltTypography.title(c)),
                    TextAction(
                      label: 'Edit',
                      onPressed: _openBodyProfileSheet,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (profile != null)
                  AdaptiveTwoColumnGrid(
                    children: [
                      StatTile(
                        label: 'Current Weight',
                        value: '${profile.weightKg.toStringAsFixed(1)} kg',
                      ),
                      StatTile(
                        label: 'Height',
                        value: '${profile.heightCm.toStringAsFixed(0)} cm',
                      ),
                      StatTile(
                        label: 'Schedule',
                        value: '${profile.workoutDaysPerWeek} days / wk',
                      ),
                      StatTile(
                        label: 'Fitness Goal',
                        value: profile.fitnessGoal.replaceAll('_', ' ').toUpperCase(),
                      ),
                    ],
                  )
                else
                  Text(
                    'Configure your weight and height to track Body Mass Index and calories.',
                    style: VoltTypography.caption(c),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: VoltSpacing.lg),
      ],
    );
  }
}
