import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/models/attendance_history.dart';
import '../../../core/models/workout_summary.dart';
import '../../../design_system/design_system.dart';
import '../../widgets/member_feature_widgets.dart';
import '../attendance/attendance_controller.dart';
import '../nutrition/nutrition_extras.dart';
import '../progress/measurements_panel.dart';
import '../progress/progress_photos_panel.dart';
import '../progress/progress_overview_providers.dart';
import '../progress/weight_overview_panel.dart';
import 'training_providers.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  var _tab = 0;

  @override
  Widget build(BuildContext context) {
    final attendance = ref.watch(attendanceControllerProvider);
    final workouts = ref.watch(workoutSummaryProvider);
    final overview = _OverviewTab(
      attendance: attendance.value,
      summary: workouts.value,
      onRetryStats: workouts.hasError || attendance.hasError
          ? () {
              ref.invalidate(workoutSummaryProvider);
              ref.invalidate(attendanceControllerProvider);
            }
          : null,
      onRefresh: () {
        ref.invalidate(workoutSummaryProvider);
        ref.invalidate(attendanceControllerProvider);
        ref.invalidate(weightHistoryProvider);
        ref.invalidate(workoutHistoryProvider);
      },
    );
    return ColoredBox(
      color: const Color(0xFF080F13),
      child: MobilePage(
        children: [
          const MemberFeatureHero(
            leading: 'Tu ',
            accent: 'progreso',
            description: 'Todo lo que has logrado, en un solo lugar.',
            image: 'assets/images/home-routines.webp',
          ),
          const SizedBox(height: 14),
          _ProgressTabs(
            selected: _tab,
            onSelected: (value) => setState(() => _tab = value),
          ),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: KeyedSubtree(
              key: ValueKey(_tab),
              child: switch (_tab) {
                0 => overview,
                1 => const _WeightTab(),
                2 => const MeasurementsPanel(),
                _ => const ProgressPhotosPanel(),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressTabs extends StatelessWidget {
  const _ProgressTabs({required this.selected, required this.onSelected});
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Secciones de progreso',
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF111F26),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF344750)),
      ),
      child: Row(
        children: [
          for (final (index, label) in [
            'Resumen',
            'Peso',
            'Medidas',
            'Fotos',
          ].indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: selected == index,
                label: label,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onSelected(index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.all(3),
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 4,
                    ),
                    decoration: BoxDecoration(
                      color: selected == index ? memberGold : Colors.transparent,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: selected == index ? Colors.black : const Color(0xFFD1D9DD),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _WeightTab extends StatelessWidget {
  const _WeightTab();
  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Evolución de peso',
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
      ),
      SizedBox(height: 5),
      Text(
        'Consulta tu tendencia y registra cada cambio con fecha real.',
        style: TextStyle(color: Color(0xFFBEC8CE)),
      ),
      SizedBox(height: 12),
      WeightOverviewPanel(),
    ],
  );
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({
    required this.attendance,
    required this.summary,
    required this.onRetryStats,
    required this.onRefresh,
  });
  final AttendanceHistory? attendance;
  final WorkoutSummary? summary;
  final VoidCallback? onRetryStats;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ProgressStats(attendance: attendance, summary: summary),
      if (onRetryStats != null)
        TextButton.icon(
          onPressed: onRetryStats,
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar estadísticas'),
        ),
      if (summary?.fromCache == true)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Sesiones guardadas en este dispositivo. Actualiza al recuperar conexión.',
            style: TextStyle(fontSize: 12, color: Color(0xFFBEC8CE)),
          ),
        ),
      const SizedBox(height: 14),
      const WeightOverviewPanel(),
      const SizedBox(height: 14),
      MemberShortcutPair(
        first: MemberShortcut(
          icon: Icons.straighten,
          title: 'Registrar medidas',
          onTap: () => showMemberPanel(
            context,
            'Tus medidas',
            const MeasurementsPanel(),
          ),
        ),
        second: MemberShortcut(
          icon: Icons.camera_alt_outlined,
          title: 'Fotos privadas',
          onTap: () => showMemberPanel(
            context,
            'Fotos privadas',
            const ProgressPhotosPanel(),
          ),
        ),
      ),
      const SizedBox(height: 18),
      Row(
        children: [
          const Icon(Icons.calendar_month_outlined, color: memberGold),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Tu constancia',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: 'Ver calendario',
            onPressed: () => context.push('/asistencia'),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      attendance == null
          ? const LinearProgressIndicator()
          : AttendanceWeekStrip(history: attendance!),
      const SizedBox(height: 18),
      MemberShortcutPair(
        first: MemberShortcut(
          icon: Icons.emoji_events_outlined,
          title: 'Mis logros',
          detail: 'Desbloquea logros entrenando con constancia.',
          accent: true,
          onTap: () => context.go('/logros'),
        ),
        second: MemberShortcut(
          icon: Icons.signal_cellular_alt,
          title: 'Mis récords',
          detail: 'Tus mejores marcas en cada ejercicio.',
          onTap: () => context.push('/records'),
        ),
      ),
      const SizedBox(height: 16),
      MemberShortcut(
        icon: Icons.history,
        title: 'Sesiones recientes',
        detail: 'Consulta tus últimos entrenamientos registrados.',
        onTap: () => showMemberPanel(
          context,
          'Sesiones recientes',
          const WorkoutHistoryList(),
        ),
      ),
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton.icon(
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Actualizar progreso'),
        ),
      ),
    ],
  );
}

class ProgressStats extends StatelessWidget {
  const ProgressStats({
    super.key,
    required this.attendance,
    required this.summary,
  });
  final AttendanceHistory? attendance;
  final WorkoutSummary? summary;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, c) {
      final cards = [
        _StatCard(
          icon: Icons.local_fire_department_rounded,
          value: attendance?.currentStreak.toString() ?? '—',
          label: 'Racha',
          detail: 'días seguidos',
          accent: true,
        ),
        _StatCard(
          icon: Icons.calendar_month,
          value: summary?.thisMonth.toString() ?? '—',
          label: 'Entrenos',
          detail: 'este mes',
        ),
        _StatCard(
          icon: Icons.insights_rounded,
          value: attendance == null
              ? '—'
              : '${_weeklyConsistency(attendance!)}%',
          label: 'Constancia',
          detail: 'esta semana',
          green: true,
        ),
      ];
      return MediaQuery.textScalerOf(context).scale(12) > 18 || c.maxWidth < 270
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final card in cards)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: card,
                  ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: cards[i]),
                ],
              ],
            );
    },
  );
}

