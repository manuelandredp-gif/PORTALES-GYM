import 'package:flutter/material.dart';

import '../../../core/models/attendance_history.dart';
import '../../../design_system/design_system.dart';

class AttendanceCalendar extends StatelessWidget {
  const AttendanceCalendar({
    super.key,
    required this.data,
    required this.previous,
    required this.next,
    required this.select,
  });
  final AttendanceViewState data;
  final VoidCallback previous, next;
  final ValueChanged<DateTime> select;
  @override
  Widget build(BuildContext context) => MobileFeaturePanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tus días en el gym',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                data.monthLabel,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Mes anterior',
              onPressed: data.canPrevious ? previous : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: 'Mes siguiente',
              onPressed: data.canNext ? next : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final day in const ['L', 'M', 'X', 'J', 'V', 'S', 'D'])
              Expanded(
                child: ExcludeSemantics(
                  child: Text(
                    day,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: data.cells.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisExtent: MediaQuery.textScalerOf(context).scale(16) > 24
                ? 64
                : 48,
            mainAxisSpacing: 4,
            crossAxisSpacing: 2,
          ),
          itemBuilder: (_, index) => data.cells[index] == null
              ? const SizedBox.shrink()
              : AttendanceCalendarDay(cell: data.cells[index]!, select: select),
        ),
        const SizedBox(height: 16),
        const Wrap(
          spacing: 14,
          runSpacing: 10,
          children: [
            AttendanceLegend(icon: Icons.check_circle, label: 'Asististe'),
            AttendanceLegend(icon: Icons.radio_button_unchecked, label: 'Hoy'),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Entradas desde ${attendanceDateLabel(data.history.firstDay)}.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}

class AttendanceCalendarDay extends StatelessWidget {
  const AttendanceCalendarDay({
    super.key,
    required this.cell,
    required this.select,
  });
  final AttendanceDayCell cell;
  final ValueChanged<DateTime> select;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: cell.label,
      selected: cell.selected,
      button: !cell.future,
      excludeSemantics: true,
      enabled: !cell.future,
      onTap: cell.future ? null : () => select(cell.date),
      child: TextButton(
        onPressed: cell.future ? null : () => select(cell.date),
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
          foregroundColor: cell.visited ? colors.onPrimary : colors.onSurface,
          backgroundColor: cell.visited
              ? colors.primary
              : cell.selected
              ? colors.surfaceContainerHighest
              : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: cell.today || cell.selected
                  ? colors.primary
                  : colors.outlineVariant.withValues(alpha: .30),
            ),
          ),
        ),
        child: Text(
          '${cell.date.day}',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: cell.future
                ? colors.onSurfaceVariant.withValues(alpha: .5)
                : cell.visited
                ? colors.onPrimary
                : colors.onSurface,
          ),
        ),
      ),
    );
  }
}

class AttendanceLegend extends StatelessWidget {
  const AttendanceLegend({super.key, required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
