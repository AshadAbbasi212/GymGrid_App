import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/file_share_helper.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/common_models.dart';
import '../../../data/models/member_models.dart';
import '../../../data/models/operations_models.dart';

class MemberPassTab extends StatefulWidget {
  const MemberPassTab({super.key});

  @override
  State<MemberPassTab> createState() => _MemberPassTabState();
}

class _MemberPassTabState extends State<MemberPassTab> {
  bool _loading = true;
  String? _error;
  MemberSelfProfile? _profile;
  List<AttendanceRecordModel> _visits = const [];
  List<PaymentModel> _payments = const [];
  int? _downloadingPaymentId;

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
        repo.getMyAttendance(),
        repo.getMyPayments(),
      ]);
      if (!mounted) return;
      setState(() {
        _profile = results[0] as MemberSelfProfile;
        _visits = (results[1] as PaginatedResponse<AttendanceRecordModel>).items;
        _payments = (results[2] as PaginatedResponse<PaymentModel>).items;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _downloadReceipt(PaymentModel p) async {
    setState(() => _downloadingPaymentId = p.id);
    try {
      final bytes = await AppScope.of(context).memberRepository.downloadReceiptPdf(p.id);
      await shareExportedFile(
        bytes: bytes,
        filename: 'GG-PAY-${p.id}.pdf',
        mimeType: 'application/pdf',
      );
    } catch (e) {
      if (mounted) {
        showAppSnack(context, 'Could not export receipt: $e', isError: true, withFloatingNav: true);
      }
    } finally {
      if (mounted) setState(() => _downloadingPaymentId = null);
    }
  }

  double _computeProgress(MemberModel m) {
    if (m.startDate == null || m.endDate == null) return 0;
    final totalDays = m.endDate!.difference(m.startDate!).inDays;
    if (totalDays <= 0) return 1;
    final elapsed = DateTime.now().difference(m.startDate!).inDays.clamp(0, totalDays);
    return (elapsed / totalDays).clamp(0.0, 1.0);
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

    final member = _profile?.member;
    if (member == null) {
      return VoltScrollBody(
        onRefresh: _load,
        children: [
          EmptyState(
            icon: Icons.badge_outlined,
            title: 'Membership Not Assigned Yet',
            message:
                'Your account is registered, but a Gym Admin needs to assign you to their gym before your digital QR pass becomes active.',
            actionLabel: 'Refresh',
            onAction: _load,
          ),
        ],
      );
    }

    final statusLabel = !member.isActive
        ? (member.latestPaymentStatus == 'pending' ? 'Pending Activation' : 'Inactive')
        : (member.isExpired ? 'Expired' : 'Active');
    final statusTone =
        !member.isActive || member.isExpired ? BadgeTone.warning : BadgeTone.volt;

    return VoltScrollBody(
      onRefresh: _load,
      children: [
        QrPassCard(
          member: member,
          progress: _computeProgress(member),
          statusLabel: statusLabel,
          statusTone: statusTone,
          onRenewTap: () => StatefulNavigationShell.of(context).goBranch(2),
        ),
        const SizedBox(height: VoltSpacing.gap),
        AdaptiveTwoColumnGrid(
          children: [
            StatTile(
              label: 'Assigned Locker',
              value: member.lockerNumber ?? 'Not assigned',
              caption: member.lockerNumber != null ? 'Active allocation' : 'Ask reception',
              icon: Icons.lock_outline_rounded,
            ),
            StatTile(
              label: 'Primary Coach',
              value: member.assignedTrainerName ?? 'Unassigned',
              caption: member.assignedTrainerSpecialty ?? 'Tap to book session',
              icon: Icons.sports_gymnastics_rounded,
              variant: member.assignedTrainerName != null
                  ? StatTileVariant.highlight
                  : StatTileVariant.standard,
              onTap: () => context.push('/member/trainers'),
            ),
          ],
        ),
        const SizedBox(height: VoltSpacing.md),
        VoltCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          onTap: () => context.push('/member/trainers'),
          child: ListRow(
            leading: const MonogramAvatar(
              label: 'T',
              icon: Icons.calendar_month_outlined,
              inverted: true,
            ),
            title: 'Browse Club Trainers & Book Session',
            subtitle: 'View open weekly slots and schedule 1-on-1 coaching',
            showChevron: true,
          ),
        ),
        const SizedBox(height: VoltSpacing.lg),
        SectionHeader(
          title: 'Recent Floor Visits',
          subtitle: 'Total logged: ${_visits.length}',
        ),
        const SizedBox(height: 10),
        if (_visits.isEmpty)
          const EmptyState(
            icon: Icons.directions_run_rounded,
            title: 'No Visits Logged Yet',
            message: 'Show your QR pass at the front desk to check in.',
          )
        else
          VoltCard(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Column(
              children: [
                for (var i = 0; i < _visits.take(5).length; i++)
                  Builder(
                    builder: (context) {
                      final v = _visits[i];
                      final onFloor = v.checkOutAt == null;
                      final isLast = i == _visits.take(5).length - 1;
                      return TimelineItem(
                        title: formatDateTime(v.checkInAt),
                        subtitle: onFloor
                            ? 'Currently checked in'
                            : 'Checked out · ${formatDateTime(v.checkOutAt)}',
                        badgeLabel: onFloor ? 'On Floor' : 'Completed',
                        badgeTone: onFloor ? BadgeTone.volt : BadgeTone.neutral,
                        isActive: onFloor,
                        showConnector: !isLast,
                      );
                    },
                  ),
              ],
            ),
          ),
        const SizedBox(height: VoltSpacing.lg),
        const SectionHeader(
          title: 'Receipts',
          subtitle: 'Tap receipt to download/share GG-PAY PDF',
        ),
        const SizedBox(height: 10),
        if (_payments.isEmpty)
          const EmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'No Payments Recorded',
            message: 'Your membership invoices and receipts will appear here.',
          )
        else
          Column(
            children: _payments.take(8).map((p) {
              final tone = p.status == 'paid'
                  ? BadgeTone.success
                  : (p.status == 'failed' ? BadgeTone.danger : BadgeTone.warning);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: VoltCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const MonogramAvatar(
                        label: 'R',
                        icon: Icons.receipt_long_outlined,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              formatMoney(p.amount, p.gymCurrency),
                              style: VoltTypography.tabular(VoltTypography.title(c)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'GG-PAY-${p.id} · ${p.paymentMethod.toUpperCase()} · ${formatShortDate(p.paymentDate)}',
                              style: VoltTypography.caption(c),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(label: p.status.toUpperCase(), tone: tone),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Download PDF receipt GG-PAY-${p.id}',
                        onPressed: _downloadingPaymentId == p.id
                            ? null
                            : () => _downloadReceipt(p),
                        icon: _downloadingPaymentId == p.id
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.picture_as_pdf_outlined),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}
