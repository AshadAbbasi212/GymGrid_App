import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/coaching_models.dart';
import '../../../data/models/common_models.dart';

class MemberTrainersScreen extends StatefulWidget {
  const MemberTrainersScreen({super.key});

  @override
  State<MemberTrainersScreen> createState() => _MemberTrainersScreenState();
}

class _MemberTrainersScreenState extends State<MemberTrainersScreen> {
  bool _loading = true;
  int _tabIndex = 0;
  String? _error;
  List<TrainerModel> _trainers = const [];
  List<TrainerBookingModel> _bookings = const [];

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
      final res = await Future.wait([
        repo.listClubTrainers(),
        repo.listMyBookings(),
      ]);
      if (!mounted) return;
      setState(() {
        _trainers = (res[0] as PaginatedResponse<TrainerModel>).items;
        _bookings = (res[1] as PaginatedResponse<TrainerBookingModel>).items;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _bookTrainer(TrainerModel trainer) async {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    final startCtrl = TextEditingController(
      text: trainer.availabilities.isNotEmpty ? trainer.availabilities.first.startTime : '10:00',
    );
    final notesCtrl = TextEditingController();
    int duration = 60;

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final c = ctx.volt;
          return Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Book ${trainer.fullName}', style: VoltTypography.h2(c)),
                  Text(trainer.specialty, style: VoltTypography.caption(c)),
                  if (trainer.availabilities.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('Pick a time inside an open slot:', style: VoltTypography.caption(c)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: trainer.availabilities
                          .where((s) => s.isActive)
                          .map((s) => ActionChip(
                                label: Text('${weekdayName(s.dayOfWeek)} ${s.startTime}'),
                                onPressed: () => setModal(() => startCtrl.text = s.startTime),
                              ))
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SecondaryButton(
                    label: 'Session Date: ${formatShortDate(selectedDate)}',
                    icon: Icons.calendar_today_outlined,
                    fullWidth: true,
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: selectedDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 90)),
                      );
                      if (picked != null) setModal(() => selectedDate = picked);
                    },
                  ),
                  const SizedBox(height: 10),
                  VoltTextField(
                    controller: startCtrl,
                    label: 'Start Time (HH:MM)',
                    hint: '10:00',
                  ),
                  const SizedBox(height: 10),
                  SegmentedTabs<int>(
                    selected: duration,
                    onChanged: (v) => setModal(() => duration = v),
                    options: const [
                      SegmentOption(value: 30, label: '30 min'),
                      SegmentOption(value: 45, label: '45 min'),
                      SegmentOption(value: 60, label: '60 min'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  VoltTextField(controller: notesCtrl, label: 'Goal / Notes (optional)'),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'Request session',
                    fullWidth: true,
                    onPressed: () async {
                      try {
                        await AppScope.of(context).memberRepository.bookTrainer(
                              trainerId: trainer.id,
                              sessionDate: formatApiDate(selectedDate),
                              startTime: startCtrl.text.trim(),
                              durationMinutes: duration,
                              goalNotes: notesCtrl.text,
                            );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } on ApiException catch (e) {
                        if (ctx.mounted) showAppSnack(ctx, e.message, isError: true);
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (created == true && mounted) {
      showAppSnack(context, 'Session booking requested!');
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return VoltScaffold(
      appBar: const VoltAppBar(title: 'Club Trainers'),
      body: _loading
          ? const VoltScrollBody(children: [SkeletonLoader(showHero: false, showGrid: false, rowCount: 3)])
          : _error != null
              ? VoltScrollBody(children: [ErrorBanner(message: _error!, onRetry: _load)])
              : VoltScrollBody(
                  onRefresh: _load,
                  children: [
                    SegmentedTabs<int>(
                      selected: _tabIndex,
                      onChanged: (v) => setState(() => _tabIndex = v),
                      options: [
                        const SegmentOption(value: 0, label: 'Coaches'),
                        SegmentOption(value: 1, label: 'My Bookings (${_bookings.length})'),
                      ],
                    ),
                    const SizedBox(height: VoltSpacing.gap),

                    if (_tabIndex == 0) ...[
                      const SectionHeader(
                        title: 'Available Coaches',
                        subtitle: 'Book 1-on-1 training with certified club staff',
                      ),
                      const SizedBox(height: 10),
                      if (_trainers.isEmpty)
                        const EmptyState(
                          icon: Icons.sports_outlined,
                          title: 'No Trainers Available',
                          message: 'Check back once your club adds coaching staff.',
                        )
                      else
                        ..._trainers.map((t) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: VoltCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        MonogramAvatar(label: t.fullName, inverted: true),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(t.fullName, style: VoltTypography.title(c)),
                                              const SizedBox(height: 2),
                                              Text(t.specialty, style: VoltTypography.caption(c)),
                                            ],
                                          ),
                                        ),
                                        StatusBadge(
                                          label: '${formatMoney(t.hourlyRate, t.gymCurrency)}/hr',
                                          tone: BadgeTone.volt,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        MetaPill(
                                          label: '${t.experienceYears} yrs exp',
                                          icon: Icons.workspace_premium_outlined,
                                        ),
                                        ...t.availabilities
                                            .where((s) => s.isActive)
                                            .take(4)
                                            .map((s) => MetaPill(
                                                  label:
                                                      '${weekdayName(s.dayOfWeek)} ${s.startTime}-${s.endTime}',
                                                  icon: Icons.schedule_outlined,
                                                )),
                                      ],
                                    ),
                                    if (t.bio != null && t.bio!.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text(t.bio!, style: VoltTypography.caption(c)),
                                    ],
                                    const SizedBox(height: 14),
                                    PrimaryButton(
                                      label: 'Book Session',
                                      icon: Icons.event_available_outlined,
                                      size: ButtonSize.medium,
                                      fullWidth: true,
                                      onPressed: () => _bookTrainer(t),
                                    ),
                                  ],
                                ),
                              ),
                            )),
                    ] else ...[
                      SectionHeader(
                        title: 'My Scheduled Bookings',
                        subtitle: '${_bookings.length} upcoming & past sessions',
                      ),
                      const SizedBox(height: 10),
                      if (_bookings.isEmpty)
                        const EmptyState(
                          icon: Icons.event_available_outlined,
                          title: 'No Bookings Yet',
                          message: 'Book a session with any club coach on the Coaches tab.',
                        )
                      else
                        ..._bookings.map((b) {
                          final tone = switch (b.status) {
                            'confirmed' => BadgeTone.success,
                            'completed' => BadgeTone.volt,
                            'cancelled' => BadgeTone.danger,
                            _ => BadgeTone.warning,
                          };
                          final canCancel = b.status == 'pending' || b.status == 'confirmed';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: VoltCard(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      MonogramAvatar(label: b.trainerName),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(b.trainerName, style: VoltTypography.title(c)),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${formatShortDate(b.sessionDate)} at ${b.startTime}',
                                              style: VoltTypography.body(c).copyWith(fontSize: 13),
                                            ),
                                            Text(
                                              '${b.durationMinutes} min session',
                                              style: VoltTypography.caption(c),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          StatusBadge(label: b.status.toUpperCase(), tone: tone),
                                          if (canCancel) ...[
                                            const SizedBox(height: 4),
                                            TextButton(
                                              style: TextButton.styleFrom(
                                                foregroundColor: c.dangerFg,
                                                visualDensity: VisualDensity.compact,
                                                padding: EdgeInsets.zero,
                                              ),
                                              onPressed: () async {
                                                final ok = await showConfirmDialog(
                                                  context,
                                                  title: 'Cancel booking?',
                                                  message:
                                                      'Cancel session with ${b.trainerName} on ${formatShortDate(b.sessionDate)}?',
                                                  confirmLabel: 'Cancel booking',
                                                  destructive: true,
                                                );
                                                if (!ok || !context.mounted) return;
                                                await AppScope.of(context)
                                                    .memberRepository
                                                    .cancelBooking(b.id);
                                                await _load();
                                              },
                                              child: const Text('Cancel'),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                  if (b.trainerNotes != null && b.trainerNotes!.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: c.segmentTrack,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'Coach: ${b.trainerNotes}',
                                        style: VoltTypography.caption(c, color: c.textPrimary),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                    const SizedBox(height: VoltSpacing.lg),
                  ],
                ),
    );
  }
}
