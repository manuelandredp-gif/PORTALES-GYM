import 'package:flutter/material.dart';

/// Pestañas en forma de píldora. Con letra grande se desplazan en horizontal.
class MemberTabs extends StatelessWidget {
  const MemberTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.fillWidth = false,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;
  final bool fillWidth;

  @override
  Widget build(BuildContext context) {
    if (!fillWidth) return _scrollable(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fits =
            constraints.maxWidth >= 275 &&
            MediaQuery.textScalerOf(context).scale(12) <= 14;
        return fits
            ? Row(
                children: [
                  for (final (i, label) in labels.indexed) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(child: _tab(context, i, label, compact: true)),
                  ],
                ],
              )
            : _scrollable(context);
      },
    );
  }

  Widget _scrollable(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (i, label) in labels.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          _tab(context, i, label),
        ],
      ],
    ),
  );

  Widget _tab(
    BuildContext context,
    int i,
    String label, {
    bool compact = false,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final active = i == selected;
    return Semantics(
      selected: active,
      button: true,
      child: Material(
        color: active ? colors.primary : colors.surface,
        shape: StadiumBorder(
          side: BorderSide(
            color: active ? colors.primary : colors.outlineVariant,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => onSelected(i),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 4 : 18,
                vertical: 10,
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style:
                    (compact
                            ? theme.textTheme.labelSmall
                            : theme.textTheme.labelMedium)
                        ?.copyWith(
                          color: active ? colors.onPrimary : colors.onSurface,
                          fontWeight: active
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
