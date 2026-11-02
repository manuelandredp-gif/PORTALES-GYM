import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/progress.dart';
import '../../core/repositories/progress_repository.dart';
import '../local/local_database.dart';
import 'rpc_failures.dart';

/// Escrituras por RPC validadas en servidor; fotos en el bucket privado
/// `progress-photos` con la sesión del socio y URLs firmadas de 1 hora.
class SupabaseProgressRepository implements ProgressRepository {
  SupabaseProgressRepository(this.client, this.database);
  final SupabaseClient client;
  final LocalDatabase database;
  static const _bucket = 'progress-photos';
  static const _timeout = Duration(seconds: 12);
  static const _fallback = 'Tu progreso no está disponible. Inténtalo de nuevo.';

  String? get _uid => client.auth.currentUser?.id;

  @override
  Future<Result<ProgressSnapshot>> load() async {
    final uid = _uid;
    final result = await _rpc('get_my_progress', const {});
    if (uid == null || result.falloOnull is! SinConexion) return result;
    try {
      final cached = await database.read(uid, 'progress');
      if (cached == null || _uid != uid) return result;
      return Exito(ProgressSnapshot.fromJson(cached, fromCache: true));
    } on FormatException {
      return result;
    } catch (_) {
      return result;
    }
  }

  @override
  Future<Result<ProgressSnapshot>> saveMeasurement(
    DateTime day,
    Map<MeasurementKind, double> values,
  ) => _rpc('save_progress_measurement', {
    'p_date': isoDay(day),
    'p_values': {for (final e in values.entries) e.key.key: e.value},
  });

  @override
  Future<Result<ProgressSnapshot>> deleteMeasurement(DateTime day) =>
      _rpc('delete_progress_measurement', {'p_date': isoDay(day)});

  @override
  Future<Result<ProgressSnapshot>> addPhoto(
    Uint8List bytes,
    DateTime takenOn,
  ) async {
    final uid = _uid;
    if (uid == null) return const Fallo(SesionNecesaria());
    final String path;
    try {
      final profile = await client
          .from('profiles')
          .select('gym_id')
          .eq('id', uid)
          .single()
          .timeout(_timeout);
      path = '${profile['gym_id']}/$uid/${const Uuid().v4()}.png';
      await client.storage
          .from(_bucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(contentType: 'image/png'),
          )
          .timeout(const Duration(seconds: 60));
    } on PostgrestException catch (error) {
      return Fallo(rpcFailure(error, fallback: _fallback));
    } on StorageException {
      return const Fallo(
        DatosInvalidos('No se pudo subir la foto. Revisa que pese menos de 2 MB.'),
      );
    } on Error {
      rethrow;
    } catch (_) {
      return const Fallo(SinConexion());
    }
    final result = await _rpc('register_progress_photo', {
      'p_taken_on': isoDay(takenOn),
      'p_path': path,
    });
    if (!result.esExito) {
      // Sin registro el archivo no aparecería en ningún sitio: se retira.
      try {
        await client.storage.from(_bucket).remove([path]).timeout(_timeout);
      } on StorageException {
        // La baja de cuenta barre la carpeta completa del socio.
      } on TimeoutException {
        // Idem: queda en la carpeta privada del propio socio.
      }
    }
    return result;
  }

  /// Borra primero el archivo: si después falla la RPC, la foto queda visible
  /// como "no disponible" y el socio puede reintentar; nunca un archivo oculto.
  @override
  Future<Result<void>> deletePhoto(ProgressPhoto photo) async {
    final uid = _uid;
    if (uid == null) return const Fallo(SesionNecesaria());
    try {
      await client.storage
          .from(_bucket)
          .remove([photo.storagePath])
          .timeout(_timeout);
      await client
          .rpc(
            'forget_progress_photo',
            params: {'p_member': uid, 'p_photo': photo.id},
          )
          .timeout(_timeout);
      return Result.ok();
    } on PostgrestException catch (error) {
      return Fallo(rpcFailure(error, fallback: _fallback));
    } on StorageException {
      return const Fallo(DatosInvalidos('No se pudo borrar la foto.'));
    } on Error {
      rethrow;
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  @override
  Future<Result<String>> photoUrl(ProgressPhoto photo) async {
    if (_uid == null) return const Fallo(SesionNecesaria());
    try {
      return Exito(
        await client.storage
            .from(_bucket)
            .createSignedUrl(photo.storagePath, 3600)
            .timeout(_timeout),
      );
    } on StorageException {
      return const Fallo(DatosInvalidos('Foto no disponible.'));
    } on Error {
      rethrow;
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  Future<Result<ProgressSnapshot>> _rpc(
    String name,
    Map<String, Object?> params,
  ) async {
    final uid = _uid;
    if (uid == null) return const Fallo(SesionNecesaria());
    try {
      final raw = await client
          .rpc(name, params: {'p_member': uid, ...params})
          .timeout(_timeout);
      if (_uid != uid) return const Fallo(SesionNecesaria());
      final json = Map<String, dynamic>.from(raw as Map);
      final snapshot = ProgressSnapshot.fromJson(json);
      try {
        await database.write(uid, 'progress', json);
      } catch (_) {
        // La caché solo sirve sin conexión; el dato del servidor ya es válido.
      }
      return Exito(snapshot);
    } on PostgrestException catch (error) {
      return Fallo(rpcFailure(error, fallback: _fallback));
    } on FormatException {
      return const Fallo(DatosInvalidos(_fallback));
    } on TypeError {
      return const Fallo(DatosInvalidos(_fallback));
    } on Error {
      rethrow;
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }
}
