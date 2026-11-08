/// Preferencias del socio; las horas se interpretan en la zona de su gimnasio.
class NotificationPreferences {
  const NotificationPreferences({
    this.enabled = false,
    this.notices = true,
    this.reminders = false,
    this.planReady = true,
    this.quietFrom = '22:00',
    this.quietTo = '07:00',
    this.reminderAt = '18:00',
    this.days = const [1, 3, 5],
  });

  final bool enabled, notices, reminders, planReady;
  final String? quietFrom, quietTo;
  final String reminderAt;
  final List<int> days;

  static bool validTime(String value) =>
      RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(value);

  bool get valid =>
      validTime(reminderAt) &&
      ((quietFrom == null && quietTo == null) ||
          (quietFrom != null &&
              quietTo != null &&
              validTime(quietFrom!) &&
              validTime(quietTo!) &&
              quietFrom != quietTo)) &&
      days.every((day) => day >= 1 && day <= 7) &&
      days.toSet().length == days.length &&
      (!reminders || days.isNotEmpty);

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'avisos': notices,
    'recordatorios': reminders,
    'plan_listo': planReady,
    'quiet_from': quietFrom,
    'quiet_to': quietTo,
    'reminder_at': reminderAt,
    'reminder_days': List<int>.of(days),
  };

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    final value = NotificationPreferences(
      enabled: json['enabled'] as bool,
      notices: json['avisos'] as bool,
      reminders: json['recordatorios'] as bool,
      planReady: json['plan_listo'] as bool,
      quietFrom: (json['quiet_from'] as String?)?.substring(0, 5),
      quietTo: (json['quiet_to'] as String?)?.substring(0, 5),
      reminderAt: (json['reminder_at'] as String).substring(0, 5),
      days: List<int>.unmodifiable((json['reminder_days'] as List).cast<int>()),
    );
    if (!value.valid) throw const FormatException('Invalid preferences');
    return value;
  }

  NotificationPreferences copyWith({
    bool? enabled,
    bool? notices,
    bool? reminders,
    bool? planReady,
    bool? quiet,
    String? quietFrom,
    String? quietTo,
    String? reminderAt,
    List<int>? days,
  }) => NotificationPreferences(
    enabled: enabled ?? this.enabled,
    notices: notices ?? this.notices,
    reminders: reminders ?? this.reminders,
    planReady: planReady ?? this.planReady,
    quietFrom: quiet == false
        ? null
        : quietFrom ?? this.quietFrom ?? (quiet == true ? '22:00' : null),
    quietTo: quiet == false
        ? null
        : quietTo ?? this.quietTo ?? (quiet == true ? '07:00' : null),
    reminderAt: reminderAt ?? this.reminderAt,
    days: List<int>.unmodifiable(days ?? this.days),
  );
}

/// A remote message never supplies a router URL. Only these three destinations
/// are accepted, and only for its currently signed-in recipient.
String? notificationDestination(Map<String, dynamic> data, String? userId) {
  if (userId == null || data['recipient'] != userId) return null;
  return switch (data['kind']) {
    'reminder' => '/rutinas',
    'plan' => '/inicio',
    'notice'
        when RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
        ).hasMatch(
          data['notice_id'] is String ? data['notice_id'] as String : '',
        ) =>
      '/avisos/${data['notice_id']}',
    _ => null,
  };
}
