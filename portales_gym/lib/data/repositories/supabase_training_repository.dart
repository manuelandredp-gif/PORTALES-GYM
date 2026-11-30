import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/training.dart';
import '../../core/repositories/training_repository.dart';
import '../local/local_database.dart';

class SupabaseTrainingRepository implements TrainingRepository {
  SupabaseTrainingRepository(
    this.client,
    this.database, {
    this.requestTimeout = const Duration(seconds: 12),
    this.savedDataTimeout = const Duration(seconds: 4),
    this.gymId,
    this.isCurrent,
  });
  final SupabaseClient client;
  final LocalDatabase database;
  final Duration requestTimeout;

  /// Espera máxima cuando ya hay datos guardados que mostrar.
  final Duration savedDataTimeout;
  final String? gymId;
  final bool Function()? isCurrent;
  Future<void>? _syncing;
  String get _uid =>
      isCurrent?.call() == false ? '' : client.auth.currentUser?.id ?? '';
  String _scope(String uid) => gymId == null ? uid : '$uid:$gymId';

  Failure _remoteFailure(PostgrestException error) =>
      MembresiaNoVigente.matches(error.code, error.message)
      ? const MembresiaNoVigente()
      : switch (error.code) {
          '42501' ||
          'PGRST301' ||
          'PGRST302' ||
          'PGRST303' => const SesionNecesaria(),
          'PGRST202' || 'PGRST205' => const DatosInvalidos(
            'El servicio de entrenamiento todavía no está habilitado en tu gimnasio.',
          ),
          _ => const DatosInvalidos(
            'No se pudo consultar tu entrenamiento. Inténtalo de nuevo.',
          ),
        };

  Future<void> _cache(
    String uid,
    String key,
    Map<String, Object?> value,
  ) async {
    try {
      await database.write(_scope(uid), key, value);
    } catch (_) {
      // A local disk failure must not hide a valid response from the server.
    }
  }

  Future<Result<T>> _offline<T>(
    String uid,
    String key,
    T Function(Map<String, dynamic>) decode,
  ) async {
    if (_uid != uid) return const Fallo(SesionNecesaria());
    try {
      var cached = await database.read(_scope(uid), key);
      // Legacy routines include their gym. Never reuse an unqualified private
      // cache under another gym, and never discard an unsent workout on upgrade.
      if (cached == null && gymId != null && key == 'routine') {
        final legacy = await database.read(uid, key);
        if (legacy?['gym_id'] == gymId) cached = legacy;
      }
      if (_uid != uid) return const Fallo(SesionNecesaria());
      if (cached == null) return Fallo<T>(const SinConexion());
      return Exito<T>(decode(cached));
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    }
  }

