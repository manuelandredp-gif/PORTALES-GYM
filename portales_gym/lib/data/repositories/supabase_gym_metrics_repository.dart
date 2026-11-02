import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/gym_dashboard.dart';
import '../../core/repositories/gym_metrics_repository.dart';
import 'rpc_failures.dart';

class SupabaseGymMetricsRepository implements GymMetricsRepository {
  SupabaseGymMetricsRepository(this.client);
  final SupabaseClient client;
  static const _fallback = 'Las métricas no están disponibles.';

  @override
  Future<Result<GymDashboard>> dashboard(int days) => _call(
    'admin_dashboard',
    {'p_days': days},
    (raw) => GymDashboard.fromJson(Map<String, dynamic>.from(raw as Map)),
  );

  @override
  Future<Result<RetentionRules>> saveRules(RetentionRules rules) {
    final problem = rules.problem();
    if (problem != null) return Future.value(Fallo(DatosInvalidos(problem)));
    return _call(
      'admin_save_retention_rules',
      {'p_rules': rules.toJson()},
      (raw) => RetentionRules.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
  }

  @override
  Future<Result<RetentionRules>> validateRulesAsOwner() => _call(
    'owner_validate_retention_rules',
    const {},
    (raw) => RetentionRules.fromJson(Map<String, dynamic>.from(raw as Map)),
  );

  Future<Result<T>> _call<T>(
    String name,
    Map<String, Object?> params,
    T Function(Object? raw) parse,
  ) async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) return const Fallo(SesionNecesaria());
    try {
      final raw = await client
          .rpc(name, params: params)
          .timeout(const Duration(seconds: 20));
      if (client.auth.currentUser?.id != uid) {
        return const Fallo(SesionNecesaria());
      }
      return Exito(parse(raw));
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
