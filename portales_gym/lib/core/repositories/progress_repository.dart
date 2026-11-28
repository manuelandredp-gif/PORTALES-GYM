import 'dart:typed_data';

import '../errors/result.dart';
import '../models/progress.dart';

/// Medidas y fotos privadas del socio con sesión. El peso sigue en
/// `NutritionExtrasRepository.recordWeight`.
abstract interface class ProgressRepository {
  Future<Result<ProgressSnapshot>> load();
  Future<Result<ProgressSnapshot>> saveMeasurement(
    DateTime day,
    Map<MeasurementKind, double> values,
  );
  Future<Result<ProgressSnapshot>> deleteMeasurement(DateTime day);

  /// [bytes] ya comprimidos (PNG). Sube con la sesión del socio y registra.
  Future<Result<ProgressSnapshot>> addPhoto(Uint8List bytes, DateTime takenOn);
  Future<Result<void>> deletePhoto(ProgressPhoto photo);

  /// URLs firmadas de una hora para fotos propias, por id, en una sola
  /// petición. Las que no se pudieron firmar no aparecen.
  Future<Result<Map<String, String>>> photoUrls(List<ProgressPhoto> photos);
}
