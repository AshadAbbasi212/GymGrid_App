import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/file_share_helper.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/coaching_models.dart';
import '../../../data/models/common_models.dart';
import '../../../data/models/gym_models.dart';
import '../../../data/models/member_models.dart';

class AdminMemberDetailScreen extends StatefulWidget {
  const AdminMemberDetailScreen({super.key, required this.memberId});

  final int memberId;

  @override
  State<AdminMemberDetailScreen> createState() => _AdminMemberDetailScreenState();
}

class _AdminMemberDetailScreenState extends State<AdminMemberDetailScreen> {
  bool _loading = true;
  String? _error;
  MemberModel? _member;
  List<MembershipPlanModel> _plans = const [];
  List<TrainerModel> _trainers = const [];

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
        repo.getMember(widget.memberId),
        repo.listPlans(isActive: true),
        repo.listTrainers(),
      ]);
      if (!mounted) return;
      setState(() {
        _member = res[0] as MemberModel;
        _plans = (res[1] as PaginatedResponse<MembershipPlanModel>).items;
        _trainers = (res[2] as PaginatedResponse<TrainerModel>).items;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _assignPlanDialog() async {
    if (_plans.isEmpty || _member == null) return;
    int planId = _member!.membershipPlanId ?? _plans.first.id;
    String method = 'cash';
    String payStatus = 'paid';
    final ok = await showModalBottomSheet<bool>(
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
                  Text('Assign / Renew Plan', style: VoltTypography.h2(c)),
                  const SizedBox(height: 12),
                  RadioGroup<int>(
                    groupValue: _plans.any((p) => p.id == planId) ? planId : _plans.first.id,
                    onChanged: (v) {
                      if (v != null) setModal(() => planId = v);
                    },
                    child: Column(
                      children: _plans
                          .map((p) => RadioListTile<int>(
                                contentPadding: EdgeInsets.zero,
                                title: Text(p.name, style: VoltTypography.title(c)),
                                subtitle: Text(
                                  '${formatMoney(p.price, p.gymCurrency)} · ${p.durationInDays} days',
                                  style: VoltTypography.caption(c),
                                ),
                                value: p.id,
                              ))
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedTabs<String>(
                    selected: method,
                    onChanged: (v) => setModal(() => method = v),
                    options: const [
                      SegmentOption(value: 'cash', label: 'Cash'),
                      SegmentOption(value: 'card', label: 'Card'),
                      SegmentOption(value: 'bank', label: 'Bank'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SegmentedTabs<String>(
                    selected: payStatus,
                    onChanged: (v) => setModal(() => payStatus = v),
                    options: const [
                      SegmentOption(value: 'paid', label: 'Paid'),
                      SegmentOption(value: 'pending', label: 'Pending'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'Assign Plan',
                    fullWidth: true,
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (ok == true && mounted) {
      await AppScope.of(context).adminRepository.assignMemberPlan(
            _member!.id,
            membershipPlanId: planId,
            paymentMethod: method,
            paymentStatus: payStatus,
          );
      await _load();
    }
  }

  Future<void> _assignTrainerDialog() async {
    if (_member == null) return;
    int? trainerId = _member!.assignedTrainerId;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final c = ctx.volt;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Assign Personal Trainer', style: VoltTypography.h2(c)),
                  const SizedBox(height: 10),
                  RadioGroup<int?>(
                    groupValue: trainerId,
                    onChanged: (v) => setModal(() => trainerId = v),
                    child: Column(
                      children: [
                        const RadioListTile<int?>(
                          contentPadding: EdgeInsets.zero,
                          title: Text('Unassigned'),
                          value: null,
                        ),
                        ..._trainers.map((t) => RadioListTile<int?>(
                              contentPadding: EdgeInsets.zero,
                              title: Text(t.fullName, style: VoltTypography.title(c)),
                              subtitle: Text(t.specialty, style: VoltTypography.caption(c)),
                              value: t.id,
                            )),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: 'Save Trainer',
                    fullWidth: true,
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (ok == true && mounted) {
      await AppScope.of(context).adminRepository.assignMemberTrainer(_member!.id, trainerId);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return VoltScaffold(
      appBar: VoltAppBar(
        title: _member?.fullName ?? 'Member Details',
        actions: [
          if (_member != null)
            OverflowMenuButton(
              tooltip: 'Member actions',
              items: [
                OverflowMenuItem(
                  label: 'Assign Trainer',
                  icon: Icons.sports_outlined,
                  onTap: _assignTrainerDialog,
                ),
                OverflowMenuItem(
                  label: _member!.isActive ? 'Deactivate Member' : 'Activate Member',
                  icon: _member!.isActive
                      ? Icons.pause_circle_outline_rounded
                      : Icons.play_circle_outline_rounded,
                  onTap: () async {
                    if (_member!.isActive) {
                      final ok = await showConfirmDialog(
                        context,
                        title: 'Deactivate ${_member!.fullName}?',
                        message: 'They will not be able to check in until reactivated.',
                        confirmLabel: 'Deactivate',
                        destructive: true,
                      );
                      if (!ok || !context.mounted) return;
                    }
                    await AppScope.of(context).adminRepository.setMemberActive(
                          _member!.id,
                          !_member!.isActive,
                        );
                    await _load();
                  },
                ),
                OverflowMenuItem(
                  label: 'Delete Member',
                  icon: Icons.delete_outline_rounded,
                  isDestructive: true,
                  onTap: () async {
                    final ok = await showConfirmDialog(
                      context,
                      title: 'Delete ${_member!.fullName}?',
                      message:
                          'This releases any assigned locker and removes the member login from your gym.',
                      confirmLabel: 'Delete member',
                      destructive: true,
                    );
                    if (ok && context.mounted) {
                      await AppScope.of(context).adminRepository.deleteMember(_member!.id);
                      if (context.mounted) context.pop();
                    }
                  },
                ),
              ],
            ),
        ],
      ),
      body: _loading
          ? const VoltScrollBody(children: [SkeletonLoader(showHero: true, showGrid: false, rowCount: 3)])
          : _error != null
              ? VoltScrollBody(children: [ErrorBanner(message: _error!, onRetry: _load)])
              : _member == null
                  ? const SizedBox.shrink()
                  : VoltScrollBody(
                      onRefresh: _load,
                      children: [
                        IdentityCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  MonogramAvatar(
                                    label: _member!.fullName,
                                    size: 48,
                                    onIdentity: true,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _member!.fullName,
                                          style: VoltTypography.title(c, color: c.onIdentityCard)
                                              .copyWith(fontSize: 17),
                                        ),
                                        Text(
                                          '${_member!.username} · ${_member!.email}',
                                          style: VoltTypography.caption(c, color: c.onIdentityMuted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusBadge(
                                    label: _member!.isActive ? 'Active' : 'Inactive',
                                    tone: _member!.isActive ? BadgeTone.volt : BadgeTone.warning,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  MetaPill(
                                    label:
                                        '${_member!.membershipPlanName ?? 'No plan'} · Ends ${formatShortDate(_member!.endDate)}',
                                    icon: Icons.layers_outlined,
                                    onDark: true,
                                  ),
                                  MetaPill(
                                    label: 'Locker: ${_member!.lockerNumber ?? 'None'}',
                                    icon: Icons.lock_outline_rounded,
                                    onDark: true,
                                  ),
                                  MetaPill(
                                    label: 'Coach: ${_member!.assignedTrainerName ?? 'Unassigned'}',
                                    icon: Icons.sports_outlined,
                                    onDark: true,
                                  ),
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
                                  Text(
                                    'Plan & Access',
                                    style: VoltTypography.title(c).copyWith(fontSize: 15),
                                  ),
                                  StatusBadge(
                                    label: _member!.isActive ? 'Operational' : 'Paused',
                                    tone: _member!.isActive ? BadgeTone.success : BadgeTone.warning,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _member!.membershipPlanName != null
                                    ? '${_member!.membershipPlanName} · Valid until ${formatShortDate(_member!.endDate)}'
                                    : 'No active membership plan currently assigned.',
                                style: VoltTypography.caption(c),
                              ),
                              const SizedBox(height: 14),
                              PrimaryButton(
                                label: 'Assign / Renew Plan',
                                icon: Icons.layers_outlined,
                                fullWidth: true,
                                onPressed: _assignPlanDialog,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: VoltSpacing.lg),
                        SectionHeader(
                          title: 'Payment History',
                          subtitle: '${_member!.payments.length} transaction(s)',
                        ),
                        const SizedBox(height: 10),
                        if (_member!.payments.isEmpty)
                          const EmptyState(
                            icon: Icons.payments_outlined,
                            title: 'No Payments',
                            message: 'Assign a plan to generate a payment entry.',
                          )
                        else
                          ..._member!.payments.map((p) {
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
                                      label: 'P',
                                      icon: Icons.receipt_long_outlined,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              formatMoney(p.amount, p.gymCurrency),
                                              style: VoltTypography.tabular(VoltTypography.title(c)),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'GG-PAY-${p.id} · ${p.paymentMethod.toUpperCase()} · ${formatShortDate(p.paymentDate)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: VoltTypography.caption(c),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (p.status == 'pending') ...[
                                      SecondaryButton(
                                        label: 'Mark Paid',
                                        size: ButtonSize.medium,
                                        onPressed: () async {
                                          await AppScope.of(context)
                                              .adminRepository
                                              .updatePaymentStatus(p.id, 'paid');
                                          await _load();
                                        },
                                      ),
                                    ] else ...[
                                      StatusBadge(label: p.status.toUpperCase(), tone: tone),
                                    ],
                                    const SizedBox(width: 4),
                                    OverflowMenuButton(
                                      tooltip: 'Payment options',
                                      items: [
                                        OverflowMenuItem(
                                          label: 'Download PDF Receipt',
                                          icon: Icons.picture_as_pdf_outlined,
                                          onTap: () async {
                                            final bytes = await AppScope.of(context)
                                                .adminRepository
                                                .downloadReceiptPdf(p.id);
                                            await shareExportedFile(
                                              bytes: bytes,
                                              filename: 'GG-PAY-${p.id}.pdf',
                                              mimeType: 'application/pdf',
                                            );
                                          },
                                        ),
                                        if (p.status != 'paid')
                                          OverflowMenuItem(
                                            label: 'Mark as Paid',
                                            icon: Icons.check_circle_outline_rounded,
                                            onTap: () async {
                                              await AppScope.of(context)
                                                  .adminRepository
                                                  .updatePaymentStatus(p.id, 'paid');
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
                    ),
    );
  }
}
