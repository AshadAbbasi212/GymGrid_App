import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/common_models.dart';
import '../../../data/models/member_models.dart';
import '../../../data/models/operations_models.dart';

class AdminCheckInTab extends StatefulWidget {
  const AdminCheckInTab({super.key});

  @override
  State<AdminCheckInTab> createState() => _AdminCheckInTabState();
}

class _AdminCheckInTabState extends State<AdminCheckInTab> {
  bool _loading = true;
  String? _error;
  String? _statusFilter;
  AttendanceSummary? _summary;
  List<AttendanceRecordModel> _records = const [];
  List<String> _lastWarnings = const [];
  final _searchCtrl = TextEditingController();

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
    final repo = AppScope.of(context).adminRepository;
    try {
      final res = await Future.wait([
        repo.getAttendanceSummary(),
        repo.listAttendance(status: _statusFilter, search: _searchCtrl.text),
      ]);
      if (!mounted) return;
      setState(() {
        _summary = res[0] as AttendanceSummary;
        _records = (res[1] as PaginatedResponse<AttendanceRecordModel>).items;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int? _parseMemberIdFromQr(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('GYMGRID:MEMBER:')) {
      final parts = trimmed.split(':');
      if (parts.length >= 3) return int.tryParse(parts[2]);
    }
    return int.tryParse(trimmed);
  }

  Future<void> _performCheckIn(int memberId) async {
    try {
      final rec = await AppScope.of(context).adminRepository.checkInMember(memberId);
      if (!mounted) return;
      setState(() => _lastWarnings = rec.warnings);
      showAppSnack(context, 'Checked in ${rec.memberName}', withFloatingNav: true);
      await _load();
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true, withFloatingNav: true);
    }
  }

  Future<void> _openQrScanner() async {
    bool handled = false;
    bool torchOn = false;
    final codeCtrl = TextEditingController();

    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final c = ctx.volt;
          return SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.78,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                16 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Scan Member QR Pass', style: VoltTypography.h2(c)),
                      ),
                      IconButton(
                        tooltip: torchOn ? 'Turn off flashlight' : 'Turn on flashlight',
                        onPressed: () => setModal(() => torchOn = !torchOn),
                        icon: Icon(torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded),
                      ),
                      IconButton(
                        tooltip: 'Close scanner',
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Semantics(
                      label: 'QR code camera scanner viewfinder',
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(VoltRadius.hero),
                            child: MobileScanner(
                              onDetect: (capture) {
                                if (handled) return;
                                for (final barcode in capture.barcodes) {
                                  final raw = barcode.rawValue;
                                  if (raw != null && raw.isNotEmpty) {
                                    handled = true;
                                    Navigator.pop(ctx, raw);
                                    break;
                                  }
                                }
                              },
                            ),
                          ),
                          Center(
                            child: Container(
                              width: 210,
                              height: 210,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: c.accent, width: 3),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Point camera at GYMGRID:MEMBER QR code',
                    textAlign: TextAlign.center,
                    style: VoltTypography.caption(c),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: VoltTextField(
                          controller: codeCtrl,
                          label: 'Enter code manually',
                          hint: 'GYMGRID:MEMBER:12:1 or ID',
                        ),
                      ),
                      const SizedBox(width: 8),
                      PrimaryButton(
                        label: 'Check In',
                        size: ButtonSize.medium,
                        onPressed: () {
                          if (codeCtrl.text.trim().isNotEmpty) {
                            Navigator.pop(ctx, codeCtrl.text.trim());
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (code != null && mounted) {
      final id = _parseMemberIdFromQr(code);
      if (id == null) {
        showAppSnack(
          context,
          'Invalid GymGrid QR payload: $code',
          isError: true,
          withFloatingNav: true,
        );
        return;
      }
      await _performCheckIn(id);
    }
  }

  Future<void> _openMemberPickerCheckIn() async {
    String query = '';
    List<MemberModel> members = const [];
    try {
      members = (await AppScope.of(context).adminRepository.listMembers(pageSize: 80)).items;
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true, withFloatingNav: true);
      return;
    }
    if (!mounted) return;

    final pickedId = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final c = ctx.volt;
          final filtered = members.where((m) {
            final q = query.trim().toLowerCase();
            if (q.isEmpty) return true;
            return m.fullName.toLowerCase().contains(q) ||
                m.username.toLowerCase().contains(q) ||
                m.email.toLowerCase().contains(q);
          }).toList();

          return DraggableScrollableSheet(
            initialChildSize: 0.75,
            minChildSize: 0.45,
            maxChildSize: 0.9,
            expand: false,
            builder: (ctx, scroll) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Check In Member', style: VoltTypography.h2(c)),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'Search by name, username, or email',
                    ),
                    onChanged: (v) => setModal(() => query = v),
                  ),
                  const SizedBox(height: 12),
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
                                    Text(
                                      '${m.membershipPlanName ?? 'No plan'} · ${m.email}',
                                      style: VoltTypography.caption(c),
                                    ),
                                  ],
                                ),
                              ),
                              StatusBadge(
                                label: m.isActive ? 'Active' : 'Inactive',
                                tone: m.isActive ? BadgeTone.success : BadgeTone.warning,
                              ),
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
    if (pickedId != null) await _performCheckIn(pickedId);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final s = _summary;

