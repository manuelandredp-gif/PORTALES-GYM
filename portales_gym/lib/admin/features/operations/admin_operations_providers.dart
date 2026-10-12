import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../data/repositories/admin_operations_repository.dart';

final adminOperationsProvider = Provider<AdminOperationsRepository>(
  (ref) => AdminOperationsRepository(Supabase.instance.client),
);
final adminRowsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, table) async {
      final result = await ref.watch(adminOperationsProvider).list(table);
      if (result.falloOnull != null) throw result.falloOnull!;
      return result.valorOnull!;
    });
final adminMemberRowsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, ({String table, String member})>((
      ref,
      key,
    ) async {
      final result = await ref
          .watch(adminOperationsProvider)
          .list(key.table, memberId: key.member);
      if (result.falloOnull != null) throw result.falloOnull!;
      return result.valorOnull!;
    });
