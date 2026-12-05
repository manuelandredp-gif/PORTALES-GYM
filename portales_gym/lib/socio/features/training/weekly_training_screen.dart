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
import 'exercise_library_screen.dart';
import 'exercise_visuals.dart';
import 'training_error_state.dart';
import 'training_providers.dart';
import 'training_plan_review_panel.dart';
import 'training_today_tab.dart';
import 'workout_sync_indicator.dart';

class RoutinesScreen extends ConsumerStatefulWidget {
  const RoutinesScreen({super.key});
  @override
  ConsumerState<RoutinesScreen> createState() => _RoutinesScreenState();
}

class _RoutinesScreenState extends ConsumerState<RoutinesScreen> {
  static const _tabs = [
    (Icons.calendar_month_outlined, 'Plan del día'),
    (Icons.fitness_center_outlined, 'Rutinas'),
    (Icons.menu_book_outlined, 'Ejercicios'),
  ];

  final _visited = {0};
  bool _busy = false;
  int _tab = 0;
  String? _error;

  Future<void> _generate() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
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
    final theme = Theme.of(context);
    return ColoredBox(
      color: theme.colorScheme.surfaceContainerLowest,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 660),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 9),
                  child: Column(
                    children: [
                      const _TrainingHeader(),
                      const SizedBox(height: 9),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final compact =
                              constraints.maxWidth >= 286 &&
                              MediaQuery.textScalerOf(context).scale(12) <=
                                  13.5;
                          final tabs = Row(
                            children: [
                              for (final (index, (icon, label))
                                  in _tabs.indexed) ...[
                                if (index != 0) const SizedBox(width: 6),
                                if (compact)
                                  Expanded(
                                    flex: index == 0 ? 112 : 100,
                                    child: _tabButton(index, icon, label),
                                  )
                                else
                                  _tabButton(
                                    index,
                                    icon,
                                    label,
                                    naturalWidth: true,
                                  ),
                              ],
                            ],
                          );
                          return compact
                              ? tabs
                              : SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: tabs,
                                );
                        },
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: IndexedStack(
                    index: _tab,
                    sizing: StackFit.expand,
                    children: [
                      for (var index = 0; index < 2; index++)
                        if (_visited.contains(index))
                          _planPage(index)
                        else
                          const SizedBox.shrink(),
                      if (_visited.contains(2))
                        const ExerciseLibraryTab()
                      else
                        const SizedBox.shrink(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabButton(
    int index,
    IconData icon,
    String label, {
    bool naturalWidth = false,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selected = _tab == index;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? colors.primary : colors.surface,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
            setState(() {
              _tab = index;
              _visited.add(index);
            });
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: naturalWidth ? 12 : 5,
                vertical: 7,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 18,
                    color: selected ? colors.onPrimary : colors.onSurface,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        color: selected ? colors.onPrimary : colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _planPage(int index) {
    final state = ref.watch(routineProvider);
    final preferences = ref.watch(memberPlanPreferencesProvider);
    final timezone =
        ref.watch(memberContextProvider).value?.gymTimezone ?? 'America/Lima';
    final today = gymToday(ref.watch(clockProvider), timezone: timezone);
    final routine = state.value;
    final calendar = routine?.source == 'coach'
        ? ref.watch(trainingCalendarProvider)
        : null;

    return ListView(
      key: PageStorageKey('training-tab-$index'),
      primary: false,
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
      children: [
        if (index == 0) WorkoutSyncIndicator(routine: routine),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        state.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => TrainingErrorState(
            error: error,
            onRetry: () => ref.invalidate(routineProvider),
          ),
          data: (routine) {
            if (routine == null) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const MobileEmptyState(
                    icon: Icons.fitness_center_outlined,
                    title: 'Tu plan empieza aquí',
                    detail: 'Prepara una rutina con tus preferencias de entrenamiento.',
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _busy ? null : _generate,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: Text(_busy ? 'Preparando…' : 'Preparar mi rutina'),
                  ),
                ],
              );
            }

            final scheduleState = calendar ?? preferences;
            if (scheduleState.isLoading && !scheduleState.hasValue) {
              return const LinearProgressIndicator(
                semanticsLabel: 'Consultando tu horario',
              );
            }
            final week = TrainingWeek(
              routine,
              preferences.value,
              date: today,
              calendar: calendar?.value ?? const [],
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (scheduleState.hasError)
                  TextButton.icon(
                    onPressed: () => calendar == null
                        ? ref.invalidate(memberPlanPreferencesProvider)
                        : ref.invalidate(trainingCalendarProvider),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Reintentar carga de tu horario'),
                  ),
                if (index == 0)
                  TodayTrainingTab(
                    routine: routine,
                    preferences: preferences.value,
                    weekday: today.weekday,
                    today: today,
                    timezone: timezone,
                    week: week,
                  )
                else
                  _RoutineOverview(
                    routine: routine,
                    preferences: preferences.value,
                    week: week,
                    currentWeekday: today.weekday,
                    busy: _busy,
                    onGenerate: _generate,
                  ),
              ],
            );
          },
        ),
        if (index == 1 && routine == null) ...[
          const SizedBox(height: 12),
          const _RoutineShortcuts(),
        ],
      ],
    );
  }
}

