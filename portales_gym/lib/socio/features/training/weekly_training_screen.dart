import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/services/nutrition_calculator.dart';
import '../../../core/models/onboarding_draft.dart';
import '../../../core/models/training.dart';
import '../../../core/models/training_week.dart';
import '../../../data/feature_providers.dart';
import '../../../design_system/design_system.dart';
import '../../member_plan_preferences.dart';
import '../../widgets/member_feature_widgets.dart';
import 'training_error_state.dart';
import 'training_providers.dart';
import 'training_plan_review_panel.dart';
import 'training_today_tab.dart';
import '../../widgets/member_tabs.dart';

class RoutinesScreen extends ConsumerStatefulWidget {
  const RoutinesScreen({super.key});
  @override
  ConsumerState<RoutinesScreen> createState() => _RoutinesScreenState();
}

class _RoutinesScreenState extends ConsumerState<RoutinesScreen> {
  bool _busy = false;
  int _tab = 0;
  String? _error;
  Future<void> _generate() async {
    setState(() => _busy = true);
    final result = await ref.read(trainingRepositoryProvider).generateRoutine();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.falloOnull?.mensaje;
    });
    if (result.esExito) ref.invalidate(routineProvider);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(workoutSyncProvider);
    final preferences = ref.watch(memberPlanPreferencesProvider);
    final member = ref.watch(memberContextProvider).value;
    final weekday = gymToday(
      ref.watch(clockProvider),
      timezone: member?.gymTimezone ?? 'America/Lima',
    ).weekday;
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      child: MobilePage(
        children: [
          const _TrainingHeader(),
          const SizedBox(height: 14),
          MemberTabs(
            labels: const ['Plan del día', 'Rutinas', 'Ejercicios'],
            selected: _tab,
            onSelected: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 16),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ref
              .watch(routineProvider)
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => TrainingErrorState(
                  error: error,
                  onRetry: () => ref.invalidate(routineProvider),
                ),
                // La biblioteca se ve aunque aún no haya rutina.
                data: (routine) => _tab == 2
                    ? RoutineExercisesTab(routine: routine)
                    : routine == null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const MobileEmptyState(
                            icon: Icons.fitness_center,
                            title: 'Tu plan empieza aquí',
                            detail: 'Prepara una base de entrenamiento que tu entrenador pueda adaptar.',
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _busy ? null : _generate,
                            icon: const Icon(Icons.auto_awesome),
                            label: Text(
                              _busy ? 'Preparando…' : 'Preparar mi rutina',
                            ),
                          ),
                        ],
                      )
                    : _tab == 0
                    ? TodayTrainingTab(
                        routine: routine,
                        preferences: preferences.value,
                        weekday: weekday,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TrainingPlanSummary(
                            routine: routine,
                            preferences: preferences.value,
                          ),
                          TrainingPlanReviewPanel(
                            routine: routine,
                            preferences: preferences.value,
                          ),
                          if (routine.prescriptionSummary.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(routine.prescriptionSummary),
                            ),
                          if (routine.equipmentChanged)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                'El equipo disponible cambió. Actualiza tu propuesta o consulta al entrenador antes de usar equipos fuera de servicio.',
                              ),
                            ),
                          if (routine.source != 'coach')
                            OutlinedButton.icon(
                              onPressed: _busy ? null : _generate,
                              icon: const Icon(Icons.refresh),
                              label: Text(
                                _busy
                                    ? 'Preparando…'
                                    : 'Actualizar propuesta con mis datos',
                              ),
                            ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_month_outlined,
                                color: memberGold,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Distribución semanal',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Editar plan',
                                onPressed: () => context.push('/preferencias'),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  color: memberGold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (preferences.isLoading)
                            const LinearProgressIndicator()
                          else
                            TrainingWeekList(
                              routine: routine,
                              preferences: preferences.value,
                            ),
                          if (preferences.hasError)
                            TextButton.icon(
                              onPressed: () =>
                                  ref.invalidate(memberPlanPreferencesProvider),
                              icon: const Icon(Icons.refresh),
                              label: const Text(
                                'Reintentar carga de tu horario',
                              ),
                            ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: () =>
                                context.push('/rutinas/calendario'),
                            icon: const Icon(Icons.event_note_outlined),
                            label: const Text('Ver calendario y reprogramar'),
                          ),
                        ],
                      ),
              ),
          const SizedBox(height: 18),
          if (_tab == 1)
            MemberShortcutPair(
              first: MemberShortcut(
                icon: Icons.emoji_events_outlined,
                title: 'Mis récords',
                detail: 'Tus mejores marcas en cada ejercicio.',
                accent: true,
                onTap: () => context.push('/records'),
              ),
              second: MemberShortcut(
                icon: Icons.trending_up,
                title: 'Mi progreso',
                detail: 'Rachas, logros y sesiones completadas.',
                onTap: () => context.go('/progreso'),
              ),
            ),
        ],
      ),
    );
  }
}

