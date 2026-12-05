import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/data/gym_calendar.dart';
import 'package:portales_gym/socio/features/home/presentation/home_screen.dart';
import 'package:portales_gym/socio/features/home/presentation/home_weekly_goal.dart';

void main() {
  test('cuenta solo las sesiones terminadas desde el lunes', () {
    // Jueves 26/11/2026 10:30; el lunes de esa semana es el 23.
    final today = DateTime.utc(2026, 11, 26, 10, 30);
    final goal = weeklyGoalFrom(
      [
        {'finished_at': '2026-11-23T00:00:00Z'}, // lunes 00:00: cuenta
        {'finished_at': '2026-11-25T18:00:00Z'}, // miércoles: cuenta
        {'finished_at': '2026-11-22T23:59:00Z'}, // domingo anterior: no
        {'finished_at': null}, // sin terminar: no
        {'started_at': '2026-11-24T08:00:00Z'}, // sin fin: no
      ],
      5,
      today,
    );
    expect(goal, (done: 2, goal: 5));
  });

  test('el lunes a primera hora la semana empieza en cero', () {
    final goal = weeklyGoalFrom(
      [
        {'finished_at': '2026-11-29T20:00:00Z'},
      ],
      3,
      DateTime.utc(2026, 11, 30, 6),
    );
    expect(goal.done, 0);
  });

  test('usa la medianoche del gimnasio y deja fuera sesiones futuras', () {
    final mondayInLima = gymDateAt(DateTime.utc(2026, 11, 30, 6));
    final goal = weeklyGoalFrom(
      [
        {'finished_at': '2026-11-30T04:59:59Z'},
        {'finished_at': '2026-11-30T05:00:00Z'},
        {'finished_at': '2026-12-07T06:00:00Z'},
      ],
      3,
      mondayInLima,
    );
    expect(goal, (done: 1, goal: 3));
  });

  test('los accesos siguen el orden de "Personalizar inicio"', () {
    final ids = orderedAccesses(homeMainAccesses, [
      'progress',
      'routines',
      'nutrition',
    ]).map((a) => a.id);
    // "programs" no está guardado: va al final.
    expect(ids, ['progress', 'routines', 'nutrition', 'programs']);
  });
}
