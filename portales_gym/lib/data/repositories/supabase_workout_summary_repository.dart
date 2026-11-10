import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/workout_summary.dart';
import '../../core/repositories/workout_summary_repository.dart';
import '../local/local_database.dart';

typedef WorkoutSummaryScope = ({String memberId, String gymId});

/// Exact HEAD counts avoid mistaking the latest 100 history rows for a total.
class SupabaseWorkoutSummaryRepository implements WorkoutSummaryRepository {
  const SupabaseWorkoutSummaryRepository(
    this.client,
    this.database, {
    required this.currentScope,
    this.timeout = const Duration(seconds: 12),
  });
  final SupabaseClient client;
  final LocalDatabase database;
  final WorkoutSummaryScope? Function() currentScope;
  final Duration timeout;
  bool _current(WorkoutSummaryScope scope) =>
      currentScope() == scope && client.auth.currentUser?.id == scope.memberId;

  @override
  Future<Result<WorkoutSummary>> load(DateTime start, DateTime end) async {
    final scope = currentScope();
    if (scope == null || !_current(scope)) {
      return const Fallo(SesionNecesaria());
    }
    if (!start.isUtc || !end.isUtc || !end.isAfter(start)) {
      return const Fallo(DatosInvalidos('Periodo de entrenamiento inválido.'));
    }
    final cacheScope = '${scope.memberId}:${scope.gymId}';
    final key =
        'workout_summary:${start.toIso8601String()}:${end.toIso8601String()}';
    try {
      final query = client
          .from('workout_sessions')
          .count(CountOption.exact)
          .eq('member_id', scope.memberId)
          .eq('gym_id', scope.gymId)
          .not('finished_at', 'is', null);
      final counts = await Future.wait<int>([
        query.timeout(timeout),
        query
            .gte('finished_at', start.toIso8601String())
            .lt('finished_at', end.toIso8601String())
            .timeout(timeout),
      ]);
      if (!_current(scope)) return const Fallo(SesionNecesaria());
      final result = WorkoutSummary(total: counts[0], thisMonth: counts[1]);
      // A failed cache write must not hide valid online counts.
      try {
        await database.write(cacheScope, key, result.toJson());
      } catch (_) {
        return _current(scope) ? Exito(result) : const Fallo(SesionNecesaria());
      }
      return _current(scope) ? Exito(result) : const Fallo(SesionNecesaria());
    } on PostgrestException catch (e) {
      return [
            '401',
            '403',
            '42501',
            'PGRST301',
            'PGRST302',
            'PGRST303',
          ].contains(e.code)
          ? const Fallo(SesionNecesaria())
          : const Fallo(
              DatosInvalidos('No se pudieron consultar tus sesiones.'),
            );
    } on TimeoutException {
      return _offline(scope, cacheScope, key);
    } on http.ClientException {
      return _offline(scope, cacheScope, key);
    } catch (_) {
      return const Fallo(FallaDesconocida());
    }
  }

  Future<Result<WorkoutSummary>> _offline(
    WorkoutSummaryScope scope,
    String cacheScope,
    String key,
  ) async {
    if (!_current(scope)) return const Fallo(SesionNecesaria());
    try {
      final row = await database.read(cacheScope, key);
      if (!_current(scope)) return const Fallo(SesionNecesaria());
      return row == null
          ? const Fallo(SinConexion())
          : Exito(WorkoutSummary.fromJson(row, fromCache: true));
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    }
  }
}
