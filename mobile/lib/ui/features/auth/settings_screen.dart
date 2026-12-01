import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/auth_models.dart';
import '../../../data/models/common_models.dart';
import '../../../data/models/gym_models.dart';
import '../../../data/models/operations_models.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final session = deps.session;
    final user = session.user;
    final c = context.volt;

    return VoltScaffold(
      appBar: const VoltAppBar(title: 'Account Settings'),
      body: VoltScrollBody(
        children: [
          if (user != null)
            IdentityCard(
              child: Row(
                children: [
                  MonogramAvatar(label: user.fullName, size: 50, onIdentity: true),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.fullName,
                          style: VoltTypography.title(c, color: c.onIdentityCard)
                              .copyWith(fontSize: 17),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ' · ',
                          style: VoltTypography.caption(c, color: c.onIdentityMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(
                    label: user.role.apiValue.replaceAll('_', ' ').toUpperCase(),
                    tone: BadgeTone.volt,
                  ),
                ],
              ),
            ),
          const SizedBox(height: VoltSpacing.gap),
          VoltCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(
                  title: 'Appearance',
                  subtitle: 'Theme preference across GymGrid',
                ),
                const SizedBox(height: 12),
                SegmentedTabs<ThemeMode>(
                  selected: session.themeMode,
                  onChanged: (mode) => session.setThemeMode(mode),
                  options: const [
                    SegmentOption(value: ThemeMode.system, label: 'System'),
                    SegmentOption(value: ThemeMode.light, label: 'Light'),
                    SegmentOption(value: ThemeMode.dark, label: 'Dark'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: VoltSpacing.gap),
          VoltCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                _SettingsNavTile(
                  icon: Icons.person_outline_rounded,
                  title: 'Personal Information',
                  subtitle: 'Name, contact number & street address',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const _PersonalInfoPage(),
                      ),
                    );
                  },
                ),
                Divider(height: 1, indent: 56, endIndent: 16, color: c.border.withValues(alpha: 0.5)),
                _SettingsNavTile(
                  icon: Icons.lock_outline_rounded,
                  title: 'Password & Security',
                  subtitle: 'Update account password',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const _PasswordSecurityPage(),
                      ),
                    );
                  },
                ),
                if (user?.role == UserRole.gymAdmin) ...[
                  Divider(height: 1, indent: 56, endIndent: 16, color: c.border.withValues(alpha: 0.5)),
                  _SettingsNavTile(
                    icon: Icons.fitness_center_rounded,
                    title: 'Club Profile',
                    subtitle: 'Facility details, operating currency & status',
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const _ClubProfilePage(),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: VoltSpacing.gap),
          DebugOnly(
            child: VoltCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(
                    title: 'Developer & Server Diagnostics',
                    subtitle: 'Visible only during active development',
                  ),
                  const SizedBox(height: 10),
                  Material(
                    color: Colors.transparent,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.dns_outlined),
                      title: Text(session.apiBaseUrl, style: VoltTypography.caption(c)),
                      subtitle: const Text('Backend API Endpoint'),
                      trailing: const Icon(Icons.edit_outlined, size: 20),
                      onTap: () async {
                        final ctrl = TextEditingController(text: session.apiBaseUrl);
                        final saved = await showDialog<String>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Backend Server URL'),
                            content: TextField(controller: ctrl),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                              FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Save')),
                            ],
                          ),
                        );
                        if (saved != null && context.mounted) {
                          await session.setApiBaseUrl(saved);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: VoltSpacing.lg),
          DangerOutlinedButton(
            label: 'Sign Out',
            fullWidth: true,
            onPressed: () async {
              final confirm = await showConfirmDialog(
                context,
                title: 'Sign out?',
                message: 'You will need to sign in again to access your account.',
                confirmLabel: 'Sign Out',
                destructive: true,
              );
              if (confirm && context.mounted) {
                await session.logout();
              }
            },
          ),
          const SizedBox(height: VoltSpacing.lg),
        ],
      ),
    );
  }
}

class _SettingsNavTile extends StatelessWidget {
  const _SettingsNavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: c.segmentTrack,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: c.border),
              ),
              child: Icon(icon, size: 20, color: c.accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: VoltTypography.bodyStrong(c)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: VoltTypography.caption(c)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.textMuted),
          ],
        ),
      ),
    );
  }
}

class _PersonalInfoPage extends StatefulWidget {
  const _PersonalInfoPage();

