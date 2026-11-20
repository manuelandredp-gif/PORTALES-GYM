import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/attendance_history.dart';

void main() {
  final today = DateTime.utc(2026, 10, 14);
  test(
    'deduplica entradas, ignora fechas futuras y conserva racha de ayer',
    () {
      final days = [
        DateTime.utc(2026, 10, 12, 8),
        DateTime.utc(2026, 10, 12, 18),
        DateTime.utc(2026, 10, 13),
        DateTime.utc(2026, 10, 15),
      ];
      final history = AttendanceHistory(days: days, today: today);
      expect(history.days.length, 2);
      expect(history.currentStreak, 2);
      expect(history.bestStreak, 2);
      expect(history.visitsThisWeek, 2);
      expect(history.visitsInMonth(today), 2);
      expect(
        AttendanceHistory(days: [days.first], today: today).currentStreak,
        0,
      );
      expect(AttendanceHistory(days: [], today: today).bestStreak, 0);
    },
  );
  test('calendario bisiesto, cambios de año y límites de doce meses', () {
    final h = AttendanceHistory(
      days: [DateTime.utc(2023, 1, 1)],
      today: DateTime.utc(2024, 2, 29),
    );
    final view = AttendanceViewState(history: h);
    expect(h.days, isEmpty);
    expect(view.cells.whereType<AttendanceDayCell>().length, 29);
    expect(view.cells.takeWhile((day) => day == null).length, 3);
    expect(view.canNext, isFalse);
    expect(
      AttendanceViewState(history: h, month: h.firstDay).canPrevious,
      isFalse,
    );
    final december = AttendanceViewState(
      history: h,
      month: DateTime.utc(2023, 12),
    );
    expect(december.monthLabel, 'diciembre 2023');
  });
  test('la motivación reconoce una semana y marca el siguiente hito', () {
    final history = AttendanceHistory(
      days: [
        for (var offset = 0; offset < 7; offset++)
          today.subtract(Duration(days: offset)),
      ],
      today: today,
    );
    final state = AttendanceViewState(history: history);
    expect(state.streak, 7);
    expect(state.nextGoal, 14);
    expect(state.nextGoalMessage, contains('Una semana conseguida'));
    expect(state.nextGoalMessage, contains('14 días'));
    expect(state.nextGoalProgress, .5);
  });
  test('500 historiales contra un oráculo de secuencias de días', () {
    final random = Random(428);
    for (var fixture = 0; fixture < 500; fixture++) {
      final flags = List.generate(90, (_) => random.nextBool());
      final dates = [
        for (var day = 0; day < 90; day++)
          if (flags[day]) today.subtract(Duration(days: 89 - day)),
      ];
      var best = 0, run = 0;
      for (final attended in flags) {
        run = attended ? run + 1 : 0;
        best = max(best, run);
      }
      var start = flags.last ? 89 : 88, expectedCurrent = 0;
      while (start >= 0 && flags[start]) {
        expectedCurrent++;
        start--;
      }
      final h = AttendanceHistory(
        days: [...dates, ...dates.reversed],
        today: today,
      );
      expect(h.currentStreak, expectedCurrent);
      expect(h.bestStreak, best);
      expect(h.days.length, flags.where((day) => day).length);
    }
  });
}
