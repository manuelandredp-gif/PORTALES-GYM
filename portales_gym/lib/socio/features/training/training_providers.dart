import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/training.dart';
import '../../../core/repositories/training_repository.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/supabase_training_repository.dart';

final trainingRepositoryProvider = Provider<TrainingRepository>(
  (ref) => SupabaseTrainingRepository(
    Supabase.instance.client,
    ref.watch(localDatabaseProvider),
  ),
);
final routineProvider = FutureProvider.autoDispose<TrainingRoutine?>((
  ref,
) async {
  ref.watch(sesionProvider);
  final result = await ref.watch(trainingRepositoryProvider).loadRoutine();
  if (result.falloOnull != null) throw result.falloOnull!;
  return result.valorOnull;
});
final workoutHistoryProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      ref.watch(sesionProvider);
      final result = await ref.watch(trainingRepositoryProvider).history();
      if (result.falloOnull != null) throw result.falloOnull!;
      return result.valorOnull!;
    });
final recordsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((
  ref,
) async {
  ref.watch(sesionProvider);
  final result = await ref.watch(trainingRepositoryProvider).records();
  if (result.falloOnull != null) throw result.falloOnull!;
  return result.valorOnull!;
});

/// Mientras la sesión está abierta, drena la cola al volver la conexión.
final workoutSyncProvider = Provider.autoDispose<void>((ref) {
  final repo = ref.watch(trainingRepositoryProvider);
  unawaited(repo.synchronize());
  final timer = Timer.periodic(
    const Duration(seconds: 30),
    (_) => unawaited(repo.synchronize()),
  );
  ref.onDispose(timer.cancel);
});