int _weeklyConsistency(AttendanceHistory history) {
  final elapsed = history.today.weekday.clamp(1, 7);
  return ((history.visitsThisWeek / elapsed) * 100).round();
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.detail,
    this.accent = false,
    this.green = false,
  });
  final IconData icon;
  final String value, label, detail;
  final bool accent, green;
  @override
  Widget build(BuildContext context) => MemberPanel(
    accent: accent,
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
    child: Column(
      children: [
        Icon(
          icon,
          color: accent
              ? memberGold
              : green
              ? memberGreen
              : Colors.white,
          size: 25,
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 3),
        Text(label, style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: (accent ? memberGold : const Color(0xFFBCD0DB)).withValues(
              alpha: .14,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: Color(0xFFCDD5DA)),
          ),
        ),
      ],
    ),
  );
}

class AttendanceWeekStrip extends StatelessWidget {
  const AttendanceWeekStrip({super.key, required this.history});
  final AttendanceHistory history;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, c) {
      final width = MediaQuery.textScalerOf(context).scale(12) > 18
          ? 70.0
          : (c.maxWidth - 36) / 7;
      final monday = history.today.subtract(
        Duration(days: history.today.weekday - 1),
      );
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              _AttendanceCell(
                date: monday.add(Duration(days: i)),
                history: history,
                width: width,
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _AttendanceCell extends StatelessWidget {
  const _AttendanceCell({
    required this.date,
    required this.history,
    required this.width,
  });
  final DateTime date;
  final AttendanceHistory history;
  final double width;
  @override
  Widget build(BuildContext context) {
    final visited = history.days.contains(date), today = date == history.today;
    return Semantics(
      label: AttendanceDayCell(
        date: date,
        visited: visited,
        today: today,
        selected: false,
        future: date.isAfter(history.today),
      ).label,
      excludeSemantics: true,
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: visited ? memberGold : const Color(0xFF16232B),
          border: Border.all(
            color: today ? memberGold : const Color(0xFF3C4B53),
          ),
        ),
        child: Column(
          children: [
            Text(
              const [
                'Lun',
                'Mar',
                'Mié',
                'Jue',
                'Vie',
                'Sáb',
                'Dom',
              ][date.weekday - 1],
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: visited ? Colors.black : const Color(0xFFBEC8CE),
              ),
            ),
            const SizedBox(height: 7),
            Icon(
              visited ? Icons.check : Icons.radio_button_unchecked,
              size: 21,
              color: visited ? Colors.black : const Color(0xFF8B9CA7),
            ),
          ],
        ),
      ),
    );
  }
}

