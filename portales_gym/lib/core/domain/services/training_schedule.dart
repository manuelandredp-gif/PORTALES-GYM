import 'package:clock/clock.dart';

/// Planned-session states are separate from a recorded workout. They describe
/// adherence to the plan and deliberately treat an indicated rest day as valid.
enum PlannedSessionState {
  scheduled,
  completed,
  rescheduled,
  plannedRest,
  skipped,
}

extension PlannedSessionStateX on PlannedSessionState {
  static PlannedSessionState fromDatabase(String? value) => switch (value) {
    'completed' => PlannedSessionState.completed,
    'rescheduled' => PlannedSessionState.rescheduled,
    'planned_rest' => PlannedSessionState.plannedRest,
    'skipped' => PlannedSessionState.skipped,
    _ => PlannedSessionState.scheduled,
  };

  String get label => switch (this) {
    PlannedSessionState.scheduled => 'Programada',
    PlannedSessionState.completed => 'Realizada',
    PlannedSessionState.rescheduled => 'Reprogramada',
    PlannedSessionState.plannedRest => 'Descanso planificado',
    PlannedSessionState.skipped => 'Omitida',
  };
}

class PlannedTrainingSession {
  const PlannedTrainingSession({
    required this.id,
    required this.dayId,
    required this.date,
    required this.state,
    this.originalDate,
  });

  final String id;
  final String dayId;
  final DateTime date;
  final PlannedSessionState state;
  final DateTime? originalDate;

  factory PlannedTrainingSession.fromJson(Map<String, dynamic> json) =>
      PlannedTrainingSession(
        id: json['id'] as String,
        dayId: json['routine_day_id'] as String? ?? '',
        date: DateTime.parse(json['scheduled_for'] as String),
        originalDate: json['original_scheduled_for'] is String
            ? DateTime.tryParse(json['original_scheduled_for'] as String)
            : null,
        state: PlannedSessionStateX.fromDatabase(json['state'] as String?),
      );
}

class TrainingSchedule {
  const TrainingSchedule(this.sessions);
  final List<PlannedTrainingSession> sessions;

  int get adherenceEligible => sessions
      .where((session) => session.state != PlannedSessionState.plannedRest)
      .length;

  int get adherenceCompleted => sessions
      .where(
        (session) =>
            session.state == PlannedSessionState.completed ||
            session.state == PlannedSessionState.plannedRest,
      )
      .length;

  /// Recovery is a planning guard, not a diagnosis. The caller supplies the
  /// dates with conflicting editorial recovery loads for the same member.
  bool canReschedule({
    required PlannedTrainingSession target,
    required DateTime nextDate,
    required Iterable<DateTime> conflictingRecoveryDates,
  }) {
    if (target.state == PlannedSessionState.completed ||
        target.state == PlannedSessionState.plannedRest) {
      return false;
    }
    final requested = _day(nextDate);
    if (requested.isBefore(_day(clock.now()))) return false;
    return conflictingRecoveryDates.every(
      (date) => _day(date).difference(requested).inDays.abs() > 1,
    );
  }

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
