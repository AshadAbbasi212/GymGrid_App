import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/coaching_models.dart';
import '../../../data/models/common_models.dart';
import '../../../data/models/gym_models.dart';
import '../../../data/models/member_models.dart';

class AdminMembersTab extends StatefulWidget {
  const AdminMembersTab({super.key});

  @override
  State<AdminMembersTab> createState() => _AdminMembersTabState();
}

class _AdminMembersTabState extends State<AdminMembersTab> {
  bool _loading = true;
  String? _error;
  String? _statusFilter;
  final _searchCtrl = TextEditingController();
  List<MemberModel> _members = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await AppScope.of(context).adminRepository.listMembers(
            status: _statusFilter,
            search: _searchCtrl.text,
          );
      if (mounted) setState(() => _members = res.items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCreateMember() async {
    final repo = AppScope.of(context).adminRepository;
    List<MembershipPlanModel> plans = const [];
    List<LockerModel> lockers = const [];
    List<TrainerModel> trainers = const [];
    try {
      final meta = await Future.wait([
        repo.listPlans(isActive: true),
        repo.listLockers(isAvailable: true),
        repo.listTrainers(),
      ]);
      plans = (meta[0] as PaginatedResponse<MembershipPlanModel>).items;
      lockers = (meta[1] as PaginatedResponse<LockerModel>).items;
      trainers = (meta[2] as PaginatedResponse<TrainerModel>).items;
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true, withFloatingNav: true);
      return;
    }
    if (!mounted) return;

    final formKey = GlobalKey<FormState>();
    final firstCtrl = TextEditingController();
    final lastCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController(text: 'Member123!');
    int? planId = plans.isNotEmpty ? plans.first.id : null;
    int? lockerId;
    int? trainerId;
    String paymentMethod = 'cash';
    String paymentStatus = 'paid';

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Enroll New Member', style: VoltTypography.h2(ctx.volt)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: VoltTextField(
                          controller: firstCtrl,
                          label: 'First name',
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: VoltTextField(
                          controller: lastCtrl,
                          label: 'Last name',
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  VoltTextField(
                    controller: userCtrl,
                    label: 'Username',
                    validator: (v) => (v == null || v.trim().length < 3) ? 'Min 3 chars' : null,
                  ),
                  const SizedBox(height: 10),
                  VoltTextField(
                    controller: emailCtrl,
                    label: 'Email',
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) => (v == null || !v.contains('@')) ? 'Valid email required' : null,
                  ),
                  const SizedBox(height: 10),
                  VoltTextField(
                    controller: phoneCtrl,
                    label: 'Phone',
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 10),
                  VoltPasswordField(
                    controller: passCtrl,
                    labelText: 'Initial Password',
                    helperText: 'Share with member to log in',
                    validator: (v) => (v == null || v.length < 8) ? 'Min 8 chars' : null,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: planId,
                    decoration: const InputDecoration(labelText: 'Membership Plan'),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('No plan yet')),
                      ...plans.map(
                        (p) => DropdownMenuItem<int?>(
                          value: p.id,
                          child: Text('${p.name} (${formatMoney(p.price, p.gymCurrency)})'),
                        ),
                      ),
                    ],
                    onChanged: (v) => setModal(() => planId = v),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int?>(
                          initialValue: lockerId,
                          decoration: const InputDecoration(labelText: 'Locker (optional)'),
                          items: [
                            const DropdownMenuItem<int?>(value: null, child: Text('None')),
                            ...lockers.map(
                              (l) => DropdownMenuItem<int?>(
                                value: l.id,
                                child: Text(l.lockerNumber),
                              ),
                            ),
                          ],
                          onChanged: (v) => setModal(() => lockerId = v),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int?>(
                          initialValue: trainerId,
                          decoration: const InputDecoration(labelText: 'Coach (optional)'),
                          items: [
                            const DropdownMenuItem<int?>(value: null, child: Text('None')),
                            ...trainers.map(
                              (t) => DropdownMenuItem<int?>(
                                value: t.id,
                                child: Text(t.fullName),
                              ),
                            ),
                          ],
                          onChanged: (v) => setModal(() => trainerId = v),
                        ),
                      ),
                    ],
                  ),
                  if (planId != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: paymentMethod,
                            decoration: const InputDecoration(labelText: 'Method'),
                            items: const [
                              DropdownMenuItem(value: 'cash', child: Text('Cash')),
                              DropdownMenuItem(value: 'card', child: Text('Card')),
                              DropdownMenuItem(value: 'bank', child: Text('Bank')),
                            ],
                            onChanged: (v) => setModal(() => paymentMethod = v ?? 'cash'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: paymentStatus,
                            decoration: const InputDecoration(labelText: 'Fee Status'),
                            items: const [
                              DropdownMenuItem(value: 'paid', child: Text('Paid (Active)')),
                              DropdownMenuItem(value: 'pending', child: Text('Pending')),
                            ],
                            onChanged: (v) => setModal(() => paymentStatus = v ?? 'paid'),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'Enroll Member',
                    fullWidth: true,
                    onPressed: () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      try {
                        await repo.createMember(
                          username: userCtrl.text,
                          email: emailCtrl.text,
                          password: passCtrl.text,
                          firstName: firstCtrl.text,
                          lastName: lastCtrl.text,
                          phone: phoneCtrl.text,
                          membershipPlanId: planId,
                          lockerId: lockerId,
                          assignedTrainerId: trainerId,
                          isActive: paymentStatus == 'paid',
                          paymentMethod: paymentMethod,
                          paymentStatus: paymentStatus,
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
        ),
      ),
    );
    if (created == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final hasActiveFilters = _statusFilter != null || _searchCtrl.text.trim().isNotEmpty;

    return VoltScrollBody(
      onRefresh: _load,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: 'Search members...',
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _searchCtrl.clear();
                              _load();
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                  onSubmitted: (_) => _load(),
                ),
              ),
              const SizedBox(width: 10),
              PrimaryButton(
                label: 'Add',
                icon: Icons.person_add_outlined,
                size: ButtonSize.medium,
                onPressed: _openCreateMember,
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilterChipsRow<String?>(
            selected: _statusFilter,
            onSelected: (val) {
              setState(() => _statusFilter = val);
              _load();
            },
            items: const [
              FilterChipItem(value: null, label: 'All'),
              FilterChipItem(value: 'active', label: 'Active'),
              FilterChipItem(value: 'pending_activation', label: 'Pending'),
              FilterChipItem(value: 'expiring_soon', label: 'Expiring in 7 days'),
              FilterChipItem(value: 'expired', label: 'Expired'),
              FilterChipItem(value: 'inactive', label: 'Inactive'),
            ],
          ),
        ],
      ),
      children: [
        if (_members.isNotEmpty)
          SummaryStrip(
            items: [
              SummaryStripItem(
                label: 'Total Members',
                value: '${_members.length}',
              ),
              SummaryStripItem(
                label: 'Active',
                value: '${_members.where((m) => m.isActive && !m.isExpired).length}',
                highlight: true,
              ),
              SummaryStripItem(
                label: 'Expiring Soon',
                value: '${_members.where((m) => m.daysRemaining != null && m.daysRemaining! <= 7 && m.daysRemaining! > 0).length}',
                tone: BadgeTone.warning,
              ),
            ],
          ),
        SectionHeader(
          title: 'Member roster',
          subtitle: '${_members.length} member(s)',
        ),
        const SizedBox(height: 10),
        if (_loading)
          const SkeletonLoader(showHero: false, showGrid: false, rowCount: 4)
        else if (_error != null)
          ErrorBanner(message: _error!, onRetry: _load)
        else if (_members.isEmpty)
          EmptyState(
            icon: Icons.people_outline_rounded,
            title: hasActiveFilters ? 'No members match your filters' : 'No Members Found',
            message: hasActiveFilters
                ? 'Try clearing your search or status filter.'
                : 'Add your first member directly into your gym.',
            actionLabel: hasActiveFilters ? 'Clear filters' : 'Add Member',
            onAction: hasActiveFilters
                ? () {
                    _searchCtrl.clear();
                    setState(() => _statusFilter = null);
                    _load();
                  }
                : _openCreateMember,
          )
        else
          ..._members.map((m) {
            final badge = !m.isActive
                ? (m.latestPaymentStatus == 'pending'
                    ? ('Pending', BadgeTone.warning)
                    : ('Inactive', BadgeTone.danger))
                : (m.isExpired
                    ? ('Expired', BadgeTone.danger)
                    : ((m.daysRemaining != null && m.daysRemaining! <= 7)
                        ? ('${m.daysRemaining}d left', BadgeTone.warning)
                        : ('Active', BadgeTone.success)));

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: VoltCard(
                padding: const EdgeInsets.all(14),
                onTap: () async {
                  await context.push('/admin/member/${m.id}');
                  if (mounted) _load();
                },
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MonogramAvatar(
                      label: m.fullName,
                      inverted: m.isActive && !m.isExpired,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(m.fullName, style: VoltTypography.title(c)),
                              StatusBadge(label: badge.$1, tone: badge.$2),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(m.email, style: VoltTypography.caption(c)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              MetaPill(
                                label: m.membershipPlanName ?? 'No plan',
                                icon: Icons.layers_outlined,
                              ),
                              if (m.lockerNumber != null)
                                MetaPill(
                                  label: 'Locker ${m.lockerNumber}',
                                  icon: Icons.lock_outline_rounded,
                                ),
                              if (m.assignedTrainerName != null)
                                MetaPill(
                                  label: m.assignedTrainerName!,
                                  icon: Icons.sports_outlined,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Icon(Icons.chevron_right_rounded, color: c.textMuted),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