class _TrainingHeader extends StatelessWidget {
  const _TrainingHeader();
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            'Entrenamiento',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
        ),
        IconButton(
          tooltip: 'Calendario y reprogramar',
          onPressed: () => context.push('/rutinas/calendario'),
          icon: Icon(Icons.event_note_outlined, color: colors.onSurface),
        ),
        IconButton(
          tooltip: 'Escanear una máquina',
          onPressed: () => context.push('/escanear'),
          icon: Icon(Icons.qr_code_scanner_rounded, color: colors.onSurface),
        ),
      ],
    );
  }
}

class TrainingPlanSummary extends StatelessWidget {
  const TrainingPlanSummary({
    super.key,
    required this.routine,
    required this.preferences,
  });
  final TrainingRoutine routine;
  final OnboardingDraft? preferences;
  @override
  Widget build(BuildContext context) {
    final values = [
      (
        Icons.track_changes,
        'Objetivo',
        NutritionCalculator.goals[preferences?.text('goal')] ??
            'Tu plan actual',
      ),
      (
        Icons.signal_cellular_alt,
        'Nivel',
        OnboardingDraft.levels[preferences?.text('level')] ?? 'Por definir',
      ),
      (
        Icons.calendar_today_outlined,
        'Frecuencia',
        '${routine.days.length} días/semana',
      ),
    ];
    return MemberPanel(
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (_, c) {
          final stacked =
              MediaQuery.textScalerOf(context).scale(12) > 18 ||
              c.maxWidth < 275;
          final children = [
            for (final v in values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                child: Row(
                  children: [
                    Icon(v.$1, color: memberGold, size: 23),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            v.$2,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            v.$3,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFFBDC8CE),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ];
          return stacked
              ? Column(children: children)
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final child in children) Expanded(child: child),
                  ],
                );
        },
      ),
    );
  }
}

class TrainingWeekList extends StatelessWidget {
  const TrainingWeekList({
    super.key,
    required this.routine,
    required this.preferences,
  });
  final TrainingRoutine routine;
  final OnboardingDraft? preferences;
  @override
  Widget build(BuildContext context) {
    final week = TrainingWeek(routine, preferences);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (week.suggested)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              'Días sugeridos. Elige tu horario en Editar plan.',
              style: TextStyle(color: Color(0xFFBDC8CE), fontSize: 12),
            ),
          ),
        for (final slot in week.slots) ...[
          TrainingWeekCard(slot: slot),
          const SizedBox(height: 8),
        ],
        if (week.additionalDays.isNotEmpty) ...[
          const Text('Bloques adicionales'),
          for (final day in week.additionalDays)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: MemberShortcut(
                icon: Icons.fitness_center,
                title: day.name,
                onTap: () => context.push('/rutinas/dia/${day.id}'),
              ),
            ),
        ],
      ],
    );
  }
}

class TrainingWeekCard extends StatelessWidget {
  const TrainingWeekCard({super.key, required this.slot});
  final TrainingWeekSlot slot;
  static const weekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  @override
  Widget build(BuildContext context) {
    final color = slot.focus == TrainingFocus.legs
        ? memberGreen
        : slot.recovery
        ? const Color(0xFF97A3AB)
        : memberGold;
    final art = switch (slot.focus) {
      TrainingFocus.push => 'push',
      TrainingFocus.pull => 'pull',
      TrainingFocus.legs => 'legs',
      TrainingFocus.upper || TrainingFocus.full => 'upper',
      _ => null,
    };
    final subtitle = trainingFocusDescription(slot.focus);
    final large = MediaQuery.textScalerOf(context).scale(12) > 18;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => slot.day != null
            ? context.push('/rutinas/dia/${slot.day!.id}')
            : showMemberPanel(
                context,
                slot.title,
                Text(
                  slot.focus == TrainingFocus.rest
                      ? 'Descansa y retoma tu plan en el próximo día de entrenamiento.'
                      : 'Puedes priorizar recuperación, caminar o hacer movilidad suave si te resulta cómodo. Este día no registra una sesión de fuerza.',
                ),
              ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: MemberPanel(
            padding: EdgeInsets.zero,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 4, child: ColoredBox(color: color)),
                  Container(
                    width: 48,
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 3,
                    ),
                    color: color.withValues(alpha: .09),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          weekdays[slot.weekday - 1],
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Día ${slot.weekday}',
                            style: const TextStyle(
                              fontSize: 9,
                              color: Colors.black,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slot.title,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 11,
                              height: 1.3,
                              color: Color(0xFFBEC8CE),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!large)
                    SizedBox(
                      width: 84,
                      height: 82,
                      child: ClipRect(
                        child: art != null
                            ? Image.asset(
                                'assets/images/training-$art.webp',
                                fit: BoxFit.contain,
                                alignment: Alignment.centerRight,
                                cacheWidth: 240,
                                excludeFromSemantics: true,
                              )
                            : Icon(
                                slot.focus == TrainingFocus.rest
                                    ? Icons.bedtime_outlined
                                    : Icons
                                          .airline_seat_individual_suite_outlined,
                                size: 43,
                                color: color,
                              ),
                      ),
                    ),
                  const Padding(
                    padding: EdgeInsetsDirectional.only(end: 9),
                    child: Icon(Icons.chevron_right, size: 21),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
