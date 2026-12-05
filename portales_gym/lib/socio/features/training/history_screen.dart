import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../design_system/design_system.dart';
import '../../widgets/member_feature_widgets.dart';
import '../../widgets/member_tabs.dart';
import '../attendance/attendance_controller.dart';
import '../nutrition/nutrition_extras.dart';
import '../progress/measurements_panel.dart';
import '../progress/progress_photos_panel.dart';
import '../progress/progress_providers.dart';
import '../progress/progress_overview_providers.dart';
import '../progress/weight_overview_panel.dart';
import 'training_providers.dart';

enum _ProgressAction { attendance, sessions, refresh }

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  var _tab = 0;

  void _selectTab(int value) => setState(() => _tab = value);

  void _refresh() {
    ref.invalidate(attendanceControllerProvider);
    ref.invalidate(workoutSummaryProvider);
    ref.invalidate(weightHistoryProvider);
    ref.invalidate(workoutHistoryProvider);
    ref.invalidate(progressProvider);
  }

  void _openAction(_ProgressAction action) {
    switch (action) {
      case _ProgressAction.attendance:
        context.push('/asistencia');
      case _ProgressAction.sessions:
        showMemberPanel(
          context,
          'Sesiones recientes',
          const WorkoutHistoryList(),
        );
      case _ProgressAction.refresh:
        _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        colorScheme: base.colorScheme.copyWith(
          surface: const Color(0xFF112129),
          primary: const Color(0xFFFFD21C),
        ),
      ),
      child: Builder(builder: _page),
    );
  }

  Widget _page(BuildContext context) {
    final theme = Theme.of(context);
    return ColoredBox(
      color: theme.colorScheme.surfaceContainerLowest,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          MobileStyle.of(context).pageInset,
          10,
          MobileStyle.of(context).pageInset,
          24,
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Progreso', style: theme.textTheme.headlineLarge),
              ),
              PopupMenuButton<_ProgressAction>(
                tooltip: 'Opciones de progreso',
                onSelected: _openAction,
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: _ProgressAction.attendance,
                    child: Text('Calendario de asistencia'),
                  ),
                  PopupMenuItem(
                    value: _ProgressAction.sessions,
                    child: Text('Sesiones recientes'),
                  ),
                  PopupMenuItem(
                    value: _ProgressAction.refresh,
                    child: Text('Actualizar progreso'),
                  ),
                ],
              ),
            ],
          ),
          Text(
            'Tu evolución, en un solo lugar',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          Semantics(
            label: 'Secciones de progreso',
            child: MemberTabs(
              labels: const ['Resumen', 'Peso', 'Medidas', 'Fotos'],
              selected: _tab,
              onSelected: _selectTab,
              fillWidth: true,
            ),
          ),
          const SizedBox(height: 16),
          switch (_tab) {
            0 => _OverviewTab(onPhotos: () => _selectTab(3)),
            1 => const WeightOverviewPanel(),
            2 => const MeasurementsPanel(historyOnly: true),
            _ => const ProgressPhotosPanel(),
          },
        ],
      ),
    );
  }
}

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({required this.onPhotos});
  final VoidCallback onPhotos;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attendance = ref.watch(attendanceControllerProvider);
    final workouts = ref.watch(weeklyWorkoutCountProvider);
    final history = attendance.value?.history;
    final elapsed = history?.today.weekday;
    final consistency = history == null
        ? '—'
        : '${(history.visitsThisWeek / elapsed! * 100).round()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final cards = [
              _StatCard(
                icon: Icons.local_fire_department_outlined,
                value: history?.currentStreak.toString() ?? '—',
                label: 'Racha',
                detail: 'días seguidos',
                accent: true,
              ),
              _StatCard(
                icon: Icons.event_available_outlined,
                value: workouts.value?.toString() ?? '—',
                label: 'Entrenos',
                detail: 'esta semana',
              ),
              _StatCard(
                icon: Icons.trending_up_rounded,
                value: consistency,
                label: 'Constancia',
                detail: 'semanal',
              ),
            ];
            final stacked =
                constraints.maxWidth < 260 ||
                MediaQuery.textScalerOf(context).scale(12) > 17;
            return stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, card) in cards.indexed) ...[
                        if (i > 0) const SizedBox(height: 8),
                        card,
                      ],
                    ],
                  )
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, card) in cards.indexed) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(child: card),
                        ],
                      ],
                    ),
                  );
          },
        ),
        if (workouts.hasError || attendance.hasError)
          TextButton(
            onPressed: () {
              ref.invalidate(workoutHistoryProvider);
              ref.invalidate(attendanceControllerProvider);
            },
            child: const Text('Reintentar estadísticas'),
          ),
        const SizedBox(height: 14),
        const WeightOverviewPanel(summary: true),
        const SizedBox(height: 14),
        MemberShortcutPair(
          first: MemberShortcut(
            icon: Icons.straighten,
            title: 'Registrar medidas',
            compact: true,
            onTap: () => showMemberPanel(
              context,
              'Registrar medidas',
              const MeasurementsPanel(formOnly: true),
            ),
          ),
          second: MemberShortcut(
            icon: Icons.camera_alt_outlined,
            title: 'Fotos de progreso',
            compact: true,
            onTap: onPhotos,
          ),
        ),
        const SizedBox(height: 14),
        MemberShortcut(
          icon: Icons.emoji_events_outlined,
          title: 'Mis logros',
          detail: 'Metas, rachas y récords',
          accent: true,
          image: 'assets/images/home-achievements.webp',
          onTap: () => context.go('/logros'),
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
    required this.detail,
    this.accent = false,
  });
  final IconData icon;
  final String value, label, detail;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MemberPanel(
      accent: accent,
      flat: true,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: theme.colorScheme.primary, size: 20),
          const SizedBox(height: 5),
          Text(value, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall,
          ),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class WorkoutHistoryList extends ConsumerWidget {
  const WorkoutHistoryList({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(workoutSummaryProvider).value;
    return ref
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
                    if (summary != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          '${summary.thisMonth} entrenamientos este mes'
                          '${summary.fromCache ? ' · guardados en este dispositivo' : ''}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    const SizedBox(height: 12),
                    for (final row in rows)
                      ListTile(
                        leading: const Icon(
                          Icons.fitness_center,
                          color: memberGold,
                        ),
                        title: Text(_date(row['started_at'])),
                        subtitle: Text(
                          row['finished_at'] == null
                              ? 'En curso'
                              : _detail(row),
                        ),
                      ),
                  ],
                ),
        );
  }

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
