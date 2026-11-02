import 'weight_history_panel.dart';
import '../progress/measurements_panel.dart';
import '../progress/progress_photos_panel.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import 'training_providers.dart';
import '../../../design_system/design_system.dart';
import '../../features/attendance/attendance_controller.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attendance = ref.watch(attendanceControllerProvider);
    final streak = attendance.value?.streak ?? 0;
    final monthVisits = attendance.value?.monthVisits ?? 0;
    final totalVisits = attendance.value?.history.days.length ?? 0;

    return MobilePage(
      children: [
        const MobileHeading(
          title: 'Tu progreso',
          description:
              'Todo lo que has logrado, en un solo lugar.',
        ),

        // -- Stats summary row --
        Row(
          children: [
            _StatCard(
              icon: Icons.local_fire_department_rounded,
              value: '$streak',
              label: 'Racha',
              color: streak > 0
                  ? const Color(0xFFFF9F0A)
                  : null,
            ),
            const SizedBox(width: 10),
            _StatCard(
              icon: Icons.calendar_month,
              value: '$monthVisits',
              label: 'Este mes',
              color: monthVisits > 0
                  ? const Color(0xFF34C759)
                  : null,
            ),
            const SizedBox(width: 10),
            _StatCard(
              icon: Icons.check_circle_outline,
              value: '$totalVisits',
              label: 'Total',
              color: totalVisits > 0
                  ? const Color(0xFF007AFF)
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 20),

        // -- Weight history --
        const WeightHistoryPanel(),
        const SizedBox(height: 20),
        const MeasurementsPanel(),
        const SizedBox(height: 20),
        const ProgressPhotosPanel(),
        const SizedBox(height: 20),

        // -- Quick links --
        MobileActionRow(
          icon: Icons.local_fire_department_outlined,
          title: 'Mi constancia',
          detail: 'Calendario, rachas y metas de asistencia.',
          onTap: () => context.push('/asistencia'),
        ),
        MobileActionRow(
          icon: Icons.emoji_events_outlined,
          title: 'Mis logros',
          detail: 'Desbloquea logros entrenando con constancia.',
          onTap: () => context.go('/logros'),
        ),
        MobileActionRow(
          icon: Icons.leaderboard_outlined,
          title: 'Mis récords',
          detail: 'Tus mejores marcas en cada ejercicio.',
          onTap: () => context.push('/records'),
        ),
        const SizedBox(height: 20),

        // -- Workout history --
        Text(
          'Sesiones recientes',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        ref
            .watch(workoutHistoryProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => FilledButton(
                onPressed: () => ref.invalidate(workoutHistoryProvider),
                child: const Text('Reintentar'),
              ),
              data: (rows) => Column(
                children: [
                  if (rows.isEmpty)
                    const MobileEmptyState(
                      icon: Icons.insights,
                      title: 'Tu historia empieza con una sesión',
                      detail:
                          'Registra tus series desde tu rutina. Al sincronizar, aparecerán aquí.',
                    ),
                  for (final row in rows.take(10))
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              Theme.of(context).colorScheme.primaryContainer,
                          child: Icon(
                            Icons.fitness_center,
                            color: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          DateFormat('dd/MM/yyyy HH:mm').format(
                            DateTime.parse(row['started_at']).toLocal(),
                          ),
                        ),
                        subtitle: Text(
                          row['finished_at'] == null
                              ? 'En curso'
                              : 'Completada',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ),
                ],
              ),
            ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    this.color,
  });
  final IconData icon;
  final String value, label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.onSurfaceVariant;
    return Expanded(
      child: MobileFeaturePanel(
        child: Column(
          children: [
            Icon(icon, color: c, size: 24),
            const SizedBox(height: 6),
            Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: c,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(label, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
