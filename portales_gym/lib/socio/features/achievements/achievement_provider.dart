import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/achievement.dart';
import '../../../core/repositories/achievement_repository.dart';
import '../../../data/feature_providers.dart';
import '../../../data/local/local_database.dart';
import '../../../data/providers.dart';

final achievementsProvider =
    AsyncNotifierProvider.autoDispose<
      AchievementsController,
      AchievementsState
    >(AchievementsController.new, retry: (_, _) => null);

class AchievementsState {
  const AchievementsState({
    required this.all,
    required this.unlocked,
    this.progress = const {},
    this.selectedCategory,
  });

  factory AchievementsState.fromStatuses(
    List<Achievement> all,
    List<AchievementStatus> statuses,
  ) => AchievementsState(
    all: all,
    unlocked: {for (final status in statuses) status.id: ?status.unlockedAt},
    progress: {for (final status in statuses) status.id: status.progress},
  );

  final List<Achievement> all;
  final Map<String, DateTime> unlocked;
  final Map<String, int> progress;
  final AchievementCategory? selectedCategory;

  int get totalUnlocked => unlocked.length;
  int get totalAvailable => all.length;
  double get overallProgress =>
      totalAvailable == 0 ? 0 : totalUnlocked / totalAvailable;

  (int, int) countFor(AchievementCategory category) {
    final inCategory = all.where((a) => a.category == category);
    return (
      inCategory.where((a) => unlocked.containsKey(a.id)).length,
      inCategory.length,
    );
  }

  List<AchievementProgress> get filtered => [
    for (final a in all)
      if (selectedCategory == null || a.category == selectedCategory)
        AchievementProgress(
          achievement: a,
          current: unlocked.containsKey(a.id)
              ? a.threshold
              : (progress[a.id] ?? 0),
          unlockedAt: unlocked[a.id],
        ),
  ];

  AchievementsState copyWith({AchievementCategory? Function()? category}) =>
      AchievementsState(
        all: all,
        unlocked: unlocked,
        progress: progress,
        selectedCategory: category != null ? category() : selectedCategory,
      );
}

class AchievementsController extends AsyncNotifier<AchievementsState> {
  @override
  Future<AchievementsState> build() async {
    final uid = await ref.watch(identidadSesionProvider.future);
    if (!ref.mounted) throw const SesionNecesaria();
    final member = await ref.watch(memberContextProvider.future);
    if (!ref.mounted) throw const SesionNecesaria();
    if (uid == null || member.id != uid) throw const SesionNecesaria();

    final repo = ref.watch(achievementRepositoryProvider);
    final database = ref.watch(localDatabaseProvider);
    final scope = '$uid:${member.gymId}';
    // Un caché ilegible no debe impedir cargar los logros desde el servidor.
    final saved = await database
        .read(scope, 'achievements')
        .catchError((Object _) => null);
    final cached = saved == null ? null : _fromCache(saved);
    if (cached != null) {
      unawaited(_refresh(repo, database, scope, uid));
      return cached;
    }
    final catalogFuture = repo.catalog();
    final statusesFuture = repo.refresh(memberId: uid);
    final catalog = await catalogFuture;
    final statuses = await statusesFuture;
    if (catalog.falloOnull case final failure?) throw failure;
    if (statuses.falloOnull case final failure?) throw failure;
    if (!ref.mounted || ref.read(identidadSesionProvider).value != uid) {
      throw const SesionNecesaria();
    }
    final fresh = AchievementsState.fromStatuses(
      catalog.valorOnull!,
      statuses.valorOnull!,
    );
    await database.write(scope, 'achievements', _toCache(fresh));
    return fresh;
  }

  Future<void> _refresh(
    AchievementRepository repo,
    LocalDatabase database,
    String scope,
    String uid,
  ) async {
    final catalogFuture = repo.catalog();
    final statusesFuture = repo.refresh(memberId: uid);
    final catalog = await catalogFuture;
    final statuses = await statusesFuture;
    if (!ref.mounted ||
        ref.read(identidadSesionProvider).value != uid ||
        catalog.falloOnull != null ||
        statuses.falloOnull != null) {
      return;
    }
    final fresh = AchievementsState.fromStatuses(
      catalog.valorOnull!,
      statuses.valorOnull!,
    );
    await database.write(scope, 'achievements', _toCache(fresh));
    if (ref.mounted) state = AsyncData(fresh);
  }

  Map<String, Object?> _toCache(AchievementsState value) => {
    'catalog': value.all
        .map(
          (a) => {
            'id': a.id,
            'category': a.category.name,
            'title': a.title,
            'description': a.description,
            'icon': a.icon,
            'difficulty': a.difficulty,
            'threshold': a.threshold,
            'metric': a.metric,
          },
        )
        .toList(),
    'statuses': value.progress.entries
        .map(
          (e) => {
            'achievement_key': e.key,
            'progress': e.value,
            'unlocked_on': value.unlocked[e.key]?.toIso8601String(),
          },
        )
        .toList(),
  };

  AchievementsState? _fromCache(Map<String, dynamic> value) {
    try {
      final all = (value['catalog'] as List)
          .map(
            (row) =>
                Achievement.fromJson(Map<String, dynamic>.from(row as Map)),
          )
          .toList();
      final statuses = (value['statuses'] as List)
          .map(
            (row) => AchievementStatus.fromJson(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList();
      return all.isEmpty ? null : AchievementsState.fromStatuses(all, statuses);
    } catch (_) {
      return null;
    }
  }

  void filterByCategory(AchievementCategory? category) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(category: () => category));
  }
}
