import 'package:flutter/material.dart';

/// A form field with its label above it, as the sign-in screens draw it.
class AuthTextFieldWidget extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool obscure;
  final List<String> autofillHints;
  final String? errorText;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  const AuthTextFieldWidget({
    super.key,
    required this.controller,
    required this.label,
    required this.autofillHints,
    this.obscure = false,
    this.errorText,
    this.keyboardType,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscure,
          autofillHints: autofillHints,
          keyboardType: keyboardType,
          onChanged: onChanged,
          decoration: InputDecoration(
            error: errorText == null ? null : _ErrorLine(errorText!),
          ),
        ),
      ],
    );
  }
}

class _ErrorLine extends StatelessWidget {
  final String message;

  const _ErrorLine(this.message);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.error;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(Icons.error_outline, size: 14, color: color),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            message,
            style: theme.textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
