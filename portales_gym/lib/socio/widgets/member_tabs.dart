import 'package:flutter/material.dart';

/// Pestañas en forma de píldora: la activa en amarillo, el resto en tarjeta.
/// Con letra grande se desplazan en horizontal en vez de cortarse.
class MemberTabs extends StatelessWidget {
  const MemberTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, label) in labels.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Semantics(
              selected: i == selected,
              button: true,
              child: Material(
                color: i == selected ? colors.primary : colors.surface,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: i == selected
                        ? colors.primary
                        : colors.outlineVariant,
                  ),
                ),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => onSelected(i),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      child: Text(
                        label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: i == selected
                              ? colors.onPrimary
                              : colors.onSurface,
                          fontWeight: i == selected
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