  @override
  State<_PersonalInfoPage> createState() => _PersonalInfoPageState();
}

class _PersonalInfoPageState extends State<_PersonalInfoPage> {
  final _firstCtrl = TextEditingController();
  final _lastCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();

  bool _initialized = false;
  bool _saving = false;
  bool _dirty = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final user = AppScope.of(context).session.user;
      if (user != null) {
        _firstCtrl.text = user.firstName;
        _lastCtrl.text = user.lastName;
        _phoneCtrl.text = user.phone;
        _addressCtrl.text = user.address;
      }
      _initialized = true;
    }
  }

  void _checkDirty() {
    final user = AppScope.of(context).session.user;
    if (user == null) return;
    final dirty = _firstCtrl.text.trim() != user.firstName.trim() ||
        _lastCtrl.text.trim() != user.lastName.trim() ||
        _phoneCtrl.text.trim() != user.phone.trim() ||
        _addressCtrl.text.trim() != user.address.trim();
    if (dirty != _dirty) setState(() => _dirty = dirty);
  }

  @override
  void dispose() {
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await AppScope.of(context).session.updateProfile(
            firstName: _firstCtrl.text,
            lastName: _lastCtrl.text,
            phone: _phoneCtrl.text,
            address: _addressCtrl.text,
          );
      if (mounted) {
        setState(() => _dirty = false);
        showAppSnack(context, 'Profile updated successfully.');
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return VoltScaffold(
      appBar: const VoltAppBar(title: 'Personal Information'),
      bottomBar: StickyActionBar(
        child: PrimaryButton(
          label: 'Save Profile',
          fullWidth: true,
          size: ButtonSize.large,
          loading: _saving,
          onPressed: _dirty ? _save : null,
        ),
      ),
      body: VoltScrollBody(
        children: [
          VoltCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdaptiveTwoColumnGrid(
                  children: [
                    VoltTextField(
                      controller: _firstCtrl,
                      label: 'First name',
                      onChanged: (_) => _checkDirty(),
                    ),
                    VoltTextField(
                      controller: _lastCtrl,
                      label: 'Last name',
                      onChanged: (_) => _checkDirty(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                VoltTextField(
                  controller: _phoneCtrl,
                  label: 'Phone',
                  prefixIcon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  onChanged: (_) => _checkDirty(),
                ),
                const SizedBox(height: 12),
                VoltTextField(
                  controller: _addressCtrl,
                  label: 'Address',
                  prefixIcon: Icons.location_on_outlined,
                  onChanged: (_) => _checkDirty(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PasswordSecurityPage extends StatefulWidget {
  const _PasswordSecurityPage();

  @override
  State<_PasswordSecurityPage> createState() => _PasswordSecurityPageState();
}

class _PasswordSecurityPageState extends State<_PasswordSecurityPage> {
  final _currPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();

  bool _saving = false;
  String _newPassValue = '';

  @override
  void dispose() {
    _currPassCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_currPassCtrl.text.isEmpty || _newPassCtrl.text.length < 8) {
      showAppSnack(
        context,
        'Provide current password and an 8+ char new password.',
        isError: true,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final deps = AppScope.of(context);
      final msg = await deps.authRepository.changePassword(
        currentPassword: _currPassCtrl.text,
        newPassword: _newPassCtrl.text,
      );
      if (mounted) {
        showAppSnack(context, msg);
        await deps.session.logout();
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return VoltScaffold(
      appBar: const VoltAppBar(title: 'Password & Security'),
      bottomBar: StickyActionBar(
        child: PrimaryButton(
          label: 'Change Password',
          fullWidth: true,
          size: ButtonSize.large,
          loading: _saving,
          onPressed: _submit,
        ),
      ),
      body: VoltScrollBody(
        children: [
          VoltCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VoltPasswordField(
                  controller: _currPassCtrl,
                  labelText: 'Current password',
                ),
                const SizedBox(height: 12),
                VoltPasswordField(
                  controller: _newPassCtrl,
                  labelText: 'New password',
                  helperText: 'Changing password signs out active sessions',
                  onChanged: (v) => setState(() => _newPassValue = v),
                ),
                if (_newPassValue.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  PasswordRulesChecklist(password: _newPassValue),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClubProfilePage extends StatefulWidget {
  const _ClubProfilePage();

  @override
  State<_ClubProfilePage> createState() => _ClubProfilePageState();
}

class _ClubProfilePageState extends State<_ClubProfilePage> {
  final _nameCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  GymModel? _gym;
  DashboardStats? _stats;
  String _currency = 'USD';
  bool _isActive = true;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addrCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = AppScope.of(context).adminRepository;
    try {
      final res = await Future.wait([
        repo.getMyGym(),
        repo.getDashboardStats(),
      ]);
      if (!mounted) return;
      final gym = res[0] as GymModel?;
      final stats = res[1] as DashboardStats?;
      if (gym != null) {
        _gym = gym;
        _stats = stats;
        _nameCtrl.text = gym.name;
        _addrCtrl.text = gym.address;
        _phoneCtrl.text = gym.contactNumber;
        _currency = gym.currency;
        _isActive = gym.isActive;
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().length < 2) {
      showAppSnack(context, 'Enter a valid club name.', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final updated = await AppScope.of(context).adminRepository.updateGym(
            _gym!.id,
            name: _nameCtrl.text.trim(),
            address: _addrCtrl.text.trim(),
            contactNumber: _phoneCtrl.text.trim(),
            currency: _currency,
            isActive: _isActive,
          );
      if (mounted) {
        setState(() => _gym = updated);
        showAppSnack(context, 'Club profile saved.');
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;

    if (_loading) {
      return const VoltScaffold(
        appBar: VoltAppBar(title: 'Club Profile'),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final occupied = _stats?.occupiedLockers ?? 0;
    final total = (_stats?.occupiedLockers ?? 0) + (_stats?.availableLockers ?? 0);
    final lockerRatio = total > 0 ? (occupied / total).clamp(0.0, 1.0) : 0.0;

    return VoltScaffold(
      appBar: const VoltAppBar(title: 'Club Profile'),
      bottomBar: StickyActionBar(
        child: PrimaryButton(
          label: 'Save Changes',
          fullWidth: true,
          size: ButtonSize.large,
          loading: _saving,
          onPressed: _save,
        ),
      ),
      body: VoltScrollBody(
        onRefresh: _load,
        children: [
          if (_gym != null)
            IdentityCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MonogramAvatar(label: _gym!.name, size: 40, onIdentity: true),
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
                                Text(
                                  _gym!.name,
                                  style: VoltTypography.h2(c, color: c.onIdentityCard)
                                      .copyWith(fontSize: 16),
                                ),
                                StatusBadge(
                                  label: _gym!.isActive ? 'Operational' : 'Paused',
                                  tone: _gym!.isActive ? BadgeTone.volt : BadgeTone.warning,
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _gym!.address,
                              style: VoltTypography.caption(c, color: c.onIdentityMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      MetaPill(
                        icon: Icons.payments_outlined,
                        label: 'Currency: ',
                        onDark: true,
                      ),
                      if (_gym!.contactNumber.isNotEmpty)
                        MetaPill(
                          icon: Icons.phone_outlined,
                          label: _gym!.contactNumber,
                          onDark: true,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Locker Occupancy ( / )',
                    style: VoltTypography.caption(c, color: c.onIdentityMuted),
                  ),
                  const SizedBox(height: 4),
                  VoltProgressBar(
                    value: lockerRatio,
                    fillColor: c.accent,
                    semanticsLabel: 'Locker Occupancy',
                  ),
                ],
              ),
            ),
          const SizedBox(height: VoltSpacing.gap),
          VoltCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text('Edit Facility Profile', style: VoltTypography.h2(c)),
                ),
                const SizedBox(height: 14),
                VoltTextField(controller: _nameCtrl, label: 'Gym Name'),
                const SizedBox(height: 12),
                VoltTextField(controller: _addrCtrl, label: 'Address'),
                const SizedBox(height: 12),
                VoltTextField(
                  controller: _phoneCtrl,
                  label: 'Contact Phone',
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 12),
                InkWell(
                  borderRadius: BorderRadius.circular(VoltRadius.md),
                  onTap: () async {
                    final picked = await showCurrencyPickerSheet(
                      context,
                      currentCurrency: _currency,
                    );
                    if (picked != null) setState(() => _currency = picked);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Operating Currency',
                      suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
                    ),
                    child: Text(_currency, style: VoltTypography.bodyStrong(c)),
                  ),
                ),
                const SizedBox(height: 8),
                Material(
                  color: Colors.transparent,
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Club Operational'),
                    value: _isActive,
                    onChanged: (v) => setState(() => _isActive = v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: VoltSpacing.lg),
        ],
      ),
    );
  }
}
