import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/constants/currencies.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/common_models.dart';

class CreateGymScreen extends StatefulWidget {
  const CreateGymScreen({super.key});

  @override
  State<CreateGymScreen> createState() => _CreateGymScreenState();
}

class _CreateGymScreenState extends State<CreateGymScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  String _currency = 'USD';
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  String _currencyDisplay(String code) {
    for (final c in kWorldCurrencies) {
      if (c.code == code) return '${c.code} — ${c.name}';
    }
    return code;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final deps = AppScope.of(context);
    try {
      await deps.adminRepository.createGym(
        name: _nameCtrl.text,
        address: _addressCtrl.text,
        contactNumber: _phoneCtrl.text,
        currency: _currency,
      );
      await deps.session.refreshUser();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final deps = AppScope.of(context);
    return VoltScaffold(
      bottomBar: StickyActionBar(
        child: PrimaryButton(
          label: 'Launch My Gym',
          fullWidth: true,
          size: ButtonSize.large,
          loading: _submitting,
          onPressed: _submit,
        ),
      ),
      appBar: VoltAppBar(
        title: 'Set Up Your Gym',
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              final ok = await showConfirmDialog(
                context,
                title: 'Sign out?',
                message: 'You can finish setting up your gym after signing back in.',
                confirmLabel: 'Sign Out',
                destructive: true,
              );
              if (ok && mounted) await deps.session.logout();
            },
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: VoltScrollBody(
        children: [
          const VoltProgressBar(value: 1.0, semanticsLabel: 'Step 2 of 2'),
          const SizedBox(height: 10),
          const Align(
            alignment: Alignment.centerLeft,
            child: StatusBadge(label: 'Step 2 of 2 · Club Provisioning', tone: BadgeTone.volt),
          ),
          const SizedBox(height: 12),
          IdentityCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Create your fitness facility',
                  style: VoltTypography.h1(c, color: c.onIdentityCard).copyWith(fontSize: 22),
                ),
                const SizedBox(height: 4),
                Text(
                  'Your plans, members, trainers, store inventory, and reports will be scoped exclusively to this gym.',
                  style: VoltTypography.caption(c, color: c.onIdentityMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: VoltSpacing.gap),
          if (_error != null) ...[
            ErrorBanner(message: _error!),
            const SizedBox(height: VoltSpacing.gap),
          ],
          VoltCard(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text('Facility Profile', style: VoltTypography.h2(c)),
                  ),
                  const SizedBox(height: 14),
                  VoltTextField(
                    controller: _nameCtrl,
                    label: 'Gym Name',
                    hint: 'Iron Peak Fitness',
                    prefixIcon: Icons.fitness_center_outlined,
                    textInputAction: TextInputAction.next,
                    validator: (v) =>
                        (v == null || v.trim().length < 2) ? 'Min 2 characters' : null,
                  ),
                  const SizedBox(height: 12),
                  VoltTextField(
                    controller: _addressCtrl,
                    label: 'Address',
                    hint: '420 Summit Ave, Downtown',
                    prefixIcon: Icons.location_on_outlined,
                    textInputAction: TextInputAction.next,
                    maxLines: 2,
                    validator: (v) =>
                        (v == null || v.trim().length < 3) ? 'Enter full address' : null,
                  ),
                  const SizedBox(height: 12),
                  VoltTextField(
                    controller: _phoneCtrl,
                    label: 'Contact Number',
                    hint: '+1-555-0142',
                    helper: 'International or local format (e.g. +1-555-0142)',
                    prefixIcon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    validator: (v) =>
                        (v == null || v.trim().length < 5) ? 'Enter phone number' : null,
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(VoltRadius.md),
                    onTap: () async {
                      final picked = await showCurrencyPickerSheet(
                        context,
                        currentCurrency: _currency,
                      );
                      if (picked != null && mounted) {
                        setState(() => _currency = picked);
                      }
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Operating Currency (ISO 4217)',
                        helperText: 'Can be changed later in Club profile',
                        prefixIcon: Icon(Icons.payments_outlined),
                        suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
                      ),
                      child: Text(
                        _currencyDisplay(_currency),
                        style: VoltTypography.bodyStrong(c),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