    return VoltScrollBody(
      onRefresh: _load,
      children: [
        IdentityCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.accent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.qr_code_scanner_rounded, color: c.onAccent, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Front Desk Check-In',
                          style: VoltTypography.h2(c, color: c.onIdentityCard),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Scan QR pass or look up a member manually',
                          style: VoltTypography.caption(c, color: c.onIdentityMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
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
                      onPressed: _openQrScanner,
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.qr_code_scanner_rounded, size: 18),
                            SizedBox(width: 6),
                            Text('Scan QR', maxLines: 1, softWrap: false),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.onIdentityCard,
                        side: BorderSide(color: c.onIdentityCard.withValues(alpha: 0.4)),
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      ),
                      onPressed: _openMemberPickerCheckIn,
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.person_search_outlined, size: 18),
                            SizedBox(width: 6),
                            Text('Member Lookup', maxLines: 1, softWrap: false),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: VoltSpacing.gap),
        SummaryStrip(
          items: [
            SummaryStripItem(
              label: 'Visits Today',
              value: '${s?.totalVisits ?? 0}',
            ),
            SummaryStripItem(
              label: 'On Floor Now',
              value: '${s?.currentlyCheckedIn ?? 0}',
              highlight: true,
            ),
            SummaryStripItem(
              label: 'Completed',
              value: '${s?.completedSessions ?? 0}',
            ),
          ],
        ),
        if (_lastWarnings.isNotEmpty) ...[
          const SizedBox(height: VoltSpacing.gap),
          StatusBanner(
            tone: BannerTone.warning,
            message: 'Reception Alert: ${_lastWarnings.join(' · ')}',
          ),
        ],
        const SizedBox(height: VoltSpacing.gap),
        FilterChipsRow<String?>(
          selected: _statusFilter,
          onSelected: (val) {
            setState(() => _statusFilter = val);
            _load();
          },
          items: const [
            FilterChipItem(value: null, label: 'All Visits'),
            FilterChipItem(value: 'checked_in', label: 'On Floor'),
            FilterChipItem(value: 'checked_out', label: 'Checked Out'),
          ],
        ),
        const SizedBox(height: VoltSpacing.gap),
        SectionHeader(
          title: 'Attendance Log',
          subtitle: '${_records.length} visit(s)',
        ),
        const SizedBox(height: 10),
        if (_loading)
          const SkeletonLoader(showHero: false, showGrid: false, rowCount: 3)
        else if (_error != null)
          ErrorBanner(message: _error!, onRetry: _load)
        else if (_records.isEmpty)
          const EmptyState(
            icon: Icons.how_to_reg_outlined,
            title: 'No visits yet today',
            message: 'Scan a member pass or look up a member to check them in.',
          )
        else
          ..._records.map((rec) {
            final onFloor = rec.checkOutAt == null;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: VoltCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    MonogramAvatar(label: rec.memberName, inverted: onFloor),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(rec.memberName, style: VoltTypography.title(c)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              MetaPill(
                                label: 'In ${formatDateTime(rec.checkInAt)}',
                                icon: Icons.login_rounded,
                              ),
                              if (rec.checkOutAt != null)
                                MetaPill(
                                  label: 'Out ${formatDateTime(rec.checkOutAt)}',
                                  icon: Icons.logout_rounded,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (onFloor)
                      SecondaryButton(
                        label: 'Check Out',
                        size: ButtonSize.medium,
                        onPressed: () async {
                          await AppScope.of(context).adminRepository.checkOutRecord(rec.id);
                          if (!context.mounted) return;
                          showAppSnack(
                            context,
                            'Checked out ${rec.memberName}',
                            withFloatingNav: true,
                          );
                          await _load();
                        },
                      )
                    else
                      const StatusBadge(label: 'Done', tone: BadgeTone.neutral),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
