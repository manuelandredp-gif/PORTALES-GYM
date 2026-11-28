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
///
/// Cada operación captura socio+gimnasio al empezar y descarta el resultado
/// si cambian durante una espera. La copia local vive en el ámbito
/// `uid:gym_id` y solo se reutiliza si su `gym_id` coincide.
class SupabaseProgressRepository implements ProgressRepository {
  SupabaseProgressRepository(
    this.client,
    this.database, {
    required this.currentScope,
    this.timeout = const Duration(seconds: 12),
  });
  final SupabaseClient client;
  final LocalDatabase database;
  final MemberScope? Function() currentScope;
  final Duration timeout;

  static const _bucket = 'progress-photos';
  static const _fallback =
      'Tu progreso no está disponible. Inténtalo de nuevo.';
  static const _pendingKey = 'progress_pending_photos';

  /// Rechazos con los que el servidor demuestra que no registró nada.
  static const _definitive = {'22023', '42501'};

  /// Contexto vigente: el socio cargado debe ser la sesión actual.
  MemberScope? _scope() {
    final scope = currentScope();
    final uid = client.auth.currentUser?.id;
    return scope != null && uid == scope.memberId ? scope : null;
  }

  bool _still(MemberScope scope) => _scope() == scope;

  String _cacheScope(MemberScope s) => '${s.memberId}:${s.gymId}';

  @override
  Future<Result<ProgressSnapshot>> load() async {
    final scope = _scope();
    if (scope == null) return const Fallo(SesionNecesaria());
    final call = await _rpc(scope, 'get_my_progress', const {});
    final snapshot = call.result.valorOnull;
    if (snapshot != null) return _reconcile(scope, snapshot);
    if (call.result.falloOnull is! SinConexion) return call.result;
    try {
      final cached = await database.read(_cacheScope(scope), 'progress');
      if (cached == null || cached['gym_id'] != scope.gymId || !_still(scope)) {
        return call.result;
      }
      return Exito(ProgressSnapshot.fromJson(cached, fromCache: true));
    } catch (_) {
      return call.result;
    }
  }

  /// Fotos subidas cuyo registro quedó incierto: la RPC es idempotente por
  /// ruta, así que se reintenta; solo un rechazo explícito retira el archivo.
  Future<Result<ProgressSnapshot>> _reconcile(
    MemberScope scope,
    ProgressSnapshot snapshot,
  ) async {
    final pending = await _pending(scope);
    if (pending.isEmpty) return Exito(snapshot);
    var latest = snapshot;
    for (final item in pending) {
      if (!_still(scope)) return const Fallo(SesionNecesaria());
      final path = item['path']!;
      if (latest.photos.any((p) => p.storagePath == path)) {
        await _dropPending(scope, path);
        continue;
      }
      final call = await _rpc(scope, 'register_progress_photo', {
        'p_taken_on': item['taken_on'],
        'p_path': path,
      });
      if (call.result.valorOnull case final registered?) {
        latest = registered;
        await _dropPending(scope, path);
      } else if (call.rejected && _still(scope)) {
        await _removeQuietly(path);
        await _dropPending(scope, path);
      }
    }
    return _still(scope) ? Exito(latest) : const Fallo(SesionNecesaria());
  }

  @override
  Future<Result<ProgressSnapshot>> saveMeasurement(
    DateTime day,
    Map<MeasurementKind, double> values,
  ) => _simple('save_progress_measurement', {
    'p_date': isoDay(day),
    'p_values': {for (final e in values.entries) e.key.key: e.value},
  });

  @override
  Future<Result<ProgressSnapshot>> deleteMeasurement(DateTime day) =>
      _simple('delete_progress_measurement', {'p_date': isoDay(day)});

  Future<Result<ProgressSnapshot>> _simple(
    String name,
    Map<String, Object?> params,
  ) async {
    final scope = _scope();
    if (scope == null) return const Fallo(SesionNecesaria());
    return (await _rpc(scope, name, params)).result;
  }

  @override
  Future<Result<ProgressSnapshot>> addPhoto(
    Uint8List bytes,
    DateTime takenOn,
  ) async {
    final scope = _scope();
    if (scope == null) return const Fallo(SesionNecesaria());
    final path = '${scope.gymId}/${scope.memberId}/${const Uuid().v4()}.webp';
    final day = isoDay(takenOn);
    // Se anota antes de subir: una subida o registro sin respuesta se
    // reconcilia después con la misma ruta, sin duplicar ni perder el archivo.
    try {
      await _addPending(scope, path, day);
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    }
    try {
      await client.storage
          .from(_bucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(contentType: 'image/webp'),
          )
          .timeout(const Duration(seconds: 60));
    } on StorageException {
      await _dropPending(scope, path);
      return const Fallo(
        DatosInvalidos(
          'No se pudo subir la foto. Revisa que pese menos de 2 MB.',
        ),
      );
    } on Error {
      rethrow;
    } catch (_) {
      return const Fallo(_uncertainPhoto);
    }
    if (!_still(scope)) return const Fallo(SesionNecesaria());
    final call = await _rpc(scope, 'register_progress_photo', {
      'p_taken_on': day,
      'p_path': path,
    });
    if (call.result.esExito) {
      await _dropPending(scope, path);
      return call.result;
    }
    if (call.rejected && _still(scope)) {
      // El servidor rechazó el registro: sin fila, el archivo quedaría oculto.
      await _removeQuietly(path);
      await _dropPending(scope, path);
      return call.result;
    }
    return call.result.falloOnull is SinConexion
        ? const Fallo(_uncertainPhoto)
        : call.result;
  }

