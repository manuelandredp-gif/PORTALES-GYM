import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/models/gym_notice.dart';
import '../../../core/repositories/notice_repository.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/supabase_notice_repository.dart';

final noticeRepositoryProvider = Provider<NoticeRepository>(
  (ref) => SupabaseNoticeRepository(
    Supabase.instance.client,
    ref.watch(localDatabaseProvider),
  ),
);

class NoticeFeed {
  const NoticeFeed({required this.notices, required this.fromCache});
  final List<GymNotice> notices;

  /// Lista guardada en el teléfono porque no hubo conexión.
  final bool fromCache;

  int get unread => notices.where((n) => !n.isRead).length;

  GymNotice? byId(String id) => notices.where((n) => n.id == id).firstOrNull;
}

final myNoticesProvider =
    AsyncNotifierProvider.autoDispose<MyNoticesController, NoticeFeed>(
      MyNoticesController.new,
      retry: (_, _) => null,
    );

class MyNoticesController extends AsyncNotifier<NoticeFeed> {
  @override
  Future<NoticeFeed> build() async {
    final uid = await ref.watch(identidadSesionProvider.future);
    if (uid == null) throw const SesionNecesaria();
    final result = await ref.watch(noticeRepositoryProvider).myNotices();
    if (!ref.mounted || ref.read(identidadSesionProvider).value != uid) {
      throw const SesionNecesaria();
    }
    if (result.falloOnull != null) throw result.falloOnull!;
    final value = result.valorOnull!;
    return NoticeFeed(notices: value.notices, fromCache: value.fromCache);
  }

  /// Marca como leído en el servidor y refleja el cambio solo si lo aceptó.
  Future<Result<void>> markRead(String id) async {
    final feed = state.value;
    final notice = feed?.byId(id);
    if (feed == null || notice == null || notice.isRead) return Result.ok();
    if (feed.fromCache) return const Fallo(SinConexion());
    final result = await ref.read(noticeRepositoryProvider).markRead(id);
    final at = result.valorOnull;
    if (!ref.mounted) return const Fallo(SesionNecesaria());
    if (at == null) return Fallo(result.falloOnull!);
    final current = state.value;
    if (current != null) {
      state = AsyncData(
        NoticeFeed(
          notices: [
            for (final n in current.notices) n.id == id ? n.markedRead(at) : n,
          ],
          fromCache: current.fromCache,
        ),
      );
    }
    return Result.ok();
  }
}
