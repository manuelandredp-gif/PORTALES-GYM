import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tzdata;

import '../../../core/errors/failure.dart';
import '../../../core/models/workout_summary.dart';
import '../../../core/models/weight_trend.dart';
import '../../../core/repositories/workout_summary_repository.dart';
import '../../../data/repositories/supabase_workout_summary_repository.dart';
import '../../../data/providers.dart';
import '../../../data/feature_providers.dart';
import '../nutrition/nutrition_extras.dart';

final workoutSummaryRepositoryProvider = Provider<WorkoutSummaryRepository>(
  (ref) => SupabaseWorkoutSummaryRepository(
    Supabase.instance.client,
    ref.watch(localDatabaseProvider),
    currentScope: () {
      if (!ref.mounted) return null;
      final member = ref.read(memberContextProvider).value;
      final uid = ref.read(identidadSesionProvider).value;
      return member == null || uid != member.id
          ? null
          : (memberId: member.id, gymId: member.gymId);
    },
  ),
);

bool _zonesReady = false;
final workoutSummaryProvider = FutureProvider.autoDispose<WorkoutSummary>((
  ref,
) async {
  final uid = await ref.watch(identidadSesionProvider.future);
  if (!ref.mounted || uid == null) throw const SesionNecesaria();
  final member = await ref.watch(memberContextProvider.future);
  if (!ref.mounted || member.id != uid) throw const SesionNecesaria();
  if (!_zonesReady) {
    tzdata.initializeTimeZones();
    _zonesReady = true;
  }
  final zone = tz.getLocation(member.gymTimezone);
  final now = tz.TZDateTime.from(ref.watch(clockProvider).now(), zone);
  final start = tz.TZDateTime(zone, now.year, now.month, 1).toUtc();
  final end = tz.TZDateTime(zone, now.year, now.month + 1, 1).toUtc();
  final result = await ref
      .watch(workoutSummaryRepositoryProvider)
      .load(start, end);
  if (!ref.mounted ||
      ref.read(identidadSesionProvider).value != uid ||
      ref.read(memberContextProvider).value?.gymId != member.gymId) {
    throw const SesionNecesaria();
  }
  if (result.falloOnull != null) throw result.falloOnull!;
  return result.valorOnull!;
}, retry: (_, _) => null);

final weightTrendProvider = FutureProvider.autoDispose<WeightTrend>(
  (ref) async =>
      WeightTrend.fromRows(await ref.watch(weightHistoryProvider.future)),
  retry: (_, _) => null,
);
