import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/training.dart';
import '../../core/models/training_catalog_exercise.dart';
import '../../core/models/workout_sync.dart';
import '../../core/repositories/training_repository.dart';
import '../local/local_database.dart';

class SupabaseTrainingRepository
    implements TrainingRepository, TrainingCatalogRepository {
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
  Future<Result<List<TrainingCatalogExercise>>> loadExerciseCatalog() async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    List<TrainingCatalogExercise> decode(Map<String, dynamic> snapshot) =>
        (snapshot['rows'] as List)
            .cast<Map<String, dynamic>>()
            .map(TrainingCatalogExercise.fromJson)
            .toList(growable: false);
    const key = 'training-exercise-catalog';
    try {
      final rows = await client
          .rpc('get_my_training_catalog')
          .timeout(savedDataTimeout);
      if (_uid != uid) return const Fallo(SesionNecesaria());
      final snapshot = <String, dynamic>{'rows': rows};
      final exercises = decode(snapshot);
      await _cache(uid, key, snapshot);
      return _uid == uid ? Exito(exercises) : const Fallo(SesionNecesaria());
    } on PostgrestException catch (error) {
      return Fallo(_remoteFailure(error));
    } on TimeoutException {
      return _offline(uid, key, decode);
    } on http.ClientException {
      return _offline(uid, key, decode);
    } catch (_) {
      return const Fallo(FallaDesconocida());
    }
  }

  @override
  Future<Result<void>> addRoutineExercise({
    required String dayId,
    required String exerciseId,
  }) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      await client
          .rpc(
            'add_my_routine_exercise',
            params: {'p_day': dayId, 'p_exercise': exerciseId},
          )
          .timeout(requestTimeout);
      return _uid == uid ? Result.ok() : const Fallo(SesionNecesaria());
    } on PostgrestException catch (error) {
      return Fallo(
        error.code == '22023'
            ? DatosInvalidos(error.message)
            : _remoteFailure(error),
      );
    } catch (_) {
      return const Fallo(SinConexion());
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
      final row = await _workoutRow(uid, dayId);
      if (_uid != uid) return const Fallo(SesionNecesaria());
      return Exito(
        row == null || row['discarded'] == true
            ? null
            : WorkoutLog.fromJson(row),
      );
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    }
  }

  Future<Map<String, dynamic>?> _workoutRow(String uid, String dayId) async {
    final row = await database.read(_scope(uid), 'workout:$dayId');
    if (row != null || gymId == null) return row;
    final legacyRoutine = await database.read(uid, 'routine');
    if (legacyRoutine?['gym_id'] == gymId &&
        TrainingRoutine.fromJson(legacyRoutine!).days
            .any((day) => day.id == dayId)) {
      return database.read(uid, 'workout:$dayId');
    }
    return null;
  }

  static const _localClosed = DatosInvalidos(
    'La sesión ya se cerró en este dispositivo.',
  );

  @override
  Future<Result<void>> saveWorkout(WorkoutLog workout) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      final snapshot = workout.toJson();
      final result = await database.transaction<Result<void>>(() async {
        final current = await _workoutRow(uid, workout.dayId);
        if (_uid != uid) return const Fallo(SesionNecesaria());
        if (current?['id'] == workout.id) {
          if (current?['discarded'] == true) {
            return const Fallo(
              DatosInvalidos('La sesión ya se abandonó en este dispositivo.'),
            );
          }
          if (current?['finished_at'] != null) {
            return jsonEncode(snapshot) ==
                    jsonEncode(WorkoutLog.fromJson(current!).toJson())
                ? Result.ok()
                : const Fallo(_localClosed);
          }
        }
        await database.enqueue(
          _scope(uid),
          workout.id,
          'workout',
          {'p_member': uid, 'p_session': snapshot},
          cacheKey: 'workout:${workout.dayId}',
          cached: snapshot,
        );
        return Result.ok();
      });
      if (!result.esExito) return result;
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
      final result = await database.transaction<Result<void>>(() async {
        final current = await _workoutRow(uid, workout.dayId);
        if (_uid != uid) return const Fallo(SesionNecesaria());
        if (current != null && current['id'] != workout.id) {
          return const Fallo(
            DatosInvalidos(
              'Hay otra sesión guardada para este día. Vuelve a abrir el entrenamiento.',
            ),
          );
        }
        if (workout.finishedAt != null || current?['finished_at'] != null) {
          return const Fallo(_localClosed);
        }
        if (current?['discarded'] == true) return Result.ok();
        final discarded = {
          'id': workout.id,
          'routine_day_id': workout.dayId,
          'started_at': workout.startedAt.toUtc().toIso8601String(),
          'discarded': true,
        };
        // La marca local evita reabrir la sesión antes de confirmar el abandono remoto.
        await database.enqueue(
          _scope(uid),
          workout.id,
          'workout',
          {'p_member': uid, 'p_session': discarded},
          cacheKey: 'workout:${workout.dayId}',
          cached: {'id': workout.id, 'discarded': true},
        );
        return Result.ok();
      });
      if (!result.esExito) return result;
      unawaited(synchronize());
      return _uid == uid ? Result.ok() : const Fallo(SesionNecesaria());
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    }
  }

  @override
  Future<int> pendingCount() async => (await _pendingWorkouts(_uid)).length;

  @override
  Stream<List<PendingWorkoutSync>> watchPendingWorkouts() {
    final uid = _uid;
    return database.outboxChanges.asyncMap((_) => _pendingWorkouts(uid));
  }

  Iterable<String> _queueScopes(String uid) => [
    _scope(uid),
    if (gymId != null) uid,
  ];

  Future<List<PendingWorkoutSync>> _pendingWorkouts(String uid) async {
    if (uid.isEmpty || _uid != uid) return const [];
    final pending = <PendingWorkoutSync>[];
    for (final scope in _queueScopes(uid)) {
      for (final item in await database.pending(scope)) {
        if (item.kind != 'workout') continue;
        final session = item.payload['p_session'] as Map<String, dynamic>?;
        pending.add(
          PendingWorkoutSync(
            id: item.id,
            dayId: session?['routine_day_id'] as String?,
            startedAt: DateTime.tryParse('${session?['started_at']}'),
            discarding: session?['discarded'] == true,
            issue: _storedSyncIssue(item),
          ),
        );
      }
    }
    return _uid == uid ? pending : const [];
  }

  @override
  Future<void> synchronize({bool retryRejected = false}) async {
    final uid = _uid;
    if (uid.isEmpty) return;
    if (retryRejected) await _syncing;
    if (_uid != uid) return;
    await (_syncing ??= _drain(
      uid,
      retryRejected: retryRejected,
    ).whenComplete(() => _syncing = null));
  }

  WorkoutSyncIssue? _storedSyncIssue(PendingWrite item) => WorkoutSyncIssue
      .values
      .where((issue) => issue.name == item.syncError)
      .firstOrNull;

  WorkoutSyncIssue _workoutSyncIssue(PostgrestException error) =>
      MembresiaNoVigente.matches(error.code, error.message)
      ? WorkoutSyncIssue.membership
      : switch (error.code) {
          'PW001' => WorkoutSyncIssue.closed,
          'PW002' => WorkoutSyncIssue.discarded,
          '401' ||
          'PGRST301' ||
          'PGRST302' ||
          'PGRST303' => WorkoutSyncIssue.signIn,
          '403' || '42501' => WorkoutSyncIssue.access,
          '22023' ||
          '22P02' ||
          '22007' ||
          '22008' ||
          '23514' => WorkoutSyncIssue.invalid,
          '57014' || '504' => WorkoutSyncIssue.timeout,
          _ => WorkoutSyncIssue.unavailable,
        };

  Future<void> _drain(String uid, {required bool retryRejected}) async {
    final attempted = <(String, String, String)>{};
    try {
      while (_uid == uid) {
        var sent = false;
        for (final scope in _queueScopes(uid)) {
          final items = (await database.pending(scope))
              .where((x) => x.kind == 'workout')
              .toList();
          for (final item in items) {
            if (_uid != uid) return;
            final issue = _storedSyncIssue(item);
            if (issue?.isTerminal == true ||
                (!retryRejected && issue?.requiresManualRetry == true) ||
                !attempted.add((scope, item.id, jsonEncode(item.payload)))) {
              continue;
            }
            sent = true;
            WorkoutSyncIssue? failure;
            try {
              await client
                  .rpc('save_workout', params: item.payload)
                  .timeout(requestTimeout);
            } on PostgrestException catch (error) {
              failure = _workoutSyncIssue(error);
            } on TimeoutException {
              failure = WorkoutSyncIssue.timeout;
            } on http.ClientException {
              failure = WorkoutSyncIssue.offline;
            } catch (_) {
              failure = WorkoutSyncIssue.unavailable;
            }
            if (_uid != uid) return;
            if (failure == null) {
              await database.acknowledge(
                scope,
                item.id,
                expected: item.payload,
              );
            } else {
              await database.setSyncError(scope, item, failure.name);
              if (failure == WorkoutSyncIssue.offline ||
                  failure == WorkoutSyncIssue.timeout) {
                return;
              }
            }
          }
        }
        if (!sent) return;
      }
    } catch (_) {
      // Un fallo de SQLite deja los envíos en la cola para el próximo intento.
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
