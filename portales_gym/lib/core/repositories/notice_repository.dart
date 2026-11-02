import '../errors/result.dart';
import '../models/gym_notice.dart';

/// Avisos visibles para el socio con sesión (el servidor filtra audiencia).
abstract interface class NoticeRepository {
  /// Si no hay conexión devuelve la última lista guardada con `fromCache`.
  Future<Result<({List<GymNotice> notices, bool fromCache})>> myNotices();
  Future<Result<DateTime>> markRead(String noticeId);
}

/// Publicación desde el panel (solo admin/owner; el servidor lo exige).
abstract interface class AdminNoticeRepository {
  Future<Result<AdminNoticeBoard>> board();
  Future<Result<String>> save(String? id, NoticeDraft draft);
  Future<Result<void>> archive(String id);
}
