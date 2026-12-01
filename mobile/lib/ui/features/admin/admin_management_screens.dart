import 'package:material_ui/material_ui.dart';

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
import '../../../data/models/operations_models.dart';

// -----------------------------------------------------------------------------
// 12. Membership Plans
// -----------------------------------------------------------------------------
class AdminPlansScreen extends StatefulWidget {
  const AdminPlansScreen({super.key});

  @override
  State<AdminPlansScreen> createState() => _AdminPlansScreenState();
}

class _AdminPlansScreenState extends State<AdminPlansScreen> {
  bool _loading = true;
  String? _error;
  List<MembershipPlanModel> _plans = const [];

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
      final res = await AppScope.of(context).adminRepository.listPlans();
      if (mounted) setState(() => _plans = res.items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addPlan() async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final daysCtrl = TextEditingController(text: '30');
    final descCtrl = TextEditingController();

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('New Membership Plan', style: VoltTypography.h2(ctx.volt)),
              const SizedBox(height: 12),
              VoltTextField(controller: nameCtrl, label: 'Name'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: VoltTextField(
                      controller: priceCtrl,
                      label: 'Price',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VoltTextField(
                      controller: daysCtrl,
                      label: 'Duration (days)',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              VoltTextField(controller: descCtrl, label: 'Description (optional)'),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Create plan',
                fullWidth: true,
                onPressed: () async {
                  final price = double.tryParse(priceCtrl.text);
                  final days = int.tryParse(daysCtrl.text);
                  if (nameCtrl.text.trim().length < 2 || price == null || days == null || days <= 0) {
                    showAppSnack(
                      ctx,
                      'Enter a plan name (min 2 chars), valid price, and positive days.',
                      isError: true,
                    );
                    return;
                  }
                  try {
                    await AppScope.of(context).adminRepository.createPlan(
                          name: nameCtrl.text,
                          price: price,
                          durationInDays: days,
                          description: descCtrl.text,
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
      ),
    );
    if (ok == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return VoltScaffold(
      appBar: VoltAppBar(
        title: 'Membership Plans',
        actions: [
          IconButton(tooltip: 'Add plan', onPressed: _addPlan, icon: const Icon(Icons.add_rounded)),
        ],
      ),
      body: _loading
          ? const VoltScrollBody(children: [SkeletonLoader(showHero: false, showGrid: false, rowCount: 3)])
          : _error != null
              ? VoltScrollBody(children: [ErrorBanner(message: _error!, onRetry: _load)])
              : VoltScrollBody(
                  onRefresh: _load,
                  children: [
                    if (_plans.isEmpty)
                      EmptyState(
                        icon: Icons.layers_outlined,
                        title: 'No Membership Plans',
                        message: 'Create your club tiers (Monthly, Quarterly, Annual).',
                        actionLabel: 'Create Plan',
                        onAction: _addPlan,
                      )
                    else ...[
                      SummaryStrip(
                        items: [
                          SummaryStripItem(label: 'Total Tiers', value: '${_plans.length}'),
                          SummaryStripItem(
                            label: 'Active Plans',
                            value: '${_plans.where((p) => p.isActive).length}',
                            highlight: true,
                          ),
                          SummaryStripItem(
                            label: 'Inactive',
                            value: '${_plans.where((p) => !p.isActive).length}',
                          ),
                        ],
                      ),
                      ..._plans.map((p) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Opacity(
                              opacity: p.isActive ? 1.0 : 0.65,
                              child: VoltCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        MonogramAvatar(
                                          label: p.name,
                                          icon: Icons.layers_outlined,
                                          inverted: p.isActive,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      p.name,
                                                      style: VoltTypography.title(c),
                                                    ),
                                                  ),
                                                  if (!p.isActive)
                                                    const StatusBadge(
                                                      label: 'Inactive',
                                                      tone: BadgeTone.neutral,
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                children: [
                                                  MetaPill(
                                                    label: formatMoney(p.price, p.gymCurrency),
                                                    icon: Icons.payments_outlined,
                                                  ),
                                                  MetaPill(
                                                    label: '${p.durationInDays} days',
                                                    icon: Icons.schedule_outlined,
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (p.description != null && p.description!.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text(p.description!, style: VoltTypography.caption(c)),
                                    ],
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Text(
                                          p.isActive ? 'Active' : 'Inactive',
                                          style: VoltTypography.caption(c).copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Semantics(
                                          label: 'Plan ${p.name} active',
                                          child: Switch(
                                            value: p.isActive,
                                            onChanged: (val) async {
                                              await AppScope.of(context)
                                                  .adminRepository
                                                  .updatePlan(p.id, isActive: val);
                                              await _load();
                                            },
                                          ),
                                        ),
                                        const Spacer(),
                                        OverflowMenuButton(
                                          tooltip: 'Plan options',
                                          items: [
                                            OverflowMenuItem(
                                              label: 'Delete Plan',
                                              icon: Icons.delete_outline_rounded,
                                              isDestructive: true,
                                              onTap: () async {
                                                final ok = await showConfirmDialog(
                                                  context,
                                                  title: 'Delete ${p.name}?',
                                                  message:
                                                      'Members already on this plan stay unaffected.',
                                                  confirmLabel: 'Delete plan',
                                                  destructive: true,
                                                );
                                                if (!ok || !context.mounted) return;
                                                try {
                                                  await AppScope.of(context)
                                                      .adminRepository
                                                      .deletePlan(p.id);
                                                  await _load();
                                                } on ApiException catch (e) {
                                                  if (context.mounted) {
                                                    showAppSnack(context, e.message, isError: true);
                                                  }
                                                }
                                              },
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )),
                    ],
                  ],
                ),
    );
  }
}

// -----------------------------------------------------------------------------
// 13. Locker Management
// -----------------------------------------------------------------------------
class AdminLockersScreen extends StatefulWidget {
  const AdminLockersScreen({super.key});

  @override
  State<AdminLockersScreen> createState() => _AdminLockersScreenState();
}

class _AdminLockersScreenState extends State<AdminLockersScreen> {
  bool _loading = true;
  String? _error;
  List<LockerModel> _lockers = const [];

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
      final res = await AppScope.of(context).adminRepository.listLockers();
      if (mounted) setState(() => _lockers = res.items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _bulkAddLockers() async {
    final prefixCtrl = TextEditingController(text: 'L-');
    final startCtrl = TextEditingController(text: '1');
    final countCtrl = TextEditingController(text: '10');
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Bulk Provision Lockers', style: VoltTypography.h2(ctx.volt)),
              const SizedBox(height: 12),
              VoltTextField(controller: prefixCtrl, label: 'Prefix'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: VoltTextField(
                      controller: startCtrl,
                      label: 'Start Number',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VoltTextField(
                      controller: countCtrl,
                      label: 'Count',
                      helper: 'Up to 500 at once',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Provision',
                fullWidth: true,
                onPressed: () {
                  final count = int.tryParse(countCtrl.text) ?? 0;
                  if (count < 1 || count > 500) {
                    showAppSnack(ctx, 'Enter a count between 1 and 500.', isError: true);
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true && mounted) {
      try {
        final msg = await AppScope.of(context).adminRepository.bulkCreateLockers(
              count: int.tryParse(countCtrl.text) ?? 10,
              prefix: prefixCtrl.text,
              startNumber: int.tryParse(startCtrl.text) ?? 1,
            );
        if (mounted) showAppSnack(context, msg);
        await _load();
      } on ApiException catch (e) {
        if (mounted) showAppSnack(context, e.message, isError: true);
      }
    }
  }

  Future<void> _assignToMember(LockerModel locker) async {
    final members = (await AppScope.of(context).adminRepository.listMembers(pageSize: 80)).items;
    if (!mounted) return;
    String query = '';
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final c = ctx.volt;
          final filtered = members.where((m) {
            final q = query.trim().toLowerCase();
            if (q.isEmpty) return true;
            return m.fullName.toLowerCase().contains(q) || m.email.toLowerCase().contains(q);
          }).toList();
          return DraggableScrollableSheet(
            initialChildSize: 0.7,
            minChildSize: 0.45,
            maxChildSize: 0.9,
            expand: false,
            builder: (ctx, scroll) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Assign Locker ${locker.lockerNumber}', style: VoltTypography.h2(c)),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'Search members...',
                    ),
                    onChanged: (v) => setModal(() => query = v),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.separated(
                      controller: scroll,
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, idx) {
                        final m = filtered[idx];
                        return VoltCard(
                          onTap: () => Navigator.pop(ctx, m.id),
                          child: Row(
                            children: [
                              MonogramAvatar(label: m.fullName, inverted: m.isActive),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(m.fullName, style: VoltTypography.title(c)),
                                    Text(m.email, style: VoltTypography.caption(c)),
                                  ],
                                ),
                              ),
                              if (m.lockerNumber != null)
                                MetaPill(label: m.lockerNumber!),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      try {
        await AppScope.of(context).adminRepository.assignLocker(locker.id, picked);
        await _load();
      } on ApiException catch (e) {
        if (mounted) showAppSnack(context, e.message, isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final availableCount = _lockers.where((l) => l.isAvailable).length;
    final occupiedCount = _lockers.length - availableCount;
    return VoltScaffold(
      appBar: VoltAppBar(
        title: 'Lockers',
        actions: [
          IconButton(
            tooltip: 'Bulk add lockers',
            onPressed: _bulkAddLockers,
            icon: const Icon(Icons.playlist_add_rounded),
          ),
        ],
      ),
      body: _loading
          ? const VoltScrollBody(children: [SkeletonLoader(showHero: false, showGrid: true, rowCount: 2)])
          : _error != null
              ? VoltScrollBody(children: [ErrorBanner(message: _error!, onRetry: _load)])
              : VoltScrollBody(
                  onRefresh: _load,
                  children: [
                    if (_lockers.isEmpty)
                      EmptyState(
                        icon: Icons.lock_outline_rounded,
                        title: 'No Lockers Set Up',
                        message: 'Bulk provision up to 500 lockers in one tap.',
                        actionLabel: 'Bulk Add Lockers',
                        onAction: _bulkAddLockers,
                      )
                    else ...[
                      SummaryStrip(
                        items: [
                          SummaryStripItem(label: 'Total Lockers', value: '${_lockers.length}'),
                          SummaryStripItem(label: 'Available', value: '$availableCount', highlight: true),
                          SummaryStripItem(label: 'Occupied', value: '$occupiedCount'),
                        ],
                      ),
                      AdaptiveTwoColumnGrid(
                        children: _lockers.map((l) {
                          return LockerTile(
                            lockerNumber: l.lockerNumber,
                            isAvailable: l.isAvailable,
                            assignedMemberName: l.assignedMemberName,
                            onAssign: () => _assignToMember(l),
                            onRelease: () async {
                              final ok = await showConfirmDialog(
                                context,
                                title: 'Release Locker ${l.lockerNumber}?',
                                message:
                                    'This unassigns the locker from ${l.assignedMemberName ?? 'this member'}.',
                                confirmLabel: 'Release locker',
                                destructive: true,
                              );
                              if (!ok || !context.mounted) return;
                              await AppScope.of(context)
                                  .adminRepository
                                  .unassignLocker(l.id);
                              await _load();
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
    );
  }
}

// -----------------------------------------------------------------------------
// 14. Payments & Overdue
// -----------------------------------------------------------------------------
class AdminPaymentsScreen extends StatefulWidget {
  const AdminPaymentsScreen({super.key});

  @override
  State<AdminPaymentsScreen> createState() => _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends State<AdminPaymentsScreen> {
  bool _loading = true;
  bool _showOverdue = false;
  String? _error;
  List<PaymentModel> _payments = const [];
  List<OverdueFeeModel> _overdue = const [];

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
        repo.listPayments(),
        repo.listOverdueFees(),
      ]);
      if (!mounted) return;
      setState(() {
        _payments = (res[0] as PaginatedResponse<PaymentModel>).items;
        _overdue = (res[1] as PaginatedResponse<OverdueFeeModel>).items;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _collectOverdue(OverdueFeeModel fee) async {
    String method = 'cash';
    final ok = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Collect Overdue Fee', style: VoltTypography.h2(ctx.volt)),
              const SizedBox(height: 4),
              Text(
                '${fee.memberName} · ${formatMoney(fee.amountDue, fee.gymCurrency)}',
                style: VoltTypography.caption(ctx.volt),
              ),
              const SizedBox(height: 14),
              SegmentedTabs<String>(
                selected: method,
                onChanged: (v) => setModal(() => method = v),
                options: const [
                  SegmentOption(value: 'cash', label: 'Cash'),
                  SegmentOption(value: 'card', label: 'Card'),
                  SegmentOption(value: 'bank', label: 'Bank'),
                ],
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Confirm Collection',
                fullWidth: true,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await AppScope.of(context).adminRepository.createPayment(
            memberId: fee.memberId,
            amount: fee.amountDue,
            paymentMethod: method,
            status: 'paid',
            notes: 'Collected overdue fee',
          );
      if (mounted) showAppSnack(context, 'Collected fee from ${fee.memberName}');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final totalCollected = _payments
        .where((p) => p.status == 'paid')
        .fold<double>(0.0, (acc, p) => acc + p.amount);
    final currency = _payments.isNotEmpty ? _payments.first.gymCurrency : 'USD';
    final pendingCount = _payments.where((p) => p.status == 'pending').length;
    final overdueCount = _overdue.length;

    return VoltScaffold(
      appBar: const VoltAppBar(title: 'Payments & Overdue'),
      body: VoltScrollBody(
        onRefresh: _load,
        children: [
          SummaryStrip(
            items: [
              SummaryStripItem(
                label: 'Total Collected',
                value: formatMoney(totalCollected, currency),
                highlight: true,
              ),
              SummaryStripItem(
                label: 'Pending',
                value: '$pendingCount',
                tone: pendingCount > 0 ? BadgeTone.warning : BadgeTone.neutral,
              ),
              SummaryStripItem(
                label: 'Overdue Accounts',
                value: '$overdueCount',
                tone: overdueCount > 0 ? BadgeTone.danger : BadgeTone.neutral,
              ),
            ],
          ),
          SegmentedTabs<bool>(
            selected: _showOverdue,
            onChanged: (v) => setState(() => _showOverdue = v),
            options: [
              SegmentOption(value: false, label: 'Ledger (${_payments.length})'),
              SegmentOption(value: true, label: 'Overdue (${_overdue.length})'),
            ],
          ),
          const SizedBox(height: VoltSpacing.gap),
          if (_loading)
            const SkeletonLoader(showHero: false, showGrid: false, rowCount: 3)
          else if (_error != null)
            ErrorBanner(message: _error!, onRetry: _load)
          else if (!_showOverdue) ...[
            if (_payments.isEmpty)
              const EmptyState(
                icon: Icons.payments_outlined,
                title: 'No Payments Yet',
                message: 'Membership payments appear here.',
              )
            else
              ..._payments.map((p) {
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
                              Text(
                                p.memberName ?? 'Member',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: VoltTypography.title(c),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'GG-PAY- ·  · ',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: VoltTypography.caption(c),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                formatMoney(p.amount, p.gymCurrency),
                                style: VoltTypography.tabular(VoltTypography.title(c)),
                              ),
                            ),
                            const SizedBox(height: 4),
                            StatusBadge(label: p.status.toUpperCase(), tone: tone),
                          ],
                        ),
                        const SizedBox(width: 8),
                        if (p.status == 'pending') ...[
                          SecondaryButton(
                            label: 'Confirm',
                            size: ButtonSize.medium,
                            onPressed: () async {
                              await AppScope.of(context)
                                  .adminRepository
                                  .updatePaymentStatus(p.id, 'paid');
                              await _load();
                            },
                          ),
                          const SizedBox(width: 4),
                        ],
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
                                  filename: 'GG-PAY-.pdf',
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
          ] else ...[
            if (_overdue.isEmpty)
              const EmptyState(
                icon: Icons.check_circle_outline_rounded,
                title: 'Nothing overdue — great!',
                message: 'All member dues are currently settled.',
              )
            else
              ..._overdue.map((f) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: VoltCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          MonogramAvatar(label: f.memberName),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  f.memberName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: VoltTypography.title(c),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${f.daysOverdue} days overdue',
                                  style: VoltTypography.caption(c, color: c.warningFg),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  formatMoney(f.amountDue, f.gymCurrency),
                                  style: VoltTypography.tabular(VoltTypography.title(c)),
                                ),
                              ),
                              const SizedBox(height: 4),
                              const StatusBadge(label: 'OVERDUE', tone: BadgeTone.danger),
                            ],
                          ),
                          const SizedBox(width: 8),
                          PrimaryButton(
                            label: 'Collect',
                            size: ButtonSize.medium,
                            onPressed: () => _collectOverdue(f),
                          ),
                          const SizedBox(width: 4),
                          OverflowMenuButton(
                            tooltip: 'Overdue options',
                            items: [
                              OverflowMenuItem(
                                label: 'Send Reminder',
                                icon: Icons.notifications_active_outlined,
                                onTap: () async {
                                  await AppScope.of(context).adminRepository.runReminderSweep();
                                  if (context.mounted) {
                                    showAppSnack(context, 'Reminder sent for overdue accounts.');
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )),          ],
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 15. Club Trainers Management
// -----------------------------------------------------------------------------
class AdminTrainersScreen extends StatefulWidget {
  const AdminTrainersScreen({super.key});

  @override
  State<AdminTrainersScreen> createState() => _AdminTrainersScreenState();
}

class _AdminTrainersScreenState extends State<AdminTrainersScreen> {
  bool _loading = true;
  String? _error;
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
    try {
      final res = await AppScope.of(context).adminRepository.listTrainers();
      if (mounted) setState(() => _trainers = res.items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addTrainer() async {
    final firstCtrl = TextEditingController();
    final lastCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController(text: 'Trainer123!');
    final specCtrl = TextEditingController(text: 'Strength & Conditioning');
    final rateCtrl = TextEditingController(text: '40');
    final expCtrl = TextEditingController(text: '3');

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Add Club Trainer', style: VoltTypography.h2(ctx.volt)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: VoltTextField(controller: firstCtrl, label: 'First name')),
                  const SizedBox(width: 10),
                  Expanded(child: VoltTextField(controller: lastCtrl, label: 'Last name')),
                ],
              ),
              const SizedBox(height: 10),
              VoltTextField(controller: userCtrl, label: 'Username'),
              const SizedBox(height: 10),
              VoltTextField(
                controller: emailCtrl,
                label: 'Email',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 10),
              VoltPasswordField(controller: passCtrl, labelText: 'Temporary Password'),
              const SizedBox(height: 10),
              VoltTextField(controller: specCtrl, label: 'Specialty'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: VoltTextField(
                      controller: rateCtrl,
                      label: 'Hourly Rate',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VoltTextField(
                      controller: expCtrl,
                      label: 'Years Experience',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Add trainer',
                fullWidth: true,
                onPressed: () async {
                  try {
                    await AppScope.of(context).adminRepository.createTrainer(
                          username: userCtrl.text,
                          email: emailCtrl.text,
                          password: passCtrl.text,
                          firstName: firstCtrl.text,
                          lastName: lastCtrl.text,
                          specialty: specCtrl.text,
                          hourlyRate: double.tryParse(rateCtrl.text) ?? 0,
                          experienceYears: int.tryParse(expCtrl.text) ?? 1,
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
      ),
    );
    if (ok == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return VoltScaffold(
      appBar: VoltAppBar(
        title: 'Club Trainers',
        actions: [
          IconButton(tooltip: 'Add trainer', onPressed: _addTrainer, icon: const Icon(Icons.add_rounded)),
        ],
      ),
      body: _loading
          ? const VoltScrollBody(children: [SkeletonLoader(showHero: false, showGrid: false, rowCount: 3)])
          : _error != null
              ? VoltScrollBody(children: [ErrorBanner(message: _error!, onRetry: _load)])
              : VoltScrollBody(
                  onRefresh: _load,
                  children: [
                    if (_trainers.isEmpty)
                      EmptyState(
                        icon: Icons.sports_outlined,
                        title: 'No Trainers Yet',
                        message: 'Add personal trainers so they can log in and manage sessions.',
                        actionLabel: 'Add Trainer',
                        onAction: _addTrainer,
                      )
                    else ...[
                      SummaryStrip(
                        items: [
                          SummaryStripItem(label: 'Total Staff', value: '${_trainers.length}'),
                          SummaryStripItem(
                            label: 'Available',
                            value: '${_trainers.where((t) => t.isAvailableForBooking).length}',
                            highlight: true,
                          ),
                          SummaryStripItem(
                            label: 'Athletes Coached',
                            value: '${_trainers.fold<int>(0, (acc, t) => acc + t.assignedMembersCount)}',
                          ),
                        ],
                      ),
                      ..._trainers.map((t) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: VoltCard(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  MonogramAvatar(
                                    label: t.fullName,
                                    inverted: t.isAvailableForBooking,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(t.fullName, style: VoltTypography.title(c)),
                                        const SizedBox(height: 2),
                                        Text(t.specialty, style: VoltTypography.caption(c)),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            MetaPill(
                                              label:
                                                  '${formatMoney(t.hourlyRate, t.gymCurrency)}/hr',
                                              icon: Icons.payments_outlined,
                                            ),
                                            MetaPill(
                                              label: '${t.assignedMembersCount} athletes',
                                              icon: Icons.groups_outlined,
                                            ),
                                            StatusBadge(
                                              label: t.isAvailableForBooking
                                                  ? 'Available'
                                                  : 'Unavailable',
                                              tone: t.isAvailableForBooking
                                                  ? BadgeTone.success
                                                  : BadgeTone.neutral,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  OverflowMenuButton(
                                    tooltip: 'Trainer options',
                                    items: [
                                      OverflowMenuItem(
                                        label: 'Remove Trainer',
                                        icon: Icons.delete_outline_rounded,
                                        isDestructive: true,
                                        onTap: () async {
                                          final ok = await showConfirmDialog(
                                            context,
                                            title: 'Remove ${t.fullName}?',
                                            message:
                                                'This unassigns athletes and removes trainer access.',
                                            confirmLabel: 'Remove trainer',
                                            destructive: true,
                                          );
                                          if (!ok || !context.mounted) return;
                                          await AppScope.of(context)
                                              .adminRepository
                                              .deleteTrainer(t.id);
                                          await _load();
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          )),
                    ],
                  ],
                ),
    );
  }
}

// -----------------------------------------------------------------------------
// 16. Reports, Gym Expenses & CSV Export
// -----------------------------------------------------------------------------
class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  bool _loading = true;
  String? _error;
  MonthlyReport? _report;
  List<GymExpenseModel> _expenses = const [];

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
        repo.getMonthlyReport(months: 6),
        repo.listExpenses(),
      ]);
      if (!mounted) return;
      setState(() {
        _report = res[0] as MonthlyReport;
        _expenses = (res[1] as PaginatedResponse<GymExpenseModel>).items;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addExpense() async {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String category = 'rent';
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Record Gym Expense', style: VoltTypography.h2(ctx.volt)),
                const SizedBox(height: 12),
                VoltTextField(controller: titleCtrl, label: 'Title'),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    DropdownMenuItem(value: 'rent', child: Text('Rent / Lease')),
                    DropdownMenuItem(value: 'utilities', child: Text('Utilities')),
                    DropdownMenuItem(value: 'salaries', child: Text('Salaries')),
                    DropdownMenuItem(value: 'equipment', child: Text('Equipment')),
                    DropdownMenuItem(value: 'supplies', child: Text('Supplies')),
                    DropdownMenuItem(value: 'maintenance', child: Text('Maintenance')),
                    DropdownMenuItem(value: 'marketing', child: Text('Marketing')),
                    DropdownMenuItem(value: 'other', child: Text('Other')),
                  ],
                  onChanged: (v) => setModal(() => category = v ?? 'rent'),
                ),
                const SizedBox(height: 10),
                VoltTextField(
                  controller: amountCtrl,
                  label: 'Amount',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Save Expense',
                  fullWidth: true,
                  onPressed: () {
                    final amt = double.tryParse(amountCtrl.text);
                    if (titleCtrl.text.trim().length < 2 || amt == null) {
                      showAppSnack(
                        ctx,
                        'Enter an expense title (min 2 chars) and valid amount.',
                        isError: true,
                      );
                      return;
                    }
                    Navigator.pop(ctx, true);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok == true && mounted) {
      await AppScope.of(context).adminRepository.createExpense(
            title: titleCtrl.text,
            category: category,
            amount: double.parse(amountCtrl.text),
          );
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final r = _report;
    double maxMonthlyVal = 1.0;
    if (r != null) {
      for (final m in r.months) {
        if (m.revenuePaid > maxMonthlyVal) maxMonthlyVal = m.revenuePaid;
        if (m.expensesTotal > maxMonthlyVal) maxMonthlyVal = m.expensesTotal;
      }
    }

    return VoltScaffold(
      appBar: VoltAppBar(
        title: 'Reports & Expenses',
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: c.onIdentityCard,
                minimumSize: const Size(48, 48),
              ),
              onPressed: () async {
                final bytes = await AppScope.of(context).adminRepository.exportRevenueCsv();
                await shareExportedFile(
                  bytes: bytes,
                  filename: 'gymgrid-revenue-report.csv',
                  mimeType: 'text/csv',
                );
                if (context.mounted) {
                  showAppSnack(context, 'Exported gymgrid-revenue-report.csv');
                }
              },
              icon: const Icon(Icons.download_outlined, size: 18),
              label: const Text('Export'),
            ),
          ),
        ],
      ),
      body: _loading
          ? const VoltScrollBody(children: [SkeletonLoader(showHero: true, showGrid: true, rowCount: 2)])
          : _error != null
              ? VoltScrollBody(children: [ErrorBanner(message: _error!, onRetry: _load)])
              : VoltScrollBody(
                  onRefresh: _load,
                  children: [
                    if (r != null) ...[
                      HeroCard(
                        label: 'Total Revenue',
                        value: formatMoney(r.totalRevenue, r.currency),
                        caption:
                            'Plans ${formatMoney(r.membershipRevenue, r.currency)} · Store ${formatMoney(r.storeRevenue, r.currency)}',
                      ),
                      const SizedBox(height: VoltSpacing.gap),
                      SummaryStrip(
                        items: [
                          SummaryStripItem(
                            label: 'Gym Expenses',
                            value: formatMoney(r.totalExpenses, r.currency),
                          ),
                          SummaryStripItem(
                            label: 'Net Profit',
                            value: formatMoney(r.netProfit, r.currency),
                            highlight: r.netProfit >= 0,
                          ),
                          SummaryStripItem(
                            label: 'Pending Dues',
                            value: formatMoney(r.totalPending, r.currency),
                          ),
                        ],
                      ),
                      const SizedBox(height: VoltSpacing.lg),
                      const SectionHeader(
                        title: 'Monthly Breakdown',
                        subtitle: 'Revenue vs operating expenses',
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: c.accent,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('Revenue', style: VoltTypography.caption(c)),
                          const SizedBox(width: 16),
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: c.textMuted,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('Expenses', style: VoltTypography.caption(c)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ...r.months.reversed.map((m) {
                        final revRatio = (m.revenuePaid / maxMonthlyVal).clamp(0.0, 1.0);
                        final expRatio = (m.expensesTotal / maxMonthlyVal).clamp(0.0, 1.0);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: VoltCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(m.month, style: VoltTypography.title(c)),
                                    ),
                                    StatusBadge(
                                      label: formatMoney(m.netProfit, r.currency),
                                      tone: m.netProfit >= 0
                                          ? BadgeTone.success
                                          : BadgeTone.danger,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                VoltProgressBar(
                                  value: revRatio,
                                  fillColor: c.primary,
                                  semanticsLabel: 'Revenue ${m.month}',
                                ),
                                const SizedBox(height: 6),
                                VoltProgressBar(
                                  value: expRatio,
                                  fillColor: c.textMuted,
                                  semanticsLabel: 'Expenses ${m.month}',
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Rev ${formatMoney(m.revenuePaid, r.currency)} · Exp ${formatMoney(m.expensesTotal, r.currency)}',
                                  style: VoltTypography.tabular(VoltTypography.caption(c)),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                    const SizedBox(height: VoltSpacing.md),
                    SectionHeader(
                      title: 'Expenses Ledger (${_expenses.length})',
                      trailing: PrimaryButton(
                        label: '+ Add expense',
                        icon: Icons.add_rounded,
                        size: ButtonSize.medium,
                        onPressed: _addExpense,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_expenses.isEmpty)
                      const EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'No Expenses Recorded',
                        message: 'Log club rent, utilities, or equipment costs here.',
                      )
                    else
                      ..._expenses.map((e) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: VoltCard(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  const MonogramAvatar(
                                    label: 'E',
                                    icon: Icons.receipt_outlined,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(e.title, style: VoltTypography.title(c)),
                                        Text(
                                          '${e.category.toUpperCase()} · ${formatMoney(e.amount, e.gymCurrency)} · ${formatShortDate(e.expenseDate)}',
                                          style: VoltTypography.tabular(VoltTypography.caption(c)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  OverflowMenuButton(
                                    tooltip: 'Options for ${e.title}',
                                    items: [
                                      OverflowMenuItem(
                                        label: 'Delete expense',
                                        icon: Icons.delete_outline_rounded,
                                        isDestructive: true,
                                        onTap: () async {
                                          final repo = AppScope.of(context).adminRepository;
                                          final ok = await showConfirmDialog(
                                            context,
                                            title: 'Delete ${e.title}?',
                                            message: 'Removes this expense from club reports.',
                                            confirmLabel: 'Delete expense',
                                            destructive: true,
                                          );
                                          if (!ok || !context.mounted) return;
                                          await repo.deleteExpense(e.id);
                                          if (context.mounted) {
                                            showAppSnack(
                                              context,
                                              'Deleted ${e.title}',
                                              actionLabel: 'Undo',
                                              onAction: () async {
                                                await repo.createExpense(
                                                  title: e.title,
                                                  category: e.category,
                                                  amount: e.amount,
                                                );
                                                if (context.mounted) await _load();
                                              },
                                            );
                                          }
                                          await _load();
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          )),
                  ],
                ),
    );
  }
}

// -----------------------------------------------------------------------------
// 17. Audit Logs & Reminder Sweeps
// -----------------------------------------------------------------------------
class AdminAuditsScreen extends StatefulWidget {
  const AdminAuditsScreen({super.key});

  @override
  State<AdminAuditsScreen> createState() => _AdminAuditsScreenState();
}

class _AdminAuditsScreenState extends State<AdminAuditsScreen> {
  bool _loading = true;
  String? _error;
  String? _actionFilter;
  List<AuditLogModel> _logs = const [];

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
      final res = await AppScope.of(context).adminRepository.listAuditLogs();
      if (mounted) setState(() => _logs = res.items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _runSweep() async {
    final confirm = await showConfirmDialog(
      context,
      title: 'Run Reminder Sweep?',
      message: 'Send reminders to expiring and overdue members?',
      confirmLabel: 'Send reminders',
    );
    if (!confirm || !mounted) return;
    try {
      final res = await AppScope.of(context).adminRepository.runReminderSweep();
      if (mounted) {
        final total = (res['expiring_flagged'] as int? ?? 0) + (res['overdue_flagged'] as int? ?? 0);
        showAppSnack(context, '$total reminders sent.');
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final filtered = _logs.where((log) {
      if (_actionFilter == null) return true;
      final act = log.action.toLowerCase();
      if (_actionFilter == 'other') {
        return act != 'create' && act != 'assign' && act != 'confirm';
      }
      return act == _actionFilter;
    }).toList();

    return VoltScaffold(
      appBar: VoltAppBar(
        title: 'Audit Logs & Alerts',
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: c.onIdentityCard,
                side: BorderSide(color: c.onIdentityCard.withValues(alpha: 0.45)),
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              icon: const Icon(Icons.notifications_active_outlined, size: 16),
              label: const Text('Run Sweep'),
              onPressed: _runSweep,
            ),
          ),
        ],
      ),
      body: _loading
          ? const VoltScrollBody(children: [SkeletonLoader(showHero: false, showGrid: false, rowCount: 4)])
          : _error != null
              ? VoltScrollBody(children: [ErrorBanner(message: _error!, onRetry: _load)])
              : VoltScrollBody(
                  onRefresh: _load,
                  children: [
                    FilterChipsRow<String?>(
                      selected: _actionFilter,
                      onSelected: (v) => setState(() => _actionFilter = v),
                      items: const [
                        FilterChipItem(value: null, label: 'All'),
                        FilterChipItem(value: 'create', label: 'Create'),
                        FilterChipItem(value: 'assign', label: 'Assign'),
                        FilterChipItem(value: 'confirm', label: 'Confirm'),
                        FilterChipItem(value: 'other', label: 'Other'),
                      ],
                    ),
                    const SizedBox(height: VoltSpacing.gap),
                    if (filtered.isEmpty)
                      const EmptyState(
                        icon: Icons.history_outlined,
                        title: 'No Audit Activity Yet',
                        message: 'Club actions appear here automatically.',
                      )
                    else
                      ...() {
                        final Map<String, List<AuditLogModel>> grouped = {};
                        final now = DateTime.now();
                        for (final log in filtered) {
                          final dt = log.createdAt ?? now;
                          final isToday = dt.year == now.year && dt.month == now.month && dt.day == now.day;
                          final isYesterday = dt.year == now.year && dt.month == now.month && dt.day == now.day - 1;
                          final group = isToday ? 'Today' : (isYesterday ? 'Yesterday' : formatShortDate(dt));
                          (grouped[group] ??= []).add(log);
                        }
                        return grouped.entries.expand((entry) => [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8, top: 4),
                            child: SectionHeader(title: entry.key, subtitle: '${entry.value.length} recorded events'),
                          ),
                          ...entry.value.map((log) {
                        final act = log.action.toUpperCase();
                        final tone = act == 'CREATE' ? BadgeTone.volt : BadgeTone.neutral;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: VoltCard(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const MonogramAvatar(
                                  label: 'A',
                                  size: 40,
                                  icon: Icons.history_outlined,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(log.summary, style: VoltTypography.title(c)),
                                          ),
                                          const SizedBox(width: 6),
                                          StatusBadge(label: act, tone: tone),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${log.actorUsername} · ${log.entityType} #${log.entityId} · ${formatDateTime(log.createdAt)}',
                                        style: VoltTypography.caption(c),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ]);
                  }(),
                  ],
                ),
    );
  }
}
