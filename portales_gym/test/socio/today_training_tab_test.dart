import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/core/models/training_week.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/training/training_today_tab.dart';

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
    expect(find.text('Hoy: ${slot.day!.name}'), findsOneWidget);
    expect(find.text('Comenzar entrenamiento'), findsOneWidget);
    expect(find.text('4 series · 10 reps'), findsOneWidget);
    expect(find.text('Hoy toca recuperar'), findsNothing);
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
      expect(
        find.text('${names[next.weekday - 1]}: ${next.day!.name}'),
        findsOneWidget,
      );
      expect(find.textContaining('Hoy:'), findsNothing);
    },
  );
}
