enum WorkoutSyncIssue {
  offline,
  timeout,
  signIn,
  membership,
  access,
  invalid,
  closed,
  discarded,
  unavailable;

  bool get isTerminal => this == closed || this == discarded;

  bool get requiresManualRetry => this == access || this == invalid;
}

class PendingWorkoutSync {
  const PendingWorkoutSync({
    required this.id,
    this.dayId,
    this.startedAt,
    this.discarding = false,
    this.issue,
  });

  final String id;
  final String? dayId;
  final DateTime? startedAt;
  final bool discarding;
  final WorkoutSyncIssue? issue;
}
