import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/coaching_models.dart';
import '../../../data/models/common_models.dart';

class TrainerTodayTab extends StatefulWidget {
  const TrainerTodayTab({super.key});

  @override
  State<TrainerTodayTab> createState() => _TrainerTodayTabState();
}

class _TrainerTodayTabState extends State<TrainerTodayTab> {
  bool _loading = true;
  String? _error;
  TrainerPortalModel? _portal;
  List<TrainerBookingModel> _bookings = const [];
  bool? _optimisticBookable;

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
    final repo = AppScope.of(context).trainerRepository;
    try {
      final res = await Future.wait([
        repo.getPortal(),
        repo.listBookings(),
      ]);
      if (!mounted) return;
      setState(() {
        _portal = res[0] as TrainerPortalModel;
        _bookings = (res[1] as PaginatedResponse<TrainerBookingModel>).items;
        _optimisticBookable = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleBookable(bool value) async {
    final trainer = _portal?.trainer;
    if (trainer == null) return;
    final prev = _optimisticBookable ?? trainer.isAvailableForBooking;
    setState(() => _optimisticBookable = value);
    try {
      await AppScope.of(context).trainerRepository.setBookableStatus(trainer.id, value);
      await _load();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _optimisticBookable = prev);
        showAppSnack(context, e.message, isError: true, withFloatingNav: true);
      }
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

    final portal = _portal;
    if (portal == null) return const SizedBox.shrink();
    final t = portal.trainer;
    final bookable = _optimisticBookable ?? t.isAvailableForBooking;

    return VoltScrollBody(
      onRefresh: _load,
      children: [
        IdentityCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  MonogramAvatar(label: t.fullName, size: 48, onIdentity: true),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.fullName,
                          style: VoltTypography.h1(c, color: c.onIdentityCard).copyWith(fontSize: 22),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            MetaPill(
                              label: t.gymName,
                              icon: Icons.fitness_center_outlined,
                              onDark: true,
                            ),
                            MetaPill(
                              label: t.specialty,
                              icon: Icons.sports_outlined,
                              onDark: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: MergeSemantics(
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            if (bookable) ...[
                              const PulseDot(size: 6),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: Text(
                                'Available for booking',
                                style: VoltTypography.bodyStrong(c, color: c.onIdentityCard),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        bookable ? 'On' : 'Off',
                        style: VoltTypography.label(
                          c,
                          color: bookable ? c.accent : c.onIdentityMuted,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Switch(
                        value: bookable,
                        onChanged: _toggleBookable,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: VoltSpacing.gap),
        SummaryStrip(
          items: [
            SummaryStripItem(
              label: 'Assigned Athletes',
              value: '${portal.assignedMembersCount}',
              onTap: () => StatefulNavigationShell.of(context).goBranch(2),
            ),
            SummaryStripItem(
              label: 'Pending',
              value: '${portal.pendingBookingsCount}',
              highlight: portal.pendingBookingsCount > 0,
              onTap: () => StatefulNavigationShell.of(context).goBranch(1),
            ),
            SummaryStripItem(
              label: 'Confirmed',
              value: '${portal.confirmedBookingsCount}',
              onTap: () => StatefulNavigationShell.of(context).goBranch(1),
            ),
          ],
        ),
        const SizedBox(height: VoltSpacing.lg),
        SectionHeader(
          title: 'Upcoming Sessions',
          subtitle: '${_bookings.length} total',
          trailing: TextAction(
            label: 'See all',
            onPressed: () => StatefulNavigationShell.of(context).goBranch(1),
          ),
        ),
        const SizedBox(height: 10),
        if (_bookings.isEmpty)
          EmptyState(
            icon: Icons.calendar_today_outlined,
            title: 'No sessions scheduled',
            message: 'Add open weekly availability windows so members can book you.',
            actionLabel: 'Manage Slots',
            onAction: () => StatefulNavigationShell.of(context).goBranch(3),
          )
        else ...[
          VoltCard(
            backgroundColor: c.accent.withValues(alpha: 0.12),
            borderColor: c.accent.withValues(alpha: 0.4),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const PulseDot(size: 8),
                        const SizedBox(width: 8),
                        Text(
                          'NEXT SESSION',
                          style: VoltTypography.label(c, color: c.accent).copyWith(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    StatusBadge(
                      label: _bookings.first.status.toUpperCase(),
                      tone: switch (_bookings.first.status) {
                        'confirmed' => BadgeTone.success,
                        'completed' => BadgeTone.volt,
                        'cancelled' => BadgeTone.danger,
                        _ => BadgeTone.warning,
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    MonogramAvatar(label: _bookings.first.memberName, size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_bookings.first.memberName, style: VoltTypography.h2(c).copyWith(fontSize: 17)),
                          const SizedBox(height: 2),
                          Text(
                            '${formatShortDate(_bookings.first.sessionDate)} · ${_bookings.first.startTime} (${_bookings.first.durationMinutes} min)',
                            style: VoltTypography.body(c),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_bookings.first.goalNotes != null && _bookings.first.goalNotes!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Goal: ${_bookings.first.goalNotes}',
                    style: VoltTypography.caption(c, color: c.textMuted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          ..._bookings.skip(1).take(4).map((b) {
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
                child: Row(
                  children: [
                    MonogramAvatar(label: b.memberName),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.memberName, style: VoltTypography.title(c)),
                          const SizedBox(height: 4),
                          Text(
                            '${formatShortDate(b.sessionDate)} · ${b.startTime}',
                            style: VoltTypography.body(c).copyWith(fontSize: 13),
                          ),
                          Text(
                            '${b.durationMinutes} min session',
                            style: VoltTypography.caption(c),
                          ),
                          if (b.goalNotes != null && b.goalNotes!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(b.goalNotes!, style: VoltTypography.caption(c)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(label: b.status.toUpperCase(), tone: tone),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}
