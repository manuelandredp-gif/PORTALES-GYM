class WorkoutSummary {
  const WorkoutSummary({
    required this.total,
    required this.thisMonth,
    this.fromCache = false,
  });
  final int total, thisMonth;
  final bool fromCache;
  factory WorkoutSummary.fromJson(
    Map<String, dynamic> json, {
    bool fromCache = false,
  }) {
    final total = json['total'], month = json['month'];
    if (total is! int || month is! int || total < 0 || month < 0) {
      throw const FormatException('Resumen de sesiones inválido');
    }
    return WorkoutSummary(total: total, thisMonth: month, fromCache: fromCache);
  }
  Map<String, Object?> toJson() => {'total': total, 'month': thisMonth};
}
