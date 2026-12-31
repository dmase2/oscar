import 'package:flutter/material.dart';

/// A [ChoiceChip] with readable label colours in both themes. The light chip
/// theme sets no label colour, which left plain chips almost invisible.
class OptionChip extends StatelessWidget {
  final String label;
  final bool selected;

  /// Called when the chip is tapped. Null disables the chip.
  final VoidCallback? onSelected;

  const OptionChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected == null ? null : (_) => onSelected!(),
      selectedColor: colors.primary,
      checkmarkColor: colors.onPrimary,
      labelStyle: theme.textTheme.labelLarge?.copyWith(
        color: selected ? colors.onPrimary : colors.onSurface,
      ),
    );
  }
}
