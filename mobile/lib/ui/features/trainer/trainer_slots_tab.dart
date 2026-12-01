import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/coaching_models.dart';
import '../../../data/models/common_models.dart';

class TrainerSlotsTab extends StatefulWidget {
  const TrainerSlotsTab({super.key});

  @override
  State<TrainerSlotsTab> createState() => _TrainerSlotsTabState();
}

class _TrainerSlotsTabState extends State<TrainerSlotsTab> {
  bool _loading = true;
  String? _error;
  TrainerModel? _trainer;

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
      final portal = await AppScope.of(context).trainerRepository.getPortal();
      if (mounted) setState(() => _trainer = portal.trainer);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fullDayName(int day) {
    const names = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    if (day < 0 || day >= names.length) return 'Day';
    return names[day];
  }

  Future<void> _addSlot() async {
    if (_trainer == null) return;
    int day = 0;
    final startCtrl = TextEditingController(text: '09:00');
    final endCtrl = TextEditingController(text: '17:00');
    String? inlineError;

    final added = await showModalBottomSheet<bool>(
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
                  Text('Add Weekly Availability', style: VoltTypography.h2(c)),
                  const SizedBox(height: 12),
                  FilterChipsRow<int>(
                    selected: day,
                    onSelected: (v) => setModal(() => day = v),
                    items: List.generate(
                      7,
                      (i) => FilterChipItem(value: i, label: weekdayName(i)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: VoltTextField(controller: startCtrl, label: 'Start (HH:MM)'),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: VoltTextField(controller: endCtrl, label: 'End (HH:MM)'),
                      ),
                    ],
                  ),
                  if (inlineError != null) ...[
                    const SizedBox(height: 10),
                    StatusBanner(message: inlineError!, tone: BannerTone.error),
                  ],
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'Add slot',
                    fullWidth: true,
                    onPressed: () async {
                      final s = startCtrl.text.trim();
                      final e = endCtrl.text.trim();
                      if (e.compareTo(s) <= 0) {
                        setModal(() => inlineError = 'End time must be after start time.');
                        return;
                      }
                      try {
                        await AppScope.of(context).trainerRepository.addAvailabilitySlot(
                              trainerId: _trainer!.id,
                              dayOfWeek: day,
                              startTime: s,
                              endTime: e,
                            );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } on ApiException catch (err) {
                        setModal(() => inlineError = err.message);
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
    if (added == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;

    if (_loading) {
      return const VoltScrollBody(
        children: [
          SkeletonLoader(showHero: false, showGrid: false, rowCount: 3),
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

    final slots = [...?_trainer?.availabilities]
      ..sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));

    final uniqueDays = slots.map((s) => s.dayOfWeek).toSet().length;
    double totalHours = 0;
    for (final s in slots) {
      try {
        final startParts = s.startTime.split(':');
        final endParts = s.endTime.split(':');
        final startMins = int.parse(startParts[0]) * 60 + int.parse(startParts[1]);
        final endMins = int.parse(endParts[0]) * 60 + int.parse(endParts[1]);
        if (endMins > startMins) {
          totalHours += (endMins - startMins) / 60.0;
        }
      } catch (_) {}
    }

    return VoltScrollBody(
      onRefresh: _load,
      children: [
        SummaryStrip(
          items: [
            SummaryStripItem(
              label: 'Days / Week',
              value: '$uniqueDays days',
            ),
            SummaryStripItem(
              label: 'Hours / Week',
              value: '${totalHours.toStringAsFixed(1)} hrs',
              highlight: totalHours > 0,
            ),
            SummaryStripItem(
              label: 'Active Windows',
              value: '${slots.length}',
            ),
          ],
        ),
        const SizedBox(height: VoltSpacing.gap),
        SectionHeader(
          title: 'Weekly Availability',
          subtitle: 'Open windows when members can book you',
          trailing: PrimaryButton(
            label: '+ Add slot',
            size: ButtonSize.medium,
            onPressed: _addSlot,
          ),
        ),
        const SizedBox(height: 12),
        if (slots.isEmpty)
          EmptyState(
            icon: Icons.schedule_outlined,
            title: 'No availability yet',
            message: 'Add your first weekly window so members know when to book.',
            actionLabel: '+ Add Slot',
            onAction: _addSlot,
          )
        else
          ...slots.map((slot) {
            final shortDay = weekdayName(slot.dayOfWeek).toUpperCase();
            final fullDay = _fullDayName(slot.dayOfWeek);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: VoltCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: c.segmentTrack,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        shortDay,
                        style: VoltTypography.label(c).copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(fullDay, style: VoltTypography.title(c)),
                          const SizedBox(height: 2),
                          Text(
                            '${slot.startTime} – ${slot.endTime}',
                            style: VoltTypography.tabular(VoltTypography.caption(c)),
                          ),
                        ],
                      ),
                    ),
                    const StatusBadge(label: 'Open', tone: BadgeTone.success),
                    const SizedBox(width: 4),
                    OverflowMenuButton(
                      tooltip: 'Options for $fullDay',
                      items: [
                        OverflowMenuItem(
                          label: 'Delete slot',
                          icon: Icons.delete_outline_rounded,
                          isDestructive: true,
                          onTap: () async {
                            final ok = await showConfirmDialog(
                              context,
                              title: 'Remove $fullDay slot?',
                              message: 'Delete ${slot.startTime} – ${slot.endTime} availability?',
                              confirmLabel: 'Remove slot',
                              destructive: true,
                            );
                            if (!ok || !context.mounted) return;
                            await AppScope.of(context)
                                .trainerRepository
                                .deleteAvailabilitySlot(slot.id);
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
        const SizedBox(height: VoltSpacing.lg),
      ],
    );
  }
}
