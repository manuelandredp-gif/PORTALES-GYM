/// Días civiles del gimnasio; varias entradas el mismo día cuentan una sola vez.
class AttendanceHistory {
  AttendanceHistory({required Iterable<DateTime> days, required DateTime today})
    : today = civilDay(today),
      firstDay = DateTime.utc(today.year, today.month - 11, 1),
      days = Set.unmodifiable(
        days
            .map(civilDay)
            .where(
              (day) =>
                  !day.isAfter(civilDay(today)) &&
                  !day.isBefore(DateTime.utc(today.year, today.month - 11, 1)),
            ),
      );

  final DateTime today, firstDay;
  final Set<DateTime> days;
  static DateTime civilDay(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  int get currentStreak {
    var cursor = days.contains(today)
        ? today
        : today.subtract(const Duration(days: 1));
    var count = 0;
    while (days.contains(cursor)) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  int get bestStreak {
    final sorted = days.toList()..sort();
    var best = 0, run = 0;
    DateTime? previous;
    for (final day in sorted) {
      run = previous != null && day.difference(previous).inDays == 1
          ? run + 1
          : 1;
      if (run > best) best = run;
      previous = day;
    }
    return best;
  }

  int visitsInMonth(DateTime month) => days
      .where((day) => day.year == month.year && day.month == month.month)
      .length;
  DateTime get _monday => today.subtract(Duration(days: today.weekday - 1));
  int get visitsThisWeek => days.where((day) => !day.isBefore(_monday)).length;
  int get visitsLastWeek {
    final previous = _monday.subtract(const Duration(days: 7));
    return days
        .where((day) => !day.isBefore(previous) && day.isBefore(_monday))
        .length;
  }
}

const streakGoals = [3, 7, 14, 21, 30, 60, 90, 180, 365];
int nextStreakGoal(int streak) =>
    streakGoals.firstWhere((goal) => goal > streak, orElse: () => streak + 1);

const attendanceMonths = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];
String attendanceDateLabel(DateTime date) =>
    '${date.day} de ${attendanceMonths[date.month - 1]} de ${date.year}';

class AttendanceDayCell {
  const AttendanceDayCell({
    required this.date,
    required this.visited,
    required this.today,
    required this.selected,
    required this.future,
  });
  final DateTime date;
  final bool visited, today, selected, future;
  String get label =>
      '${attendanceDateLabel(date)}. '
      '${visited
          ? 'Asististe'
          : future
          ? 'Día futuro'
          : 'Sin entrada registrada'}'
      '${today ? '. Hoy' : ''}';
}

class AttendanceViewState {
  AttendanceViewState({
    required this.history,
    DateTime? month,
    DateTime? selected,
  }) : month = DateTime.utc(
         (month ?? history.today).year,
         (month ?? history.today).month,
       ),
       selected = selected ?? history.today {
    final first = this.month;
    cells = List.unmodifiable([
      ...List<AttendanceDayCell?>.filled(first.weekday - 1, null),
      for (
        var n = 1;
        n <= DateTime.utc(first.year, first.month + 1, 0).day;
        n++
      )
        AttendanceDayCell(
          date: DateTime.utc(first.year, first.month, n),
          visited: history.days.contains(
            DateTime.utc(first.year, first.month, n),
          ),
          today: DateTime.utc(first.year, first.month, n) == history.today,
          selected: DateTime.utc(first.year, first.month, n) == this.selected,
          future: DateTime.utc(
            first.year,
            first.month,
            n,
          ).isAfter(history.today),
        ),
    ]);
    streak = history.currentStreak;
    best = history.bestStreak;
    monthVisits = history.visitsInMonth(this.month);
    previousMonthVisits = history.visitsInMonth(
      DateTime.utc(this.month.year, this.month.month - 1),
    );
    weekVisits = history.visitsThisWeek;
    lastWeekVisits = history.visitsLastWeek;
  }
  final AttendanceHistory history;
  final DateTime month, selected;
  late final List<AttendanceDayCell?> cells;
  late final int streak, best, monthVisits, previousMonthVisits;
  late final int weekVisits, lastWeekVisits;
  int get nextGoal => nextStreakGoal(streak);
  bool get isRecordStreak => streak > 0 && streak == best;
  double get nextGoalProgress => nextGoal == 0 ? 0 : streak / nextGoal;
  String get nextGoalMessage => streak >= 7
      ? '¡Una semana conseguida! Próximo reconocimiento: $nextGoal días seguidos.'
      : streak == 0
      ? 'Tu primer reconocimiento llega al completar 3 días seguidos.'
      : 'Te faltan ${nextGoal - streak} ${nextGoal - streak == 1 ? 'día' : 'días'} para tu próximo reconocimiento.';
  String get monthLabel => '${attendanceMonths[month.month - 1]} ${month.year}';
  bool get canPrevious => month.isAfter(history.firstDay);
  bool get canNext =>
      month.isBefore(DateTime.utc(history.today.year, history.today.month));
  String get message => streak >= 7
      ? '¡Una semana de constancia! Reconoce todo lo que has avanzado.'
      : streak >= 3
      ? '¡Estás creando un gran hábito! Cada visita suma.'
      : streak > 0
      ? '¡Bien hecho por hacerte un espacio! Sigue a tu ritmo.'
      : history.days.isEmpty
      ? 'Tu historia empieza con una visita. Estamos contigo.'
      : 'Volver también es avanzar. Tu próxima visita puede ser un nuevo comienzo.';
  String get selectedLabel => attendanceDateLabel(selected);
  String get selectedMessage => history.days.contains(selected)
      ? '¡Estuviste aquí! Tu entrada quedó registrada.'
      : 'No hay entradas registradas este día. Cada regreso cuenta.';
}
