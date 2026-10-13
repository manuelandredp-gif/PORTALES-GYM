/// Datos del socio y su acceso. La fecha se evalúa con el reloj inyectado.
class MemberContext {
  const MemberContext({
    required this.id,
    required this.gymId,
    required this.name,
    required this.email,
    required this.role,
    this.memberCode,
    this.phone,
    this.avatarUrl,
    this.birthDate,
    this.sex,
    this.onboardingDone = false,
    this.healthConsent = false,
    this.membershipEnd,
    this.membershipStart,
    this.membershipStatus,
    this.gymName = 'Portales Gym',
    this.gymSlug = 'portales',
    this.gymTimezone = 'America/Lima',
  });

  final String id, gymId, name, email, role, gymName, gymSlug, gymTimezone;
  final String? memberCode, phone, sex, membershipStatus, avatarUrl;
  final DateTime? birthDate, membershipEnd, membershipStart;
  final bool onboardingDone, healthConsent;

  bool get isStaff => role == 'admin' || role == 'owner';
  bool hasAccess(DateTime today) {
    if (isStaff || role == 'coach') return true;
    final day = DateTime(today.year, today.month, today.day);
    return const ['activa', 'por_vencer'].contains(membershipStatus) &&
        membershipStart != null &&
        !membershipStart!.isAfter(day) &&
        membershipEnd != null &&
        !membershipEnd!.isBefore(day);
  }

  factory MemberContext.fromJson(Map<String, dynamic> json) {
    final membership = json['membership'] as Map<String, dynamic>? ?? {};
    final gym = json['gym'] as Map<String, dynamic>? ?? {};
    return MemberContext(
      id: json['id'] as String,
      gymId: json['gym_id'] as String,
      name: json['full_name'] as String? ?? 'Socio',
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? 'socio',
      memberCode: json['member_code'] as String?,
      phone: json['phone'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      sex: json['sex'] as String?,
      birthDate: _date(json['birth_date']),
      onboardingDone: json['onboarding_done'] == true,
      healthConsent: json['consent_health_at'] != null,
      membershipStart: _date(membership['starts_on']),
      membershipEnd: _date(membership['ends_on']),
      membershipStatus: membership['status'] as String?,
      gymName: gym['name'] as String? ?? 'Portales Gym',
      gymSlug: gym['slug'] as String? ?? 'portales',
      gymTimezone: gym['timezone'] as String? ?? 'America/Lima',
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'gym_id': gymId,
    'full_name': name,
    'email': email,
    'role': role,
    'phone': phone,
    'avatar_url': avatarUrl,
    'sex': sex,
    'birth_date': birthDate?.toIso8601String(),
    'member_code': memberCode,
    'onboarding_done': onboardingDone,
    'consent_health_at': healthConsent ? 'accepted' : null,
    'gym': {'name': gymName, 'slug': gymSlug, 'timezone': gymTimezone},
    'membership': {
      'starts_on': membershipStart?.toIso8601String(),
      'ends_on': membershipEnd?.toIso8601String(),
      'status': membershipStatus,
    },
  };
}

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
