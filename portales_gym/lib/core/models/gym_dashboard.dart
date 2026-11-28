enum RiskLevel {
  alto('Alto'),
  medio('Medio'),
  bajo('Bajo');

  const RiskLevel(this.label);
  final String label;
}

/// Reglas de riesgo del gimnasio. Siempre se muestran con su estado: una
/// propuesta no validada por el dueño nunca se presenta como aprobada.
class RetentionRules {
  const RetentionRules({
    required this.highDays,
    required this.mediumDays,
    required this.highAdherencePct,
    required this.mediumAdherencePct,
    required this.windowDays,
    required this.validatedByOwner,
    required this.isDefault,
  });
  final int highDays, mediumDays, highAdherencePct, mediumAdherencePct;
  final int windowDays;
  final bool validatedByOwner;

  /// Propuesta inicial de ARQUITECTURA §4.5, nunca guardada por el gimnasio.
  final bool isDefault;

  String get statusLabel => validatedByOwner
      ? 'Validadas por el dueño'
      : 'Pendientes de validación del dueño';

  /// Mismas restricciones que la tabla `gym_retention_rules`.
  String? problem() {
    if (mediumDays < 1 || highDays > 90 || mediumDays >= highDays) {
      return 'Los días para riesgo medio deben ser menores que los de riesgo alto (1 a 90).';
    }
    if (highAdherencePct < 0 ||
        mediumAdherencePct > 100 ||
        highAdherencePct >= mediumAdherencePct) {
      return 'La adherencia de riesgo alto debe ser menor que la de riesgo medio (0 a 100 %).';
    }
    if (![14, 28, 56].contains(windowDays)) {
      return 'El periodo de adherencia debe ser de 14, 28 o 56 días.';
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'high_days': highDays,
    'medium_days': mediumDays,
    'high_adherence_pct': highAdherencePct,
    'medium_adherence_pct': mediumAdherencePct,
    'window_days': windowDays,
  };

  factory RetentionRules.fromJson(Map<String, dynamic> json) => RetentionRules(
    highDays: (json['high_days'] as num).toInt(),
    mediumDays: (json['medium_days'] as num).toInt(),
    highAdherencePct: (json['high_adherence_pct'] as num).toInt(),
    mediumAdherencePct: (json['medium_adherence_pct'] as num).toInt(),
    windowDays: (json['window_days'] as num).toInt(),
    validatedByOwner: json['status'] == 'validada_por_dueno',
    isDefault: json['is_default'] == true,
  );
}

class DashboardKpis {
  const DashboardKpis({
    required this.activeMembers,
    required this.visitsToday,
    required this.avgAdherencePct,
    required this.membersWithPlan,
    required this.riskHigh,
    required this.riskMedium,
    required this.expiringIn7Days,
    required this.estimatedPresentNow,
  });
  final int activeMembers, visitsToday, membersWithPlan;

  /// `null` cuando ningún socio activo tiene días planificados.
  final int? avgAdherencePct;
  final int riskHigh, riskMedium, expiringIn7Days, estimatedPresentNow;

  factory DashboardKpis.fromJson(Map<String, dynamic> json) => DashboardKpis(
    activeMembers: _int(json['active_members']),
    visitsToday: _int(json['visits_today']),
    avgAdherencePct: (json['avg_adherence_pct'] as num?)?.toInt(),
    membersWithPlan: _int(json['members_with_plan']),
    riskHigh: _int(json['risk_high']),
    riskMedium: _int(json['risk_medium']),
    expiringIn7Days: _int(json['expiring_7_days']),
    estimatedPresentNow: _int(json['estimated_present_now']),
  );
}

class AttendanceDay {
  const AttendanceDay(this.day, this.visits, this.members);
  final DateTime day;
  final int visits, members;
}

/// Promedio de llegadas por día de semana (1 = lunes) y hora local.
class OccupancyCell {
  const OccupancyCell(this.weekday, this.hour, this.avgArrivals, this.level);
  final int weekday, hour;
  final double avgArrivals;

  /// Umbrales del MVP (`occupancyservice.js`): pico > 50, alta > 30.
  final String level;
}

class MemberRisk {
  const MemberRisk({
    required this.memberId,
    required this.fullName,
    required this.level,
    required this.daysSince,
    required this.visits,
    this.memberCode,
    this.lastVisit,
    this.planned,
    this.adherencePct,
  });
  final String memberId, fullName;
  final String? memberCode;
  final DateTime? lastVisit;
  final int daysSince, visits;
  final int? planned, adherencePct;
  final RiskLevel level;

  factory MemberRisk.fromJson(Map<String, dynamic> json) => MemberRisk(
    memberId: json['member_id'] as String,
    fullName: json['full_name'] as String,
    memberCode: json['member_code'] as String?,
    lastVisit: json['last_visit'] == null
        ? null
        : DateTime.parse(json['last_visit'] as String),
    daysSince: _int(json['days_since']),
    visits: _int(json['visits']),
    planned: (json['planned'] as num?)?.toInt(),
    adherencePct: (json['adherence_pct'] as num?)?.toInt(),
    level: RiskLevel.values.byName(json['level'] as String),
  );
}

class GymDashboard {
  const GymDashboard({
    required this.days,
    required this.today,
    required this.kpis,
    required this.attendance,
    required this.occupancy,
    required this.atRisk,
    required this.rules,
  });
  final int days;
  final DateTime today;
  final DashboardKpis kpis;
  final List<AttendanceDay> attendance;
  final List<OccupancyCell> occupancy;
  final List<MemberRisk> atRisk;
  final RetentionRules rules;

  factory GymDashboard.fromJson(Map<String, dynamic> json) => GymDashboard(
    days: _int(json['days']),
    today: DateTime.parse(json['today'] as String),
    kpis: DashboardKpis.fromJson(
      Map<String, dynamic>.from(json['kpis'] as Map),
    ),
    attendance: List.unmodifiable(
      (json['attendance'] as List).map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        return AttendanceDay(
          DateTime.parse(m['day'] as String),
          _int(m['visits']),
          _int(m['members']),
        );
      }),
    ),
    occupancy: List.unmodifiable(
      (json['occupancy'] as List).map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        return OccupancyCell(
          _int(m['weekday']),
          _int(m['hour']),
          (m['avg_arrivals'] as num).toDouble(),
          m['level'] as String,
        );
      }),
    ),
    atRisk: List.unmodifiable(
      (json['at_risk'] as List).map(
        (e) => MemberRisk.fromJson(Map<String, dynamic>.from(e as Map)),
      ),
    ),
    rules: RetentionRules.fromJson(
      Map<String, dynamic>.from(json['rules'] as Map),
    ),
  );
}

int _int(Object? raw) => (raw as num).toInt();