class _TrainingHeader extends StatelessWidget {
  const _TrainingHeader();
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = MediaQuery.sizeOf(context).width < 350;
    return Row(
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              'Entrenamiento',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontSize: small ? 23 : 27,
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Calendario y reprogramar',
          onPressed: () => context.push('/rutinas/calendario'),
          icon: const Icon(Icons.event_note_outlined, size: 22),
        ),
        IconButton(
          tooltip: 'Escanear una máquina',
          onPressed: () => context.push('/escanear'),
          icon: const Icon(Icons.qr_code_scanner_rounded, size: 22),
        ),
      ],
    );
  }
}

class _RoutineOverview extends StatelessWidget {
  const _RoutineOverview({
    required this.routine,
    required this.preferences,
    required this.week,
    required this.currentWeekday,
    required this.busy,
    required this.onGenerate,
  });

  final TrainingRoutine routine;
  final OnboardingDraft? preferences;
  final TrainingWeek week;
  final int currentWeekday;
  final bool busy;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TrainingPlanSummary(routine: routine, preferences: preferences),
        if (routine.source != 'coach') ...[
          const SizedBox(height: 6),
          TrainingPanel(
            onTap: busy ? null : onGenerate,
            child: ListTile(
              minTileHeight: 48,
              dense: true,
              leading: Icon(Icons.refresh_rounded, color: primary),
              title: Text(
                busy ? 'Preparando…' : 'Actualizar propuesta con mis datos',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
            ),
          ),
        ],
        if (routine.equipmentChanged)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'El equipo disponible cambió. Actualiza la propuesta o consulta a tu entrenador.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Icons.calendar_month_outlined, size: 21, color: primary),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                'Distribución semanal',
                style: theme.textTheme.titleLarge,
              ),
            ),
            IconButton(
              tooltip: 'Editar plan',
              onPressed: () => context.push('/preferencias'),
              icon: Icon(Icons.edit_outlined, color: primary, size: 21),
            ),
          ],
        ),
        if (week.suggested)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('Horario sugerido', style: theme.textTheme.bodySmall),
          ),
        for (final slot in week.slots)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: TrainingWeekCard(
              slot: slot,
              current: slot.weekday == currentWeekday,
            ),
          ),
        if (week.additionalDays.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('Otros días del plan', style: theme.textTheme.titleSmall),
          for (final day in week.additionalDays)
            ListTile(
              leading: const Icon(Icons.fitness_center_outlined),
              title: Text(day.name),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/rutinas/dia/${day.id}'),
            ),
        ],
        const SizedBox(height: 8),
        const _RoutineShortcuts(),
        const SizedBox(height: 6),
        TrainingPlanReviewPanel(routine: routine, preferences: preferences),
      ],
    );
  }
}

