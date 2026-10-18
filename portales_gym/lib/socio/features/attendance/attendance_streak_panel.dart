import 'package:flutter/material.dart';

import '../../../core/models/attendance_history.dart';
import '../../../design_system/design_system.dart';

class AttendanceStreakPanel extends StatelessWidget {
  const AttendanceStreakPanel({super.key, required this.data});
  final AttendanceViewState data;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(
          MobileStyle.of(context).featureRadius,
        ),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: .65),
        ),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            theme.colorScheme.primary.withValues(alpha: .18),
            theme.colorScheme.surface.withValues(alpha: .97),
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  size: 36,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'RACHA ACTUAL',
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.8,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 14,
              children: [
                Text(
                  '${data.streak}',
                  style: theme.textTheme.displayLarge?.copyWith(
                    fontSize: 76,
                    color: theme.colorScheme.primary,
                  ),
                ),
                Text(
                  data.streak == 1 ? 'día seguido' : 'días seguidos',
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(data.message, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class AttendanceStats extends StatelessWidget {
  const AttendanceStats({super.key, required this.data});
  final AttendanceViewState data;
  @override
  Widget build(BuildContext context) {
    final cards = [
      AttendanceStat(
        value: data.weekVisits,
        label: 'Esta semana',
        icon: Icons.date_range,
      ),
      AttendanceStat(
        value: data.monthVisits,
        label: 'Visitas del mes',
        icon: Icons.event_available,
      ),
      AttendanceStat(
        value: data.best,
        label: 'Mejor racha',
        icon: Icons.emoji_events_outlined,
      ),
    ];
    if (MediaQuery.textScalerOf(context).scale(16) > 24) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final card in cards)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: card),
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < cards.length; index++) ...[
            if (index > 0) const SizedBox(width: 8),
            Expanded(child: cards[index]),
          ],
        ],
      ),
    );
  }
}

class AttendanceStat extends StatelessWidget {
  const AttendanceStat({
    super.key,
    required this.value,
    required this.label,
    required this.icon,
  });
  final int value;
  final String label;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 8),
          Text('$value', style: Theme.of(context).textTheme.headlineMedium),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    ),
  );
}
