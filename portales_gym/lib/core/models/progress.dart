/// Medidas corporales que acepta el servidor (`save_progress_measurement`).
/// Los rangos repiten los de la migración para avisar antes de enviar; el
/// servidor sigue siendo quien valida.
enum MeasurementKind {
  waist('waist_cm', 'Cintura', 'cm', 40, 250),
  hip('hip_cm', 'Cadera', 'cm', 40, 250),
  chest('chest_cm', 'Pecho', 'cm', 40, 250),
  arm('arm_cm', 'Brazo', 'cm', 10, 100),
  thigh('thigh_cm', 'Muslo', 'cm', 20, 150),
  bodyFat('body_fat_pct', 'Grasa corporal', '%', 2, 75);

  const MeasurementKind(this.key, this.label, this.unit, this.min, this.max);
  final String key, label, unit;
  final double min, max;

  /// Mensaje de validación local, o `null` si el valor es admisible.
  String? validate(double value) {
    if (!value.isFinite || value < min || value > max) {
      return '$label: entre ${_n(min)} y ${_n(max)} $unit.';
    }
    if ((value * 100).roundToDouble() != value * 100) {
      return '$label: máximo dos decimales.';
    }
    return null;
  }

  static String _n(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';
}

/// Una fila del historial de medidas de un día.
class BodyMeasurement {
  const BodyMeasurement({required this.measuredOn, required this.values});
  final DateTime measuredOn;
  final Map<MeasurementKind, double> values;

  factory BodyMeasurement.fromJson(Map<String, dynamic> json) {
    final values = <MeasurementKind, double>{};
    for (final kind in MeasurementKind.values) {
      final raw = json[kind.key];
      if (raw == null) continue;
      if (raw is! num) throw const FormatException('Medida no numérica');
      values[kind] = raw.toDouble();
    }
    return BodyMeasurement(
      measuredOn: DateTime.parse(json['measured_on'] as String),
      values: Map.unmodifiable(values),
    );
  }
}

/// Foto privada: solo se conoce su ruta; la imagen se pide con URL firmada.
class ProgressPhoto {
  const ProgressPhoto({
    required this.id,
    required this.takenOn,
    required this.storagePath,
  });
  final String id;
  final DateTime takenOn;
  final String storagePath;

  @override
  bool operator ==(Object other) =>
      other is ProgressPhoto &&
      other.id == id &&
      other.storagePath == storagePath;

  @override
  int get hashCode => Object.hash(id, storagePath);

  factory ProgressPhoto.fromJson(Map<String, dynamic> json) => ProgressPhoto(
    id: json['id'] as String,
    takenOn: DateTime.parse(json['taken_on'] as String),
    storagePath: json['storage_path'] as String,
  );
}

class ProgressSnapshot {
  const ProgressSnapshot({
    required this.measurements,
    required this.photos,
    required this.photoLimit,
    this.fromCache = false,
  });
  final List<BodyMeasurement> measurements;
  final List<ProgressPhoto> photos;
  final int photoLimit;

  /// `true` si se muestra la última copia guardada porque no hubo conexión.
  final bool fromCache;

  bool get photoLimitReached => photos.length >= photoLimit;

  factory ProgressSnapshot.fromJson(
    Map<String, dynamic> json, {
    bool fromCache = false,
  }) => ProgressSnapshot(
    measurements: List.unmodifiable(
      (json['measurements'] as List).map(
        (e) => BodyMeasurement.fromJson(Map<String, dynamic>.from(e as Map)),
      ),
    ),
    photos: List.unmodifiable(
      (json['photos'] as List).map(
        (e) => ProgressPhoto.fromJson(Map<String, dynamic>.from(e as Map)),
      ),
    ),
    photoLimit: (json['photo_limit'] as num).toInt(),
    fromCache: fromCache,
  );
}
