import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/training.dart';
import '../../../core/domain/services/training_schedule.dart';
import '../../../core/errors/failure.dart';
import '../../../core/repositories/training_repository.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/rpc_failures.dart';
import '../../../data/repositories/supabase_training_repository.dart';
import '../../../data/services/foreground_queue_retry.dart';

final trainingRepositoryProvider = Provider<TrainingRepository>((ref) {
  // .value conserva el gimnasio mientras se recarga; select evita
  // reconstruir el repositorio (y recargar cada pestaña) si no cambia.
  final member = ref.watch(
    memberContextProvider.select(
      (s) => (id: s.value?.id, gymId: s.value?.gymId),
    ),
  );
  final uid = ref.watch(identidadSesionProvider).asData?.value;
  final gymId = member.id == uid ? member.gymId : null;
  return SupabaseTrainingRepository(
    Supabase.instance.client,
    ref.watch(localDatabaseProvider),
    gymId: gymId,
    isCurrent: () => ref.mounted && gymId != null,
  );
});
final routineProvider = FutureProvider.autoDispose<TrainingRoutine?>((
  ref,
) async {
  final uid = await ref.watch(identidadSesionProvider.future);
  if (uid == null || !ref.mounted) throw const SesionNecesaria();
  final result = await ref.watch(trainingRepositoryProvider).loadRoutine();
  if (result.falloOnull != null) throw result.falloOnull!;
  return result.valorOnull;
}, retry: (_, _) => null);

final trainingCalendarProvider =
    FutureProvider.autoDispose<List<PlannedTrainingSession>>((ref) async {
      final member = await ref.watch(memberContextProvider.future);
      final today = gymToday(
        ref.read(clockProvider),
        timezone: member.gymTimezone,
      );
      final from = today.subtract(const Duration(days: 14));
      final rows = await Supabase.instance.client
          .from('training_calendar_entries')
          .select(
            'id,routine_day_id,scheduled_for,original_scheduled_for,state',
          )
          .eq('member_id', member.id)
          .eq('gym_id', member.gymId)
          // Acotado: sin esto la lista crece con cada programa publicado.
          .gte('scheduled_for', isoDay(from))
          .order('scheduled_for')
          .limit(120);
      return (rows as List)
          .map(
            (row) => PlannedTrainingSession.fromJson(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList(growable: false);
    }, retry: (_, _) => null);

/// Local session for a routine day, shared with the Today shortcut.
final workoutForDayProvider = FutureProvider.autoDispose
    .family<WorkoutLog?, String>((ref, dayId) async {
      final uid = await ref.watch(identidadSesionProvider.future);
      if (uid == null || !ref.mounted) throw const SesionNecesaria();
      final result = await ref
          .watch(trainingRepositoryProvider)
          .loadWorkout(dayId);
      if (result.falloOnull != null) throw result.falloOnull!;
      return result.valorOnull;
    }, retry: (_, _) => null);

final workoutHistoryProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final uid = await ref.watch(identidadSesionProvider.future);
      if (uid == null || !ref.mounted) throw const SesionNecesaria();
      final result = await ref.watch(trainingRepositoryProvider).history();
      if (result.falloOnull != null) throw result.falloOnull!;
      return result.valorOnull!;
    }, retry: (_, _) => null);
final recordsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((
  ref,
) async {
  final uid = await ref.watch(identidadSesionProvider.future);
  if (uid == null || !ref.mounted) throw const SesionNecesaria();
  final result = await ref.watch(trainingRepositoryProvider).records();
  if (result.falloOnull != null) throw result.falloOnull!;
  return result.valorOnull!;
}, retry: (_, _) => null);

/// Mientras la sesión está abierta, drena la cola al volver la conexión.
final workoutSyncProvider = Provider.autoDispose<void>((ref) {
  if (ref.watch(identidadSesionProvider).value == null) return;
  final repo = ref.watch(trainingRepositoryProvider);
  final retry = ForegroundQueueRetry(repo.synchronize);
  ref.onDispose(retry.dispose);
});
