import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/coaching_models.dart';
import '../../../data/models/common_models.dart';

class TrainerBookingsTab extends StatefulWidget {
  const TrainerBookingsTab({super.key});

  @override
  State<TrainerBookingsTab> createState() => _TrainerBookingsTabState();
}

class _TrainerBookingsTabState extends State<TrainerBookingsTab> {
  bool _loading = true;
  String? _statusFilter;
  String? _error;
  List<TrainerBookingModel> _bookings = const [];
  List<TrainerBookingModel> _allBookings = const [];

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
      final repo = AppScope.of(context).trainerRepository;
      final allRes = await repo.listBookings();
      if (mounted) {
        setState(() {
          _allBookings = allRes.items;
          _bookings = _statusFilter == null
              ? allRes.items
              : allRes.items.where((b) => b.status == _statusFilter).toList();
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _updateStatus(TrainerBookingModel booking, String nextStatus) async {
    if (nextStatus == 'cancelled') {
      final confirm = await showConfirmDialog(
        context,
        title: 'Cancel session with ${booking.memberName}?',
        message: 'On ${formatShortDate(booking.sessionDate)} at ${booking.startTime}.',
        confirmLabel: 'Cancel session',
        destructive: true,
      );
      if (!confirm || !mounted) return;
    }

    final notesCtrl = TextEditingController(text: booking.trainerNotes ?? '');
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${nextStatus.toUpperCase()} Session', style: VoltTypography.h2(ctx.volt)),
            const SizedBox(height: 4),
            Text(
              '${booking.memberName} · ${formatShortDate(booking.sessionDate)} ${booking.startTime}',
              style: VoltTypography.caption(ctx.volt),
            ),
            const SizedBox(height: 12),
            VoltTextField(
              controller: notesCtrl,
              label: nextStatus == 'cancelled'
                  ? 'Reason / reply (optional)'
                  : 'Coach reply / notes (optional)',
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            if (nextStatus == 'cancelled')
              DangerButton(
                label: 'Cancel session',
                fullWidth: true,
                size: ButtonSize.large,
                onPressed: () => Navigator.pop(ctx, true),
              )
            else
              PrimaryButton(
                label: nextStatus == 'confirmed' ? 'Confirm Session' : 'Complete Session',
                fullWidth: true,
                onPressed: () => Navigator.pop(ctx, true),
              ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await AppScope.of(context).trainerRepository.updateBookingStatus(
            booking.id,
            status: nextStatus,
            trainerNotes: notesCtrl.text,
          );
      if (mounted) {
        showAppSnack(context, 'Booking updated to $nextStatus.', withFloatingNav: true);
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true, withFloatingNav: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;

    return VoltScrollBody(
      onRefresh: _load,
      children: [
        Builder(builder: (ctx) {
          final pendingCount = _allBookings.where((b) => b.status == 'pending').length;
          final confirmedCount = _allBookings.where((b) => b.status == 'confirmed').length;
          final completedCount = _allBookings.where((b) => b.status == 'completed').length;
          final cancelledCount = _allBookings.where((b) => b.status == 'cancelled').length;
          return FilterChipsRow<String?>(
            selected: _statusFilter,
            onSelected: (val) {
              setState(() {
                _statusFilter = val;
                _bookings = val == null
                    ? _allBookings
                    : _allBookings.where((b) => b.status == val).toList();
              });
            },
            items: [
              FilterChipItem(value: null, label: 'All (${_allBookings.length})'),
              FilterChipItem(value: 'pending', label: 'Pending ($pendingCount)'),
              FilterChipItem(value: 'confirmed', label: 'Confirmed ($confirmedCount)'),
              FilterChipItem(value: 'completed', label: 'Completed ($completedCount)'),
              FilterChipItem(value: 'cancelled', label: 'Cancelled ($cancelledCount)'),
            ],
          );
        }),
        const SizedBox(height: VoltSpacing.gap),
        if (_loading)
          const SkeletonLoader(showHero: false, showGrid: false, rowCount: 3)
        else if (_error != null)
          ErrorBanner(message: _error!, onRetry: _load)
        else if (_bookings.isEmpty)
          const EmptyState(
            icon: Icons.event_busy_outlined,
            title: 'No Bookings Found',
            message: 'No training sessions match this filter.',
          )
        else
          ..._bookings.map((b) {
            final tone = switch (b.status) {
              'confirmed' => BadgeTone.success,
              'completed' => BadgeTone.volt,
              'cancelled' => BadgeTone.danger,
              _ => BadgeTone.warning,
            };
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: VoltCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        MonogramAvatar(
                          label: b.memberName,
                          inverted: b.status == 'confirmed',
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(b.memberName, style: VoltTypography.title(c)),
                              const SizedBox(height: 4),
                              MetaPill(
                                label:
                                    '${formatShortDate(b.sessionDate)} · ${b.startTime} (${b.durationMinutes} min)',
                                icon: Icons.schedule_outlined,
                              ),
                            ],
                          ),
                        ),
                        StatusBadge(label: b.status.toUpperCase(), tone: tone),
                      ],
                    ),
                    if (b.goalNotes != null && b.goalNotes!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: c.segmentTrack,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Goal: ${b.goalNotes}',
                          style: VoltTypography.body(c).copyWith(fontSize: 13),
                        ),
                      ),
                    ],
                    if (b.trainerNotes != null && b.trainerNotes!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Your Note: ${b.trainerNotes}', style: VoltTypography.caption(c)),
                    ],
                    if (b.status == 'pending' || b.status == 'confirmed') ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (b.status == 'pending')
                            PrimaryButton(
                              label: 'Confirm',
                              size: ButtonSize.medium,
                              onPressed: () => _updateStatus(b, 'confirmed'),
                            ),
                          if (b.status == 'confirmed')
                            PrimaryButton(
                              label: 'Mark Completed',
                              size: ButtonSize.medium,
                              onPressed: () => _updateStatus(b, 'completed'),
                            ),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.dangerFg,
                              side: BorderSide(color: c.dangerFg.withValues(alpha: 0.5)),
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: () => _updateStatus(b, 'cancelled'),
                            child: const Text('Cancel Session'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
