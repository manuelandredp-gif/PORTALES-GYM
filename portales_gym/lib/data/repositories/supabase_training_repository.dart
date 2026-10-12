import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/training.dart';
import '../../core/repositories/training_repository.dart';
import '../local/local_database.dart';

class SupabaseTrainingRepository implements TrainingRepository {
  SupabaseTrainingRepository(this.client, this.database);
  final SupabaseClient client;
  final LocalDatabase database;
  bool _syncing = false;
  String get _uid => client.auth.currentUser?.id ?? '';
  @override
  Future<Result<TrainingRoutine?>> loadRoutine() async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      final value=await client.rpc('get_my_routine',params:{'p_member':uid});
      final row=value==null?null:Map<String,dynamic>.from(value as Map);
      if (_uid != uid) return const Fallo(SesionNecesaria());
      await database.write(uid, 'routine', row ?? {});
      return Exito(row == null ? null : TrainingRoutine.fromJson(row));
    } on PostgrestException {
      return const Fallo(SinConexion());
    } catch (_) {
      final row = await database.read(uid, 'routine');
      if (_uid != uid) return const Fallo(SesionNecesaria());
      return row == null
          ? const Fallo(SinConexion())
          : Exito(row.isEmpty ? null : TrainingRoutine.fromJson(row));
    }
  }

  @override
  Future<Result<void>> generateRoutine() async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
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
      final row = await database.read(uid, 'workout:$dayId');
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
        uid,
        workout.id,
        'workout',
        {'p_member': uid, 'p_session': workout.toJson()},
        cacheKey: 'workout:${workout.dayId}',
        cached: workout.toJson(),
      );
      unawaited(synchronize());
      return Result.ok();
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    }
  }

  @override
  Future<int> pendingCount() async =>
      (await database.pending(_uid)).where((x) => x.kind == 'workout').length;
  @override
  Future<void> synchronize() async {
    final uid = _uid;
    if (uid.isEmpty || _syncing) return;
    _syncing = true;
    try {
      while (_uid == uid) {
        final items = (await database.pending(uid))
            .where((x) => x.kind == 'workout')
            .toList();
        if (items.isEmpty) return;
        for (final item in items) {
          if (_uid != uid) return;
          await client
              .rpc('save_workout', params: item.payload)
              .timeout(const Duration(seconds: 12));
          if (_uid != uid) return;
          await database.acknowledge(uid, item.id, expected: item.payload);
        }
      }
    } catch (_) {
      /* La escritura permanece en disco para reintentar. */
    } finally {
      _syncing = false;
    }
  }

  Future<Result<List<Map<String, dynamic>>>> _list(
    String table,
    String key,
  ) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      final rows = await client
          .from(table)
          .select()
          .eq('member_id', uid)
          .order('created_at', ascending: false)
          .limit(100);
      if (_uid != uid) return const Fallo(SesionNecesaria());
      await database.write(uid, key, {'rows': rows});
      return Exito(rows);
    } catch (_) {
      final row = await database.read(uid, key);
      if (_uid != uid) return const Fallo(SesionNecesaria());
      return row == null
          ? const Fallo(SinConexion())
          : Exito((row['rows'] as List).cast<Map<String, dynamic>>());
    }
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> history() =>
      _list('workout_sessions', 'history');
  @override
  Future<Result<List<Map<String, dynamic>>>> records() =>
      _list('personal_records', 'records');
}
