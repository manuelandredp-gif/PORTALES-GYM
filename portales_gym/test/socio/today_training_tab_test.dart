import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/core/models/training_week.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/training/training_today_tab.dart';
import 'package:portales_gym/socio/features/training/training_providers.dart';

import '../support/layout_previews.dart';

TrainingDay _day(String id, String name) => TrainingDay(
  id: id,
  name: name,
  index: 1,
  items: [
    TrainingItem(
      id: '$id-1',
      exerciseId: '$id-e1',
      name: 'Press de banca',
      sets: 4,
      reps: 10,
      restSeconds: 90,
      instructions: '',
    ),
  ],
);

final _routine = TrainingRoutine(
  id: 'r',
  title: 'Rutina',
  source: 'auto',
  days: [_day('a', 'Empuje'), _day('b', 'Piernas')],
);

Future<void> _pump(WidgetTester tester, int weekday) => tester.pumpWidget(
  MaterialApp(
    theme: TemaSocio.oscuro,
    home: Scaffold(
      body: SingleChildScrollView(
        child: TodayTrainingTab(
          routine: _routine,
          preferences: null,
          weekday: weekday,
        ),
      ),
    ),
  ),
);

void main() {
  final week = TrainingWeek(_routine, null);
  final training = week.slots.where((s) => s.day != null).toList();
  final restDays = week.slots.where((s) => s.day == null).toList();

  testWidgets('día de entrenamiento: "Hoy" con sus ejercicios', (tester) async {
    final slot = training.first;
    await _pump(tester, slot.weekday);
    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text(slot.day!.name), findsOneWidget);
    expect(find.text('Comenzar entrenamiento'), findsOneWidget);
    expect(find.text('4 series · 10 reps'), findsOneWidget);
    expect(find.text('Hoy toca recuperar'), findsNothing);
  });

  testWidgets('cada ejercicio asignado muestra una imagen contextual', (
    tester,
  ) async {
    final day = TrainingDay(
      id: 'visual-day',
      name: 'Rutina visual',
      index: 1,
      items: const [
        TrainingItem(
          id: 'push',
          exerciseId: 'push',
          name: 'Press de banca con barra',
          sets: 4,
          reps: 10,
          restSeconds: 90,
          instructions: '',
          zone: 'Pecho',
        ),
        TrainingItem(
          id: 'pull',
          exerciseId: 'pull',
          name: 'Remo sentado con cable',
          sets: 3,
          reps: 12,
          restSeconds: 90,
          instructions: '',
          zone: 'Espalda',
        ),
        TrainingItem(
          id: 'legs',
          exerciseId: 'legs',
          name: 'Sentadilla goblet',
          sets: 3,
          reps: 12,
          restSeconds: 90,
          instructions: '',
          zone: 'Piernas',
        ),
      ],
    );
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadPreviewFonts();
    await tester.pumpWidget(
      MaterialApp(
        theme: TemaSocio.oscuro,
        home: Scaffold(
          body: SingleChildScrollView(
            child: RepaintBoundary(
              key: const ValueKey('preview'),
              child: TodayTrainingTab(
                routine: TrainingRoutine(
                  id: 'visual-routine',
                  title: 'Rutina visual',
                  source: 'coach',
                  days: [day],
                ),
                preferences: null,
                weekday: 1,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final context = tester.element(find.byType(TodayTrainingTab));
      await Future.wait([
        for (final image in tester.widgetList<Image>(find.byType(Image)))
          precacheImage(image.image, context),
      ]);
    });
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNWidgets(4));
    expect(tester.takeException(), isNull);
    await captureLayoutPreview(tester, 'entrenamiento-ejercicios-visuales');
  });

  testWidgets('plan del día muestra imagen, métricas y acción', (tester) async {
    final slot = training.first;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadPreviewFonts();
    await tester.pumpWidget(
      MaterialApp(
        theme: TemaSocio.oscuro,
        home: Scaffold(
          body: RepaintBoundary(
            key: const ValueKey('preview'),
            child: TodayWorkoutCard(day: slot.day!, focus: slot.focus),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text(slot.day!.name), findsOneWidget);
    expect(find.text('1 ejercicio'), findsOneWidget);
    expect(find.text('Comenzar entrenamiento'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureLayoutPreview(tester, 'entrenamiento-plan-normal');
  });

  testWidgets('plan del día mantiene el CTA y la información a texto 200 %', (
    tester,
  ) async {
    final slot = training.first;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadPreviewFonts();
    await tester.pumpWidget(
      MaterialApp(
        theme: TemaSocio.oscuro,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: RepaintBoundary(
                key: const ValueKey('preview'),
                child: TodayWorkoutCard(day: slot.day!, focus: slot.focus),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text(slot.day!.name), findsOneWidget);
    expect(find.text('Comenzar entrenamiento'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureLayoutPreview(tester, 'entrenamiento-plan-del-dia');
  });

  testWidgets(
    'descanso: aviso y próxima sesión (también la de la otra semana)',
    (tester) async {
      // Último día de descanso de la semana: la próxima sesión es la primera del lunes.
      final last = restDays.last;
      await _pump(tester, last.weekday);
      expect(find.text('Hoy toca recuperar'), findsOneWidget);
      expect(find.text('Próxima sesión'), findsOneWidget);
      final next =
          training.where((s) => s.weekday > last.weekday).firstOrNull ??
          training.first;
      const names = [
        'Lunes',
        'Martes',
        'Miércoles',
        'Jueves',
        'Viernes',
        'Sábado',
        'Domingo',
      ];
      expect(find.text(names[next.weekday - 1]), findsOneWidget);
      expect(find.text(next.day!.name), findsOneWidget);
      expect(find.text('Ejercicios del día'), findsNothing);
    },
  );

  testWidgets('el progreso usa series efectivas de la sesión local', (
    tester,
  ) async {
    final day = _routine.days.first;
    final item = day.items.single;
    final today = DateTime(2026, 12, 7);
    var effectiveSets = 3;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workoutForDayProvider(day.id).overrideWith(
            (_) async => WorkoutLog(
              id: 'active',
              dayId: day.id,
              startedAt: today,
              sets: [
                {'exercise_id': item.exerciseId, 'set_kind': 'warmup'},
                for (var i = 0; i < effectiveSets; i++)
                  {'exercise_id': item.exerciseId, 'set_kind': 'work'},
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: TemaSocio.oscuro,
          home: Scaffold(
            body: SingleChildScrollView(
              child: TodayTrainingTab(
                routine: _routine,
                preferences: null,
                weekday: today.weekday,
                today: today,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0/1 completados'), findsOneWidget);
    expect(find.text('Retomar entrenamiento'), findsOneWidget);
    effectiveSets = 4;
    ProviderScope.containerOf(tester.element(find.byType(TodayTrainingTab)))
        .invalidate(workoutForDayProvider(day.id));
    await tester.pumpAndSettle();
    expect(find.text('1/1 completados'), findsOneWidget);
  });
}