  static const _uncertainPhoto = DatosInvalidos(
    'No pudimos confirmar si la foto quedó guardada. Se comprobará al volver a abrir tu progreso; no hace falta subirla otra vez.',
  );

  /// Borra primero el archivo: si después falla la RPC, la foto queda visible
  /// como "no disponible" y el socio puede reintentar; nunca un archivo oculto.
  @override
  Future<Result<void>> deletePhoto(ProgressPhoto photo) async {
    final scope = _scope();
    if (scope == null) return const Fallo(SesionNecesaria());
    if (!_owns(scope, photo)) return const Fallo(SesionNecesaria());
    try {
      await client.storage
          .from(_bucket)
          .remove([photo.storagePath])
          .timeout(timeout);
      if (!_still(scope)) return const Fallo(SesionNecesaria());
      await client
          .rpc(
            'forget_progress_photo',
            params: {'p_member': scope.memberId, 'p_photo': photo.id},
          )
          .timeout(timeout);
      return _still(scope) ? Result.ok() : const Fallo(SesionNecesaria());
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
  Future<Result<Map<String, String>>> photoUrls(
    List<ProgressPhoto> photos,
  ) async {
    final scope = _scope();
    if (scope == null || photos.any((photo) => !_owns(scope, photo))) {
      return const Fallo(SesionNecesaria());
    }
    if (photos.isEmpty) return const Exito({});
    try {
      final signed = await client.storage
          .from(_bucket)
          .createSignedUrlsResult([
            for (final photo in photos) photo.storagePath,
          ], 3600)
          .timeout(timeout);
      // El servidor responde una entrada por ruta, en el mismo orden.
      final urls = {
        for (var i = 0; i < photos.length && i < signed.length; i++)
          if (signed[i] case SignedUrlSuccess(:final signedUrl))
            photos[i].id: signedUrl,
      };
      // Una URL firmada de otra sesión o gimnasio no se entrega.
      return _still(scope) ? Exito(urls) : const Fallo(SesionNecesaria());
    } on StorageException {
      return const Fallo(DatosInvalidos('Fotos no disponibles.'));
    } on Error {
      rethrow;
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  bool _owns(MemberScope scope, ProgressPhoto photo) =>
      photo.storagePath.startsWith('${scope.gymId}/${scope.memberId}/');

  Future<({Result<ProgressSnapshot> result, bool rejected})> _rpc(
    MemberScope scope,
    String name,
    Map<String, Object?> params,
  ) async {
    try {
      final raw = await client
          .rpc(name, params: {'p_member': scope.memberId, ...params})
          .timeout(timeout);
      if (!_still(scope)) {
        return (
          result: const Fallo<ProgressSnapshot>(SesionNecesaria()),
          rejected: false,
        );
      }
      final json = Map<String, dynamic>.from(raw as Map);
      if (json['gym_id'] != scope.gymId) {
        // El servidor ya ubica al socio en otro gimnasio: el contexto caducó.
        return (
          result: const Fallo<ProgressSnapshot>(SesionNecesaria()),
          rejected: false,
        );
      }
      final snapshot = ProgressSnapshot.fromJson(json);
      try {
        await database.write(_cacheScope(scope), 'progress', json);
      } catch (_) {
        // La caché solo sirve sin conexión; el dato del servidor ya es válido.
      }
      return (result: Exito(snapshot), rejected: false);
    } on PostgrestException catch (error) {
      return (
        result: Fallo<ProgressSnapshot>(rpcFailure(error, fallback: _fallback)),
        rejected: _definitive.contains(error.code),
      );
    } on FormatException {
      return (
        result: const Fallo<ProgressSnapshot>(DatosInvalidos(_fallback)),
        rejected: false,
      );
    } on TypeError {
      return (
        result: const Fallo<ProgressSnapshot>(DatosInvalidos(_fallback)),
        rejected: false,
      );
    } on Error {
      rethrow;
    } catch (_) {
      // Timeout o red: el servidor pudo haber aplicado el cambio.
      return (
        result: const Fallo<ProgressSnapshot>(SinConexion()),
        rejected: false,
      );
    }
  }

  Future<void> _removeQuietly(String path) async {
    try {
      await client.storage.from(_bucket).remove([path]).timeout(timeout);
    } on StorageException {
      // La baja de cuenta barre la carpeta completa del socio.
    } on TimeoutException {
      // Idem: queda en la carpeta privada del propio socio.
    } on Exception {
      // Idem.
    }
  }

  Future<List<Map<String, String>>> _pending(MemberScope scope) async {
    try {
      final raw = await database.read(_cacheScope(scope), _pendingKey);
      return [
        for (final e in (raw?['items'] as List?) ?? const [])
          Map<String, String>.from(e as Map),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _addPending(MemberScope scope, String path, String day) =>
      database.transaction(() async {
        final items = await _pending(scope);
        await database.write(_cacheScope(scope), _pendingKey, {
          'items': [
            ...items,
            {'path': path, 'taken_on': day},
          ],
        });
      });

  Future<void> _dropPending(MemberScope scope, String path) async {
    try {
      await database.transaction(() async {
        final items = await _pending(scope);
        await database.write(_cacheScope(scope), _pendingKey, {
          'items': items.where((e) => e['path'] != path).toList(),
        });
      });
    } catch (_) {
      // Una entrada sobrante solo provoca un reintento idempotente.
    }
  }
}
