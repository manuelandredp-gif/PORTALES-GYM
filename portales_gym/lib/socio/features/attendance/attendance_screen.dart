import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/attendance_history.dart';
import '../../../design_system/design_system.dart';
import '../achievements/achievements_screen.dart' show AppBarBadge;
import 'attendance_controller.dart';
import 'attendance_calendar.dart';
import 'attendance_streak_panel.dart';

class AttendanceScreen extends ConsumerWidget {
  const AttendanceScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: const Text('Mi constancia'),
      actions: const [AppBarBadge(icon: Icons.local_fire_department_rounded)],
      leading: BackButton(
        onPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/inicio');
          }
        },
      ),
    ),
    body: ref
        .watch(attendanceControllerProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => MobilePage(
            children: [
              MobileEmptyState(
                icon: Icons.calendar_month_outlined,
                title: 'Tus visitas merecen su espacio',
                detail: error is Failure
                    ? error.mensaje
                    : 'No se pudo cargar tu asistencia.',
                action: FilledButton.icon(
                  onPressed: () => ref.invalidate(attendanceControllerProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Volver a intentar'),
                ),
              ),
            ],
          ),
          data: (data) => AttendanceContent(
            data: data,
            previous: () =>
                ref.read(attendanceControllerProvider.notifier).moveMonth(-1),
            next: () =>
                ref.read(attendanceControllerProvider.notifier).moveMonth(1),
            select: (date) =>
                ref.read(attendanceControllerProvider.notifier).selectDay(date),
            refresh: () => ref.invalidate(attendanceControllerProvider),
          ),
        ),
  );
}

class AttendanceContent extends StatelessWidget {
  const AttendanceContent({
    super.key,
    required this.data,
    required this.previous,
    required this.next,
    required this.select,
    required this.refresh,
  });
  final AttendanceViewState data;
  final VoidCallback previous, next, refresh;
  final ValueChanged<DateTime> select;
  @override
  Widget build(BuildContext context) => MobilePage(
    children: [
      const GymHero(
        title: 'Tu constancia deja huella.',
        accent: 'deja huella.',
        eyebrow: 'CADA VISITA CUENTA',
        compact: true,
        description: 'Un espacio para reconocer cada vez que elegiste venir.',
      ),
      AttendanceStreakPanel(data: data),
      const SizedBox(height: 20),
      AttendanceStats(data: data),
      const SizedBox(height: 24),
      AttendanceCalendar(
        data: data,
        previous: previous,
        next: next,
        select: select,
      ),
      const SizedBox(height: 16),
      MobileFeaturePanel(
        child: Row(
          children: [
            Icon(
              data.history.days.contains(data.selected)
                  ? Icons.check_circle_outline
                  : Icons.favorite_border,
              size: 30,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.selectedLabel,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(data.selectedMessage),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: () => context.push('/escanear'),
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Registrar mi entrada'),
      ),
      TextButton.icon(
        onPressed: refresh,
        icon: const Icon(Icons.refresh),
        label: const Text('Actualizar mis visitas'),
      ),
      const SizedBox(height: 8),
      const AchievementsLink(),
      const SizedBox(height: 16),
    ],
  );
}

class AchievementsLink extends StatelessWidget {
  const AchievementsLink({super.key});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/logros'),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 8, 14),
          child: Row(
            children: [
              Icon(
                Icons.emoji_events,
                size: 28,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ver mis logros',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'La racha cuenta días consecutivos con entrada '
                      'registrada. Descansar también forma parte del '
                      'camino: vuelve a tu ritmo.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
