import 'package:flutter/material.dart';

/// The round button over the map that opens the compass.
class CompassButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback onPressed;

  const CompassButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return IconButton(
      icon: const Icon(Icons.explore_outlined, size: 28),
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        fixedSize: const Size(52, 52),
        elevation: 6,
        shadowColor: Colors.black,
        shape: CircleBorder(side: BorderSide(color: colors.outlineVariant)),
      ),
    );
  }
}
