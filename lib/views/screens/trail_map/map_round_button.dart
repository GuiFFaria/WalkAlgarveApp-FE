import 'package:flutter/material.dart';

/// A round button over the map; shows the compass unless given another [icon].
class MapRoundButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback onPressed;
  final IconData icon;

  const MapRoundButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
    this.icon = Icons.explore_outlined,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return IconButton(
      icon: Icon(icon, size: 28),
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
