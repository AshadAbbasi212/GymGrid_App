import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_state.dart';
import '../../../core/theme/volt_colors.dart';
import '../../../core/theme/volt_spacing.dart';
import '../../../core/theme/volt_typography.dart';
import '../../../core/widgets/volt_widgets.dart';
import '../../../data/models/common_models.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await AppScope.of(context).session.login(
            usernameOrEmail: _usernameCtrl.text,
            password: _passwordCtrl.text,
          );
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _editServerUrl() async {
    final deps = AppScope.of(context);
    final ctrl = TextEditingController(text: deps.session.apiBaseUrl);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Backend Server URL'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Use http://10.0.2.2:8000/api/v1 on Android emulator or your machine LAN IP on a physical phone.',
              style: VoltTypography.caption(ctx.volt),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'API Base URL',
                hintText: 'http://10.0.2.2:8000/api/v1',
              ),
            ),
          ],
        ),
        actions: [
          SecondaryButton(
            label: 'Cancel',
            size: ButtonSize.medium,
            onPressed: () => Navigator.pop(ctx),
          ),
          PrimaryButton(
            label: 'Save',
            size: ButtonSize.medium,
            onPressed: () => Navigator.pop(ctx, ctrl.text),
          ),
        ],
      ),
    );
    if (saved != null && mounted) {
      await deps.session.setApiBaseUrl(saved);
      if (mounted) {
        showAppSnack(context, 'API endpoint set to ${deps.session.apiBaseUrl}');
      }
    }
  }

  void _cycleThemeMode() {
    final session = AppScope.of(context).session;
    final next = switch (session.themeMode) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    session.setThemeMode(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final deps = AppScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return VoltScaffold(
      body: VoltScrollBody(
        children: [
          Row(
            children: [
              const GymGridLogo(size: 44, radius: 12),
              const SizedBox(width: 12),
              Expanded(
                child: Text('GymGrid', style: VoltTypography.h2(c).copyWith(fontSize: 20)),
              ),
              IconButton(
                tooltip: isDark ? 'Switch theme mode' : 'Switch theme mode',
                onPressed: _cycleThemeMode,
                icon: Icon(
                  switch (deps.session.themeMode) {
                    ThemeMode.system => Icons.brightness_auto_outlined,
                    ThemeMode.light => Icons.light_mode_outlined,
                    ThemeMode.dark => Icons.dark_mode_outlined,
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: VoltSpacing.gap),
          IdentityCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const GymGridLogo(size: 48, radius: 14),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              'Welcome back',
                              style: VoltTypography.h1(c, color: c.onIdentityCard),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Sign in as Gym Admin, Trainer, or Member.',
                            style: VoltTypography.caption(c, color: c.onIdentityMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    MetaPill(
                      label: 'Gym Admin',
                      icon: Icons.admin_panel_settings_outlined,
                      onDark: true,
                    ),
                    MetaPill(
                      label: 'Coach Portal',
                      icon: Icons.sports_outlined,
                      onDark: true,
                    ),
                    MetaPill(
                      label: 'Member Pass',
                      icon: Icons.qr_code_2_outlined,
                      onDark: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: VoltSpacing.gap),
          if (_errorMessage != null) ...[
            ErrorBanner(message: _errorMessage!),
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
                    child: Text('Account Credentials', style: VoltTypography.h2(c)),
                  ),
                  const SizedBox(height: 14),
                  VoltTextField(
                    controller: _usernameCtrl,
                    label: 'Username or Email',
                    prefixIcon: Icons.person_outline_rounded,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.username, AutofillHints.email],
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Enter username or email' : null,
                  ),
                  const SizedBox(height: 12),
                  VoltPasswordField(
                    controller: _passwordCtrl,
                    labelText: 'Password',
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    onFieldSubmitted: (_) => _submit(),
                    validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                  ),
                  // Temporarily disabled until a production sender email is configured.
                  // SizedBox(
                  //   height: 48,
                  //   child: Align(
                  //     alignment: Alignment.centerRight,
                  //     child: TextAction(
                  //       label: 'Forgot password?',
                  //       onPressed: () => context.push('/forgot-password'),
                  //     ),
                  //   ),
                  // ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 56,
                    child: PrimaryButton(
                      label: 'Sign In',
                      fullWidth: true,
                      size: ButtonSize.large,
                      loading: _isSubmitting,
                      onPressed: _submit,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: VoltSpacing.gap),
          VoltCard(
            backgroundColor: c.segmentTrack,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const MonogramAvatar(
                      label: 'C',
                      icon: Icons.fitness_center_rounded,
                      inverted: true,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Opening a new fitness club?', style: VoltTypography.title(c)),
                          const SizedBox(height: 4),
                          Text(
                            'Create a Gym Admin account to set up your gym and manage members and trainers. Members sign in with credentials issued by their gym.',
                            style: VoltTypography.caption(c),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SecondaryButton(
                  label: 'Create Gym Admin Account',
                  fullWidth: true,
                  size: ButtonSize.large,
                  onPressed: () => context.push('/register'),
                ),
              ],
            ),
          ),
          const SizedBox(height: VoltSpacing.gap),
          DebugOnly(
            child: Center(
              child: TextButton.icon(
                onPressed: _editServerUrl,
                icon: Icon(Icons.dns_outlined, size: 16, color: c.textMuted),
                label: Text(
                  'API: ${deps.session.apiBaseUrl}',
                  style: VoltTypography.caption(c),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
