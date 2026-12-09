import 'package:flutter/material.dart';

/// The outlined pill of the condition screens, teal once chosen.
class ConditionChoiceChip extends StatelessWidget {
  const ConditionChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: selected ? colors.onPrimaryContainer : colors.onSurface,
        ),
      ),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      backgroundColor: colors.surface,
      selectedColor: colors.primaryContainer,
      disabledColor: selected ? colors.primaryContainer : colors.surface,
      side: BorderSide(
        color: selected ? colors.primary : colors.outlineVariant,
      ),
    );
  }
}
