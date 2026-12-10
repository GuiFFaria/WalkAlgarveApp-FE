import 'package:flutter/material.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

/// The bordered square button used in screen headers and over photos.
class SquareIconButtonWidget extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const SquareIconButtonWidget({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return IconButton(
      icon: Icon(icon),
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        fixedSize: const Size(44, 44),
        shape: AppTheme.corners(
          14,
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
    );
  }
}
