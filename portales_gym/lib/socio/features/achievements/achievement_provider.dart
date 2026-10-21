import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/achievement.dart';
import '../../../data/feature_providers.dart';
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
    final catalog = await repo.catalog();
    if (catalog.falloOnull case final failure?) throw failure;
    final statuses = await repo.refresh(memberId: uid);
    if (statuses.falloOnull case final failure?) throw failure;
    if (!ref.mounted || ref.read(identidadSesionProvider).value != uid) {
      throw const SesionNecesaria();
    }
    return AchievementsState.fromStatuses(
      catalog.valorOnull!,
      statuses.valorOnull!,
    );
  }

  void filterByCategory(AchievementCategory? category) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(category: () => category));
  }
}
