import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/common_models.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();

  bool _hasToken = false;
  bool _busy = false;
  String? _statusMsg;
  String? _errorMsg;
  String _newPass = '';

  @override
  void dispose() {
    _emailCtrl.dispose();
    _tokenCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendRequest() async {
    final input = _emailCtrl.text.trim();
    if (input.isEmpty || input.length < 3) {
      setState(() => _errorMsg = 'Enter your account email or username.');
      return;
    }
    setState(() {
      _busy = true;
      _errorMsg = null;
      _statusMsg = null;
    });
    try {
      final res = await AppScope.of(context).authRepository.forgotPassword(input);
      if (mounted) {
        setState(() {
          _hasToken = true;
          _statusMsg = res.message.isNotEmpty
              ? res.message
              : '5-digit reset code sent. Enter the code received in your email below.';
          if (kDebugMode && res.resetToken != null && res.resetToken!.isNotEmpty) {
            _tokenCtrl.text = res.resetToken!;
          }
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorMsg = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetWithToken() async {
    if (_tokenCtrl.text.trim().isEmpty || _newPassCtrl.text.length < 8) {
      setState(() => _errorMsg = 'Enter the 5-digit reset code and an 8+ character strong password.');
      return;
    }
    setState(() {
      _busy = true;
      _errorMsg = null;
      _statusMsg = null;
    });
    try {
      final msg = await AppScope.of(context).authRepository.resetPassword(
            token: _tokenCtrl.text,
            newPassword: _newPassCtrl.text,
            email: _emailCtrl.text,
          );
      if (mounted) {
        showAppSnack(context, msg);
        context.pop();
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorMsg = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return VoltScaffold(
      appBar: const VoltAppBar(title: 'Reset Password'),
      body: VoltScrollBody(
        children: [
          IdentityCard(
            child: Row(
              children: [
                const MonogramAvatar(
                  label: 'R',
                  icon: Icons.lock_reset_rounded,
                  onIdentity: true,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Account Recovery',
                        style: VoltTypography.h2(c, color: c.onIdentityCard),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Request a one-time reset token via email and set a new password.',
                        style: VoltTypography.caption(c, color: c.onIdentityMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: VoltSpacing.gap),
          if (_errorMsg != null) ...[
            StatusBanner(message: _errorMsg!, tone: BannerTone.error),
            const SizedBox(height: VoltSpacing.md),
          ],
          if (_statusMsg != null) ...[
            StatusBanner(message: _statusMsg!, tone: BannerTone.success),
            const SizedBox(height: VoltSpacing.md),
          ],
          VoltCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text('Request Reset Token', style: VoltTypography.h2(c)),
                ),
                const SizedBox(height: 12),
                VoltTextField(
                  controller: _emailCtrl,
                  label: 'Account Email or Username',
                  prefixIcon: Icons.person_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email, AutofillHints.username],
                ),
                DebugOnly(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _DemoChip(label: 'alex@example.com', onTap: () => _emailCtrl.text = 'alex@example.com'),
                        _DemoChip(label: 'admin.ironpeak@gymgrid.example.com', onTap: () => _emailCtrl.text = 'admin.ironpeak@gymgrid.example.com'),
                        _DemoChip(label: 'coach.marcus@gymgrid.example.com', onTap: () => _emailCtrl.text = 'coach.marcus@gymgrid.example.com'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                PrimaryButton(
                  label: 'Send Reset Code',
                  fullWidth: true,
                  loading: _busy,
                  onPressed: _sendRequest,
                ),
                const SizedBox(height: 6),
                Center(
                  child: TextAction(
                    label: _hasToken ? 'Hide code form' : 'Already have a 5-digit code?',
                    onPressed: () => setState(() => _hasToken = !_hasToken),
                  ),
                ),
                AnimatedSize(
                  duration: disableAnim ? Duration.zero : const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  child: _hasToken
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Divider(height: 24),
                            VoltTextField(
                              controller: _tokenCtrl,
                              label: '5-Digit Reset Code',
                              hint: 'e.g. 48291',
                              keyboardType: TextInputType.number,
                              prefixIcon: Icons.pin_outlined,
                            ),
                            const SizedBox(height: 12),
                            VoltPasswordField(
                              controller: _newPassCtrl,
                              labelText: 'New Password',
                              onChanged: (v) => setState(() => _newPass = v),
                            ),
                            const SizedBox(height: 10),
                            PasswordRulesChecklist(password: _newPass),
                            const SizedBox(height: 16),
                            PrimaryButton(
                              label: 'Confirm New Password',
                              fullWidth: true,
                              loading: _busy,
                              onPressed: _resetWithToken,
                            ),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoChip extends StatelessWidget {
  const _DemoChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: c.track,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: c.border),
        ),
        child: Text(
          label,
          style: VoltTypography.caption(c, color: c.textMuted),
        ),
      ),
    );
  }
}