  @override
  Future<Result<TrainingRoutine?>> loadRoutine() async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    // Con una rutina guardada no se hace esperar 12 s a quien tiene mala señal.
    final saved = await database
        .read(_scope(uid), 'routine')
        .then((v) => v != null, onError: (_) => false);
    try {
      final value = await client
          .rpc('get_my_routine', params: {'p_member': uid})
          .timeout(saved ? savedDataTimeout : requestTimeout);
      final row = value == null
          ? null
          : Map<String, dynamic>.from(value as Map);
      if (_uid != uid) return const Fallo(SesionNecesaria());
      if (gymId != null && row != null && row['gym_id'] != gymId) {
        return const Fallo(SesionNecesaria());
      }
      final routine = row == null ? null : TrainingRoutine.fromJson(row);
      await _cache(uid, 'routine', row ?? {});
      if (_uid != uid) return const Fallo(SesionNecesaria());
      return Exito(routine);
    } on PostgrestException catch (error) {
      return Fallo(_remoteFailure(error));
    } on TimeoutException {
      return _offline(
        uid,
        'routine',
        (row) => row.isEmpty ? null : TrainingRoutine.fromJson(row),
      );
    } on http.ClientException {
      return _offline(
        uid,
        'routine',
        (row) => row.isEmpty ? null : TrainingRoutine.fromJson(row),
      );
    } catch (_) {
      return const Fallo(FallaDesconocida());
    }
  }

  @override
  Future<Result<void>> generateRoutine() async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      try {
        await client
            .rpc('generate_personalized_routine', params: {'p_member': uid})
            .timeout(const Duration(seconds: 20));
        return _uid == uid ? Result.ok() : const Fallo(SesionNecesaria());
      } on PostgrestException catch (error) {
        // Older servers retain their existing flow until the new RPC is deployed.
        if (error.code != 'PGRST202' && error.code != '42883') rethrow;
      }
      try {
        await client.functions
            .invoke('generar-rutina')
            .timeout(const Duration(seconds: 40));
      } on FunctionException catch (e) {
        if (e.status != 404 && e.status != 503) {
          return const Fallo(
            DatosInvalidos(
              'No se pudo preparar la rutina. Revisa tu acceso o consulta con el entrenador.',
            ),
          );
        }
        await client
            .rpc('generate_basic_routine', params: {'p_member': uid})
            .timeout(const Duration(seconds: 20));
      }
      return _uid == uid ? Result.ok() : const Fallo(SesionNecesaria());
    } on PostgrestException catch (e) {
      return Fallo(
        DatosInvalidos(
          e.code == '22023' ? e.message : 'No se pudo generar la rutina.',
        ),
      );
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  @override
  Future<Result<WorkoutLog?>> loadWorkout(String dayId) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      var row = await database.read(_scope(uid), 'workout:$dayId');
      if (row == null && gymId != null) {
        final legacyRoutine = await database.read(uid, 'routine');
        if (legacyRoutine?['gym_id'] == gymId &&
            TrainingRoutine.fromJson(legacyRoutine!).days
                .any((day) => day.id == dayId)) {
          row = await database.read(uid, 'workout:$dayId');
        }
      }
      if (_uid != uid) return const Fallo(SesionNecesaria());
      return Exito(row == null ? null : WorkoutLog.fromJson(row));
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    }
  }

  @override
  Future<Result<void>> saveWorkout(WorkoutLog workout) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      await database.enqueue(
        _scope(uid),
        workout.id,
        'workout',
        {'p_member': uid, 'p_session': workout.toJson()},
        cacheKey: 'workout:${workout.dayId}',
        cached: workout.toJson(),
      );
      unawaited(synchronize());
      return _uid == uid ? Result.ok() : const Fallo(SesionNecesaria());
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    }
  }

  @override
  Future<Result<void>> discardWorkout(WorkoutLog workout) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      // Mismo id en la cola: reemplaza la foto pendiente de la sesión.
      await database.discard(_scope(uid), workout.id, 'workout', {
        'p_member': uid,
        'p_session': {'id': workout.id, 'discarded': true},
      }, cacheKey: 'workout:${workout.dayId}');
      unawaited(synchronize());
      return _uid == uid ? Result.ok() : const Fallo(SesionNecesaria());
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    }
  }

  @override
  Future<int> pendingCount() async {
    final uid = _uid;
    if (uid.isEmpty) return 0;
    var count = (await database.pending(_scope(uid)))
        .where((x) => x.kind == 'workout')
        .length;
    if (gymId != null) {
      count += (await database.pending(uid))
          .where((x) => x.kind == 'workout')
          .length;
    }
    return _uid == uid ? count : 0;
  }

  @override
  Future<void> synchronize() {
    final uid = _uid;
    if (uid.isEmpty) return Future.value();
    return _syncing ??= _drain(uid).whenComplete(() => _syncing = null);
  }

  Future<void> _drain(String uid) async {
    final rejected = <String>{};
    try {
      while (_uid == uid) {
        var progressed = false;
        for (final scope in [_scope(uid), if (gymId != null) uid]) {
          final items = (await database.pending(scope))
              .where((x) => x.kind == 'workout')
              .toList();
          for (final item in items) {
            if (_uid != uid) return;
            if (rejected.contains('$scope/${item.id}')) continue;
            try {
              await client
                  .rpc('save_workout', params: item.payload)
                  .timeout(requestTimeout);
            } on PostgrestException {
              rejected.add('$scope/${item.id}');
              // Rechazado por el servidor: queda guardado para reintentar,
              // pero no bloquea a los entrenamientos que vienen detrás.
              continue;
            }
            if (_uid != uid) return;
            await database.acknowledge(scope, item.id, expected: item.payload);
            progressed = true;
          }
        }
        if (!progressed) return;
      }
    } catch (_) {
      /* La escritura permanece en disco para reintentar. */
    }
  }

  Future<Result<List<Map<String, dynamic>>>> _list(
    String table,
    String key, {
    String columns = '*',
  }) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      var query = client.from(table).select(columns).eq('member_id', uid);
      if (gymId != null) query = query.eq('gym_id', gymId!);
      final rows = await query
          .order('created_at', ascending: false)
          .limit(100)
          .timeout(requestTimeout);
      if (_uid != uid) return const Fallo(SesionNecesaria());
      await _cache(uid, key, {'rows': rows});
      if (_uid != uid) return const Fallo(SesionNecesaria());
      return Exito(rows);
    } on PostgrestException catch (error) {
      return Fallo(_remoteFailure(error));
    } on TimeoutException {
      return _offline(
        uid,
        key,
        (row) => (row['rows'] as List).cast<Map<String, dynamic>>(),
      );
    } on http.ClientException {
      return _offline(
        uid,
        key,
        (row) => (row['rows'] as List).cast<Map<String, dynamic>>(),
      );
    } catch (_) {
      return const Fallo(FallaDesconocida());
    }
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> history() async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      // This RPC deliberately returns only the signed-in member's sessions and
      // sets. It contains no progress photos or onboarding/health data.
      // Solo los últimos 90 días: el historial completo crece sin límite.
      final from = DateTime.now().subtract(const Duration(days: 90));
      final value = await client
          .rpc(
            'my_training_history',
            params: {'p_from': from.toIso8601String().substring(0, 10)},
          )
          .timeout(requestTimeout);
      if (_uid != uid) return const Fallo(SesionNecesaria());
      final rows = (value as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList(growable: false);
      await _cache(uid, 'history', {'rows': rows});
      return Exito(rows);
    } on PostgrestException catch (error) {
      // Existing installations can keep their read-only session list until
      // the Fase 5 migration has been applied; no data is exposed by fallback.
      if (error.code == 'PGRST202' || error.code == '42883') {
        return _list('workout_sessions', 'history');
      }
      return Fallo(_remoteFailure(error));
    } on TimeoutException {
      return _offline(
        uid,
        'history',
        (row) => (row['rows'] as List).cast<Map<String, dynamic>>(),
      );
    } on http.ClientException {
      return _offline(
        uid,
        'history',
        (row) => (row['rows'] as List).cast<Map<String, dynamic>>(),
      );
    } catch (_) {
      return const Fallo(FallaDesconocida());
    }
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> records() =>
      // El nombre del ejercicio no está en personal_records: se trae de exercises.
      _list(
        'personal_records',
        'records',
        columns: '*, exercise:exercises(name)',
      );
}
