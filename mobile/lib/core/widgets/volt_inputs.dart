import 'package:material_ui/material_ui.dart';

import '../theme/volt_colors.dart';
import '../theme/volt_spacing.dart';
import '../theme/volt_typography.dart';
import 'volt_controls.dart';

class VoltTextField extends StatelessWidget {
  const VoltTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.helper,
    this.prefixIcon,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.autocorrect = true,
    this.maxLines = 1,
    this.validator,
    this.onFieldSubmitted,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? helper;
  final IconData? prefixIcon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final bool autocorrect;
  final int maxLines;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onFieldSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      autocorrect: autocorrect,
      maxLines: maxLines,
      validator: validator,
      onFieldSubmitted: onFieldSubmitted,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        prefixIcon: prefixIcon != null ? Icon(prefixIcon) : null,
      ),
    );
  }
}

class VoltPasswordField extends StatefulWidget {
  const VoltPasswordField({
    super.key,
    required this.controller,
    this.labelText = 'Password',
    this.helperText,
    this.prefixIcon = Icons.lock_outline_rounded,
    this.validator,
    this.textInputAction,
    this.autofillHints,
    this.onFieldSubmitted,
    this.onChanged,
  });

  final TextEditingController controller;
  final String labelText;
  final String? helperText;
  final IconData? prefixIcon;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onFieldSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  State<VoltPasswordField> createState() => _VoltPasswordFieldState();
}

class _VoltPasswordFieldState extends State<VoltPasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscure,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      onFieldSubmitted: widget.onFieldSubmitted,
      onChanged: widget.onChanged,
      validator: widget.validator,
      decoration: InputDecoration(
        labelText: widget.labelText,
        helperText: widget.helperText,
        prefixIcon: widget.prefixIcon != null ? Icon(widget.prefixIcon) : null,
        suffixIcon: IconButton(
          tooltip: _obscure
              ? 'Show ${widget.labelText.toLowerCase()}'
              : 'Hide ${widget.labelText.toLowerCase()}',
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: Icon(
            _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          ),
        ),
      ),
    );
  }
}

/// Live password requirements checklist (8+ chars, upper, lower, digit).
class PasswordRulesChecklist extends StatelessWidget {
  const PasswordRulesChecklist({super.key, required this.password});
  final String password;

  @override
  Widget build(BuildContext context) {
    final c = context.volt;
    final rules = [
      (password.length >= 8, 'At least 8 characters'),
      (RegExp(r'[A-Z]').hasMatch(password), 'One uppercase letter'),
      (RegExp(r'[a-z]').hasMatch(password), 'One lowercase letter'),
      (RegExp(r'[0-9]').hasMatch(password), 'One number'),
    ];
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: rules.map((r) {
        final met = r.$1;
        final color = met ? c.successFg : c.textMuted;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              met ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              size: 15,
              color: color,
            ),
            const SizedBox(width: 5),
            Text(
              r.$2,
              style: VoltTypography.caption(c, color: color).copyWith(
                fontWeight: met ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        );
      }).toList(),
    );
  }
}

/// Reusable bottom sheet shell with drag handle, title, scrollable content, and sticky footer action row.
Future<T?> showVoltBottomSheet<T>({
  required BuildContext context,
  required String title,
  String? subtitle,
  required WidgetBuilder bodyBuilder,
  String? primaryLabel,
  VoidCallback? onPrimary,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.9,
    ),
    builder: (ctx) {
      final c = ctx.volt;
      return Padding(
        padding: EdgeInsets.fromLTRB(
          VoltSpacing.screen,
          0,
          VoltSpacing.screen,
          VoltSpacing.screen + MediaQuery.viewInsetsOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: VoltTypography.h2(c)),
                      if (subtitle != null && subtitle.isNotEmpty)
                        Text(subtitle, style: VoltTypography.caption(c)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: bodyBuilder(ctx),
              ),
            ),
            if (primaryLabel != null && onPrimary != null) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      label: 'Cancel',
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: PrimaryButton(
                      label: primaryLabel,
                      size: ButtonSize.medium,
                      onPressed: onPrimary,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    },
  );
}
