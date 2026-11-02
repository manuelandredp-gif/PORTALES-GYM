import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/gym_notice.dart';
import '../../../core/repositories/notice_repository.dart';
import '../../../data/repositories/supabase_notice_repository.dart';

final adminNoticeRepositoryProvider = Provider<AdminNoticeRepository>(
  (_) => SupabaseAdminNoticeRepository(Supabase.instance.client),
);

final adminNoticeBoardProvider = FutureProvider.autoDispose<AdminNoticeBoard>((
  ref,
) async {
  final result = await ref.watch(adminNoticeRepositoryProvider).board();
  if (result.falloOnull != null) throw result.falloOnull!;
  return result.valorOnull!;
}, retry: (_, _) => null);
