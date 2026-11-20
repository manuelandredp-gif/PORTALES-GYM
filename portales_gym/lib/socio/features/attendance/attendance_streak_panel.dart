import 'package:flutter/material.dart';

import '../../../core/models/attendance_history.dart';
import '../../../design_system/design_system.dart';

const _trendUp = Color(0xFF34C759);
const _flameDeep = Color(0xFFFF7A00);

class AttendanceStreakPanel extends StatelessWidget {
  const AttendanceStreakPanel({super.key, required this.data});
  final AttendanceViewState data;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 24;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(
          MobileStyle.of(context).featureRadius,
        ),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: .75),
        ),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            theme.colorScheme.primary.withValues(alpha: .30),
            theme.colorScheme.surface.withValues(alpha: .97),
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 20, 16, 20),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        size: 28,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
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
                  const SizedBox(height: 6),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    children: [
                      Text(
                        '${data.streak}',
                        style: theme.textTheme.displayLarge?.copyWith(
                          fontSize: 60,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      Text(
                        data.streak == 1 ? 'día seguido' : 'días seguidos',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(data.message, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  Text(
                    data.nextGoalMessage,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            if (!largeText) ...[
              const SizedBox(width: 8),
              StreakFlame(streak: data.streak, goal: data.nextGoal),
            ],
          ],
        ),
      ),
    );
  }
}

class StreakFlame extends StatelessWidget {
  const StreakFlame({super.key, required this.streak, required this.goal});
  final int streak, goal;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Próxima meta: $goal días. Llevas $streak.',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 84,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: (streak / goal).clamp(0, 1).toDouble(),
              strokeWidth: 6,
              strokeCap: StrokeCap.round,
              color: _flameDeep,
              backgroundColor: colors.onSurface.withValues(alpha: .10),
            ),
            Center(
              child: ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFD60A), _flameDeep],
                ).createShader(bounds),
                child: const Icon(
                  Icons.local_fire_department_rounded,
                  size: 52,
                  color: Colors.white,
                ),
              ),
            ),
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
        trend: data.weekVisits > data.lastWeekVisits
            ? 'Más que la semana pasada'
            : null,
      ),
      AttendanceStat(
        value: data.monthVisits,
        label: 'Visitas del mes',
        icon: Icons.event_available,
        trend: data.monthVisits > data.previousMonthVisits
            ? 'Más que el mes anterior'
            : null,
      ),
      AttendanceStat(
        value: data.best,
        label: 'Mejor racha',
        icon: Icons.emoji_events,
        trend: data.isRecordStreak ? 'Estás en tu mejor racha' : null,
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
    this.trend,
  });
  final int value;
  final String label;
  final IconData icon;
  final String? trend;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 22, color: theme.colorScheme.primary),
                const Spacer(),
                if (trend != null)
                  Tooltip(
                    message: trend!,
                    child: const Icon(
                      Icons.arrow_upward_rounded,
                      size: 18,
                      color: _trendUp,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('$value', style: theme.textTheme.headlineMedium),
            Text(label, style: theme.textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}
