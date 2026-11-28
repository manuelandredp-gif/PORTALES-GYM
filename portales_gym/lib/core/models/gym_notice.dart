enum NoticeType {
  aviso('Aviso'),
  evento('Evento'),
  clase('Clase');

  const NoticeType(this.label);
  final String label;

  static NoticeType parse(Object? raw) => NoticeType.values.firstWhere(
    (t) => t.name == raw,
    orElse: () => throw const FormatException('Tipo de aviso desconocido'),
  );
}

/// Audiencias del MVP (`noticeaudienceservice.js`).
enum NoticeSegment {
  todos('Todos los socios'),
  activos('Solo activos'),
  enRiesgo('En riesgo de baja');

  const NoticeSegment(this.label);
  final String label;

  String get wire => this == enRiesgo ? 'en_riesgo' : name;

  static NoticeSegment? parse(Object? raw) =>
      NoticeSegment.values.where((s) => s.wire == raw).firstOrNull;
}

/// Aviso, evento o clase visible para el socio.
class GymNotice {
  const GymNotice({
    required this.id,
    required this.type,
    required this.title,
    required this.publishAt,
    this.body,
    this.imageUrl,
    this.startsAt,
    this.endsAt,
    this.readAt,
    this.gymId,
  });
  final String id;

  /// Gimnasio dueño del aviso según el servidor; valida la copia local.
  final String? gymId;
  final NoticeType type;
  final String title;
  final String? body, imageUrl;
  final DateTime publishAt;
  final DateTime? startsAt, endsAt, readAt;

  bool get isRead => readAt != null;

  GymNotice markedRead(DateTime at) => GymNotice(
    id: id,
    type: type,
    title: title,
    publishAt: publishAt,
    body: body,
    imageUrl: imageUrl,
    startsAt: startsAt,
    endsAt: endsAt,
    readAt: readAt ?? at,
    gymId: gymId,
  );

  factory GymNotice.fromJson(Map<String, dynamic> json) => GymNotice(
    id: json['id'] as String,
    gymId: json['gym_id'] as String?,
    type: NoticeType.parse(json['type']),
    title: json['title'] as String,
    body: json['body'] as String?,
    imageUrl: _https(json['image_url']),
    publishAt: DateTime.parse(json['publish_at'] as String),
    startsAt: _date(json['starts_at']),
    endsAt: _date(json['ends_at']),
    readAt: _date(json['read_at']),
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'gym_id': gymId,
    'type': type.name,
    'title': title,
    'body': body,
    'image_url': imageUrl,
    'publish_at': publishAt.toIso8601String(),
    'starts_at': startsAt?.toIso8601String(),
    'ends_at': endsAt?.toIso8601String(),
    'read_at': readAt?.toIso8601String(),
  };
}

enum NoticeStatus {
  borrador('Borrador'),
  programado('Programado'),
  publicado('Publicado'),
  archivado('Archivado');

  const NoticeStatus(this.label);
  final String label;
}

/// Fila del panel: aviso + estado, audiencia y lecturas.
class AdminNotice {
  const AdminNotice({
    required this.notice,
    required this.status,
    required this.segment,
    required this.reads,
    required this.reach,
  });
  final GymNotice notice;
  final NoticeStatus status;

  /// `null` si el servidor guardó una audiencia que esta versión no conoce.
  final NoticeSegment? segment;
  final int reads, reach;

  /// Porcentaje entero de lectura; 0 si aún no llegó a nadie (MVP).
  int get readRatePct => reach == 0 ? 0 : (reads / reach * 100).round();

  factory AdminNotice.fromJson(Map<String, dynamic> json) => AdminNotice(
    notice: GymNotice.fromJson(json),
    status: NoticeStatus.values.byName(json['status'] as String),
    segment: NoticeSegment.parse(json['segment']),
    reads: (json['reads'] as num).toInt(),
    reach: (json['reach'] as num).toInt(),
  );
}

class AdminNoticeBoard {
  const AdminNoticeBoard({required this.notices, required this.audience});
  final List<AdminNotice> notices;
  final Map<NoticeSegment, int> audience;

  factory AdminNoticeBoard.fromJson(Map<String, dynamic> json) {
    final counts = Map<String, dynamic>.from(json['audience_counts'] as Map);
    return AdminNoticeBoard(
      notices: List.unmodifiable(
        (json['notices'] as List).map(
          (e) => AdminNotice.fromJson(Map<String, dynamic>.from(e as Map)),
        ),
      ),
      audience: {
        for (final s in NoticeSegment.values)
          s: (counts[s.wire] as num? ?? 0).toInt(),
      },
    );
  }
}

/// Datos editables de un aviso; el servidor valida de nuevo.
class NoticeDraft {
  const NoticeDraft({
    required this.type,
    required this.title,
    required this.segment,
    this.body,
    this.imageUrl,
    this.publishAt,
    this.startsAt,
    this.endsAt,
    this.isDraft = false,
  });
  final NoticeType type;
  final String title;
  final String? body, imageUrl;
  final NoticeSegment segment;

  /// `null` publica en cuanto se guarda.
  final DateTime? publishAt;
  final DateTime? startsAt, endsAt;
  final bool isDraft;

  /// Errores de forma, en el mismo orden que la validación del servidor.
  List<String> problems() => [
    if (title.trim().length < 3 || title.trim().length > 120)
      'El título debe tener entre 3 y 120 caracteres.',
    if ((body?.length ?? 0) > 4000) 'El texto supera 4000 caracteres.',
    if (imageUrl != null &&
        imageUrl!.trim().isNotEmpty &&
        _https(imageUrl!.trim()) == null)
      'La imagen debe ser un enlace https.',
    if (type != NoticeType.aviso && startsAt == null) 'Indica cuándo empieza.',
    if (endsAt != null &&
        (startsAt == null ||
            !endsAt!.isAfter(startsAt!) ||
            endsAt!.difference(startsAt!) > const Duration(days: 31)))
      'El fin debe ser posterior al inicio (máximo 31 días).',
  ];

  Map<String, Object?> toJson() => {
    'type': type.name,
    'title': title.trim(),
    'body': body?.trim().isEmpty ?? true ? null : body!.trim(),
    'image_url': imageUrl?.trim().isEmpty ?? true ? null : imageUrl!.trim(),
    'segment': segment.wire,
    'is_draft': isDraft,
    if (publishAt != null) 'publish_at': publishAt!.toUtc().toIso8601String(),
    'starts_at': startsAt?.toUtc().toIso8601String(),
    'ends_at': endsAt?.toUtc().toIso8601String(),
  };
}

DateTime? _date(Object? raw) =>
    raw == null ? null : DateTime.parse(raw as String);

/// Solo se muestran banners https; cualquier otro valor se ignora.
String? _https(Object? raw) {
  if (raw is! String) return null;
  final uri = Uri.tryParse(raw);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
      ? raw
      : null;
}