class WorkoutHistoryList extends ConsumerWidget {
  const WorkoutHistoryList({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(workoutHistoryProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => TextButton(
          onPressed: () => ref.invalidate(workoutHistoryProvider),
          child: const Text('Reintentar sesiones'),
        ),
        data: (rows) => rows.isEmpty
            ? const MobileEmptyState(
                icon: Icons.fitness_center,
                title: 'Tu historia empieza con una sesión',
                detail: 'Registra tus series desde tu rutina. Al sincronizar, aparecerán aquí.',
              )
            : Column(
                children: [
                  _WorkoutHistorySummary(rows: rows),
                  const SizedBox(height: 12),
                  for (final row in rows)
                    ListTile(
                      leading: const Icon(
                        Icons.fitness_center,
                        color: memberGold,
                      ),
                      title: Text(_date(row['started_at'])),
                      subtitle: Text(
                        row['finished_at'] == null ? 'En curso' : _detail(row),
                      ),
                    ),
                ],
              ),
      );
  static String _date(Object? raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '');
    return date == null
        ? 'Fecha no disponible'
        : DateFormat('dd/MM/yyyy HH:mm').format(date.toLocal());
  }

  static String _detail(Map<String, dynamic> row) {
    final sets = row['sets'];
    if (sets is! List) return 'Completada';
    final effective = sets
        .whereType<Map>()
        .where((set) => set['set_kind'] != 'warmup')
        .length;
    return effective == 0
        ? 'Completada · sin series efectivas registradas'
        : 'Completada · $effective series efectivas';
  }
}

class _WorkoutHistorySummary extends StatelessWidget {
  const _WorkoutHistorySummary({required this.rows});
  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    var completed = 0, workSets = 0;
    var volume = 0.0;
    for (final row in rows) {
      if (row['finished_at'] == null) continue;
      completed++;
      final sets = row['sets'];
      if (sets is! List) continue;
      for (final raw in sets.whereType<Map>()) {
        if (raw['set_kind'] == 'warmup') continue;
        final reps = (raw['reps'] as num?)?.toDouble() ?? 0;
        final kg = (raw['weight_kg'] as num?)?.toDouble() ?? 0;
        workSets++;
        volume += reps * kg;
      }
    }
    return MobileFeaturePanel(
      calm: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Últimos 90 días',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text('$completed sesiones completadas · $workSets series efectivas'),
          Text(
            '${volume.toStringAsFixed(0)} kg de volumen registrado',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          const Text(
            'Es un registro de entrenamiento, no una métrica clínica ni una promesa de resultados.',
          ),
        ],
      ),
    );
  }
}