class _RoutineShortcuts extends StatelessWidget {
  const _RoutineShortcuts();

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButton.styleFrom(
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    );
    final buttons = [
      OutlinedButton.icon(
        style: style,
        onPressed: () => context.push('/records'),
        icon: const Icon(Icons.emoji_events_outlined, size: 19),
        label: const Text('Mis récords'),
      ),
      OutlinedButton.icon(
        style: style,
        onPressed: () => context.push('/rutinas/sesiones'),
        icon: const Icon(Icons.history_rounded, size: 19),
        label: const Text('Sesiones recientes'),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final inline =
            constraints.maxWidth >= 305 &&
            MediaQuery.textScalerOf(context).scale(14) <= 16;
        return inline
            ? Row(
                children: [
                  Expanded(child: buttons.first),
                  const SizedBox(width: 8),
                  Expanded(child: buttons.last),
                ],
              )
            : Wrap(spacing: 8, runSpacing: 5, children: buttons);
      },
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
    final theme = Theme.of(context);
    final values = [
      (
        Icons.track_changes_rounded,
        'Objetivo',
        NutritionCalculator.goals[routine.goal] ??
            NutritionCalculator.goals[preferences?.text('goal')] ??
            'Por definir',
      ),
      (
        Icons.signal_cellular_alt_rounded,
        'Nivel',
        OnboardingDraft.levels[preferences?.text('level')] ?? 'Por definir',
      ),
      (
        Icons.calendar_today_outlined,
        'Frecuencia',
        '${routine.days.length} ${routine.days.length == 1 ? 'día' : 'días'}/semana',
      ),
    ];
    return TrainingPanel(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        child: LayoutBuilder(
          builder: (_, constraints) {
            final stacked =
                constraints.maxWidth < 250 ||
                MediaQuery.textScalerOf(context).scale(12) > 17;
            final stats = [
              for (final (icon, label, value) in values)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 3,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: theme.colorScheme.primary, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: theme.textTheme.labelSmall),
                            Text(
                              value,
                              style: theme.textTheme.bodySmall?.copyWith(
                                height: 1.15,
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
                ? Column(children: stats)
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [for (final stat in stats) Expanded(child: stat)],
                  );
          },
        ),
      ),
    );
  }
}

class TrainingWeekCard extends StatelessWidget {
  const TrainingWeekCard({super.key, required this.slot, this.current = false});
  final TrainingWeekSlot slot;
  final bool current;
  static const weekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final art = switch (slot.focus) {
      TrainingFocus.push => 'push',
      TrainingFocus.pull => 'pull',
      TrainingFocus.legs => 'legs',
      TrainingFocus.upper => 'upper',
      TrainingFocus.full => 'full',
      _ => null,
    };
    final large = MediaQuery.textScalerOf(context).scale(12) > 18;
    return TrainingPanel(
      active: current,
      radius: 12,
      onTap: () => slot.day != null
          ? context.push('/rutinas/dia/${slot.day!.id}')
          : showMemberPanel(
              context,
              slot.title,
              Text(
                slot.focus == TrainingFocus.rest
                    ? 'Retoma tu plan el próximo día de entrenamiento.'
                    : 'Puedes caminar o hacer movilidad suave a tu ritmo.',
              ),
            ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(6, 3, 6, 3),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46),
          child: Row(
            children: [
              Container(
                width: large ? 75 : 46,
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
                decoration: BoxDecoration(
                  color: current
                      ? colors.primary.withValues(alpha: .13)
                      : colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Column(
                  children: [
                    Text(
                      weekdays[slot.weekday - 1],
                      style: theme.textTheme.labelMedium?.copyWith(
                        height: 1.15,
                        color: current ? colors.primary : colors.onSurface,
                      ),
                    ),
                    if (slot.day != null)
                      Text(
                        'Día ${slot.day!.index}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          height: 1.2,
                          color: current
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        slot.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        trainingDayMuscles(slot.day, slot.focus),
                        style: theme.textTheme.bodySmall?.copyWith(
                          height: 1.15,
                        ),
                        maxLines: large ? null : 2,
                        overflow: large ? null : TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              if (!large)
                SizedBox(
                  width: 54,
                  height: 45,
                  child: art != null
                      ? Image.asset(
                          'assets/images/training-$art.webp',
                          fit: BoxFit.contain,
                          cacheWidth: 164,
                          excludeFromSemantics: true,
                        )
                      : Icon(
                          slot.focus == TrainingFocus.rest
                              ? Icons.bedtime_outlined
                              : Icons.directions_walk_rounded,
                          size: 24,
                          color: colors.onSurfaceVariant,
                        ),
                ),
              Icon(
                Icons.chevron_right_rounded,
                size: 17,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
