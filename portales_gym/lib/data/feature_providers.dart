import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

export 'gym_calendar.dart';

import '../core/models/member_context.dart';
import '../core/errors/failure.dart';
import '../core/repositories/achievement_repository.dart';
import '../core/repositories/admin_nutrition_repository.dart';
import '../core/repositories/member_repository.dart';
import 'local/local_database.dart';
import 'providers.dart';
import 'repositories/supabase_achievement_repository.dart';
import 'repositories/supabase_admin_nutrition_repository.dart';
import 'repositories/supabase_member_repository.dart';
import 'repositories/machine_repository.dart';

final achievementRepositoryProvider = Provider<AchievementRepository>(
  (_) => SupabaseAchievementRepository(Supabase.instance.client),
);

final machineRepositoryProvider = Provider<MachineRepository>(
  (ref) => MachineRepository(Supabase.instance.client),
);

/// Administración nutricional del gimnasio (recetas habilitadas + política).
final adminNutritionRepositoryProvider = Provider<AdminNutritionRepository>(
  (ref) => SupabaseAdminNutritionRepository(Supabase.instance.client),
);

final clockProvider = Provider<Clock>((ref) => const Clock());
final localDatabaseProvider = Provider<LocalDatabase>((ref) {
  final db = LocalDatabase.defaults();
  ref.onDispose(() => unawaited(db.close()));
  return db;
});
final memberRepositoryProvider = Provider<MemberRepository>(
  (ref) => SupabaseMemberRepository(
    Supabase.instance.client,
    ref.watch(localDatabaseProvider),
    ref.watch(clockProvider),
  ),
);
final memberSyncProvider = Provider.autoDispose<void>((ref) {
  if (ref.watch(identidadSesionProvider).value == null) return;
  final repo = ref.watch(memberRepositoryProvider);
  unawaited(repo.synchronize());
  final timer = Timer.periodic(
    const Duration(seconds: 30),
    (_) => unawaited(repo.synchronize()),
  );
  ref.onDispose(timer.cancel);
});

final memberContextProvider = FutureProvider<MemberContext>((ref) async {
  final uid = await ref.watch(identidadSesionProvider.future);
  if (uid == null) throw const SesionNecesaria();
  final result = await ref.watch(memberRepositoryProvider).loadContext();
  final context = result.valorOnull;
  if (context == null) throw result.falloOnull!;
  if (context.id != uid) throw const SesionNecesaria();
  return context;
}, retry: (_, _) => null);
