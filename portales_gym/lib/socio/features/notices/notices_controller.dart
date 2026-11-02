import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/models/gym_notice.dart';
import '../../../core/repositories/notice_repository.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/rpc_failures.dart';
import '../../../data/repositories/supabase_notice_repository.dart';

final noticeRepositoryProvider = Provider<NoticeRepository>(
  (ref) => SupabaseNoticeRepository(
    Supabase.instance.client,
    ref.watch(localDatabaseProvider),
    currentScope: () {
      final member = ref.read(memberContextProvider).value;
      return member == null
          ? null
          : (memberId: member.id, gymId: member.gymId);
    },
  ),
);

class NoticeFeed {
  const NoticeFeed({
    required this.notices,
    required this.fromCache,
    required this.scope,
  });
  final List<GymNotice> notices;

  /// Lista guardada en el teléfono porque no hubo conexión.
  final bool fromCache;

  /// Socio y gimnasio a los que pertenece esta lista.
  final MemberScope scope;

  int get unread => notices.where((n) => !n.isRead).length;

  GymNotice? byId(String id) => notices.where((n) => n.id == id).firstOrNull;
}

final myNoticesProvider =
    AsyncNotifierProvider.autoDispose<MyNoticesController, NoticeFeed>(
      MyNoticesController.new,
      retry: (_, _) => null,
    );

class MyNoticesController extends AsyncNotifier<NoticeFeed> {
  MemberScope? _current() {
    final member = ref.read(memberContextProvider).value;
    final uid = ref.read(identidadSesionProvider).value;
    return member == null || member.id != uid
        ? null
        : (memberId: member.id, gymId: member.gymId);
  }

  @override
  Future<NoticeFeed> build() async {
    final uid = await ref.watch(identidadSesionProvider.future);
    if (uid == null) throw const SesionNecesaria();
    final member = await ref.watch(memberContextProvider.future);
    if (!ref.mounted || member.id != uid) throw const SesionNecesaria();
    final scope = (memberId: member.id, gymId: member.gymId);
    final result = await ref.watch(noticeRepositoryProvider).myNotices();
    // Respuesta de un contexto invalidado (otra cuenta u otro gimnasio).
    if (!ref.mounted || _current() != scope) throw const SesionNecesaria();
    if (result.falloOnull != null) throw result.falloOnull!;
    final value = result.valorOnull!;
    return NoticeFeed(
      notices: value.notices,
      fromCache: value.fromCache,
      scope: scope,
    );
  }

  /// Marca como leído en el servidor y refleja el cambio solo si lo aceptó
  /// y el socio/gimnasio siguen siendo los de la lista mostrada.
  Future<Result<void>> markRead(String id) async {
    final feed = state.value;
    final notice = feed?.byId(id);
    if (feed == null || notice == null || notice.isRead) return Result.ok();
    if (feed.fromCache) return const Fallo(SinConexion());
    if (_current() != feed.scope) return const Fallo(SesionNecesaria());
    final result = await ref.read(noticeRepositoryProvider).markRead(id);
    if (!ref.mounted || _current() != feed.scope) {
      return const Fallo(SesionNecesaria());
    }
    final at = result.valorOnull;
    if (at == null) return Fallo(result.falloOnull!);
    final current = state.value;
    if (current != null && current.scope == feed.scope) {
      state = AsyncData(
        NoticeFeed(
          notices: [
            for (final n in current.notices) n.id == id ? n.markedRead(at) : n,
          ],
          fromCache: current.fromCache,
          scope: current.scope,
        ),
      );
    }
    return Result.ok();
  }
}
