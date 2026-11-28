import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/gym_notice.dart';
import '../../core/repositories/notice_repository.dart';
import '../local/local_database.dart';
import 'rpc_failures.dart';

/// Avisos del socio: el servidor decide audiencia, programación y gimnasio.
/// Guarda la última lista en el ámbito `uid:gym_id` para mostrarla sin
/// conexión (§6.2) y solo la reutiliza si cada aviso es de ese gimnasio.
class SupabaseNoticeRepository implements NoticeRepository {
  SupabaseNoticeRepository(
    this.client,
    this.database, {
    required this.currentScope,
    this.timeout = const Duration(seconds: 12),
  });
  final SupabaseClient client;
  final LocalDatabase database;
  final MemberScope? Function() currentScope;
  final Duration timeout;
  static const _fallback =
      'Los avisos no están disponibles. Inténtalo de nuevo.';

  MemberScope? _scope() {
    final scope = currentScope();
    return scope != null && client.auth.currentUser?.id == scope.memberId
        ? scope
        : null;
  }

  bool _still(MemberScope scope) => _scope() == scope;

  static bool _sameGym(List<GymNotice> notices, MemberScope scope) =>
      notices.every((n) => n.gymId == scope.gymId);

  @override
  Future<Result<({List<GymNotice> notices, bool fromCache})>>
  myNotices() async {
    final scope = _scope();
    if (scope == null) return const Fallo(SesionNecesaria());
    try {
      final raw = await client
          .rpc('list_my_notices', params: {'p_member': scope.memberId})
          .timeout(timeout);
      if (!_still(scope)) return const Fallo(SesionNecesaria());
      final notices = _parse(raw as List);
      // Avisos de otro gimnasio: el contexto local caducó (traslado).
      if (!_sameGym(notices, scope)) return const Fallo(SesionNecesaria());
      try {
        await database.write('${scope.memberId}:${scope.gymId}', 'notices', {
          'gym_id': scope.gymId,
          'rows': [for (final n in notices) n.toJson()],
        });
      } catch (_) {
        // Solo afecta a la vista sin conexión.
      }
      return Exito((notices: notices, fromCache: false));
    } on PostgrestException catch (error) {
      return Fallo(rpcFailure(error, fallback: _fallback));
    } on FormatException {
      return const Fallo(DatosInvalidos(_fallback));
    } on TypeError {
      return const Fallo(DatosInvalidos(_fallback));
    } on Error {
      rethrow;
    } catch (_) {
      return _cached(scope);
    }
  }

  Future<Result<({List<GymNotice> notices, bool fromCache})>> _cached(
    MemberScope scope,
  ) async {
    try {
      final cached = await database.read(
        '${scope.memberId}:${scope.gymId}',
        'notices',
      );
      if (cached == null || cached['gym_id'] != scope.gymId || !_still(scope)) {
        return const Fallo(SinConexion());
      }
      final notices = _parse(cached['rows'] as List);
      if (!_sameGym(notices, scope)) return const Fallo(SinConexion());
      return Exito((notices: notices, fromCache: true));
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  @override
  Future<Result<DateTime>> markRead(String noticeId) async {
    final scope = _scope();
    if (scope == null) return const Fallo(SesionNecesaria());
    try {
      final raw = await client
          .rpc(
            'mark_notice_read',
            params: {'p_member': scope.memberId, 'p_notice': noticeId},
          )
          .timeout(timeout);
      if (!_still(scope)) return const Fallo(SesionNecesaria());
      return Exito(DateTime.parse(raw as String));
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

  static List<GymNotice> _parse(List rows) => List.unmodifiable(
    rows.map((e) => GymNotice.fromJson(Map<String, dynamic>.from(e as Map))),
  );
}

class SupabaseAdminNoticeRepository implements AdminNoticeRepository {
  SupabaseAdminNoticeRepository(this.client);
  final SupabaseClient client;
  static const _timeout = Duration(seconds: 15);
  static const _fallback = 'No se pudieron gestionar los avisos.';

  @override
  Future<Result<AdminNoticeBoard>> board() => _call(
    'admin_list_notices',
    const {},
    (raw) => AdminNoticeBoard.fromJson(Map<String, dynamic>.from(raw as Map)),
  );

  @override
  Future<Result<String>> save(String? id, NoticeDraft draft) {
    final problems = draft.problems();
    if (problems.isNotEmpty) {
      return Future.value(Fallo(DatosInvalidos(problems.first)));
    }
    return _call('admin_save_notice', {
      'p_id': id,
      'p_data': draft.toJson(),
    }, (raw) => raw as String);
  }

  @override
  Future<Result<void>> archive(String id) =>
      _call('admin_archive_notice', {'p_id': id}, (_) {});

  Future<Result<T>> _call<T>(
    String name,
    Map<String, Object?> params,
    T Function(Object? raw) parse,
  ) async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) return const Fallo(SesionNecesaria());
    try {
      final raw = await client.rpc(name, params: params).timeout(_timeout);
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
