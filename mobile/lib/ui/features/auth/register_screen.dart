import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/common_models.dart';

class AdminRegisterScreen extends StatefulWidget {
  const AdminRegisterScreen({super.key});

  @override
  State<AdminRegisterScreen> createState() => _AdminRegisterScreenState();
}

class _AdminRegisterScreenState extends State<AdminRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _submitting = false;
  String? _error;
  String _passwordValue = '';

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  String? _validatePassword(String? value) {
    if (value == null || value.length < 8) return 'At least 8 characters required';
    if (!RegExp(r'[A-Z]').hasMatch(value)) return 'Include at least 1 uppercase letter';
    if (!RegExp(r'[a-z]').hasMatch(value)) return 'Include at least 1 lowercase letter';
    if (!RegExp(r'[0-9]').hasMatch(value)) return 'Include at least 1 number';
    return null;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await AppScope.of(context).session.registerGymAdmin(
            username: _usernameCtrl.text,
            email: _emailCtrl.text,
            password: _passwordCtrl.text,
            firstName: _firstNameCtrl.text,
            lastName: _lastNameCtrl.text,
            phone: _phoneCtrl.text,
          );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return VoltScaffold(
      appBar: const VoltAppBar(title: 'Register Gym Admin'),
      bottomBar: StickyActionBar(
        child: PrimaryButton(
          label: 'Create Account & Continue',
          fullWidth: true,
          size: ButtonSize.large,
          loading: _submitting,
          onPressed: _submit,
        ),
      ),
      body: VoltScrollBody(
        children: [
          const VoltProgressBar(value: 0.5, semanticsLabel: 'Step 1 of 2'),
          const SizedBox(height: 10),
          const Align(
            alignment: Alignment.centerLeft,
            child: StatusBadge(label: 'Step 1 of 2 · Owner Account', tone: BadgeTone.volt),
          ),
          const SizedBox(height: 12),
          IdentityCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Create your owner account',
                  style: VoltTypography.h1(c, color: c.onIdentityCard).copyWith(fontSize: 22),
                ),
                const SizedBox(height: 4),
                Text(
                  'Next, you will configure your gym name, currency, and contact details.',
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
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VoltCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text('Owner Details', style: VoltTypography.h2(c)),
                      ),
                      const SizedBox(height: 12),
                      AdaptiveTwoColumnGrid(
                        children: [
                          VoltTextField(
                            controller: _firstNameCtrl,
                            label: 'First name',
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.givenName],
                            validator: (v) =>
                                (v == null || v.trim().isEmpty) ? 'Required' : null,
                          ),
                          VoltTextField(
                            controller: _lastNameCtrl,
                            label: 'Last name',
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.familyName],
                            validator: (v) =>
                                (v == null || v.trim().isEmpty) ? 'Required' : null,
                          ),
                        ],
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
                        child: Text('Credentials & Contact', style: VoltTypography.h2(c)),
                      ),
                      const SizedBox(height: 12),
                      VoltTextField(
                        controller: _usernameCtrl,
                        label: 'Username',
                        prefixIcon: Icons.alternate_email_rounded,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        autofillHints: const [AutofillHints.newUsername],
                        validator: (v) {
                          if (v == null || v.trim().length < 3) return 'Min 3 characters';
                          if (!RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(v.trim())) {
                            return 'Letters, numbers, _, ., - only';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      VoltTextField(
                        controller: _emailCtrl,
                        label: 'Email address',
                        prefixIcon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        validator: (v) =>
                            (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                      ),
                      const SizedBox(height: 12),
                      VoltTextField(
                        controller: _phoneCtrl,
                        label: 'Phone (optional)',
                        prefixIcon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.telephoneNumber],
                      ),
                      const SizedBox(height: 12),
                      VoltPasswordField(
                        controller: _passwordCtrl,
                        labelText: 'Password',
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.newPassword],
                        onChanged: (v) => setState(() => _passwordValue = v),
                        validator: _validatePassword,
                      ),
                      const SizedBox(height: 10),
                      PasswordRulesChecklist(password: _passwordValue),
                    ],
                  ),
                ),
                const SizedBox(height: VoltSpacing.md),
                Center(
                  child: TextAction(
                    label: 'Already have an account? Sign in',
                    onPressed: () => context.pop(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
