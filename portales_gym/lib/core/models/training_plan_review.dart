import 'onboarding_draft.dart';
import 'training.dart';
import 'training_week.dart';

/// Describes prescribed work, never completed work or a clinical assessment.
/// A catalog zone is not evidence that every muscle in that zone is trained.
class TrainingPlanReview {
  TrainingPlanReview(TrainingRoutine routine, OnboardingDraft? preferences) {
    final frequencies = <String, int>{};
    final volumes = <String, int>{};
    final zonesPerDay = <String, Set<String>>{};
    var unknown = 0;
    for (final day in routine.days) {
      final zones = <String>{};
      for (final item in day.items) {
        // These two seed movements are mobility/activation, not loaded pulling
        // or shoulder strength exercises. Do not count them as such.
        if (const ['base-scapula', 'base-wall-slide'].contains(item.sourceId)) {
          continue;
        }
        if (!zoneLabels.containsKey(item.zone)) {
          unknown++;
          continue;
        }
        if (item.sets <= 0 || item.reps <= 0) continue;
        zones.add(item.zone);
        volumes.update(
          item.zone,
          (n) => n + item.sets,
          ifAbsent: () => item.sets,
        );
      }
      for (final zone in zones) {
        frequencies.update(zone, (n) => n + 1, ifAbsent: () => 1);
      }
      zonesPerDay[day.id] = zones;
    }
    sessionsByZone = Map.unmodifiable(frequencies);
    setsByZone = Map.unmodifiable(volumes);
    unclassifiedItems = unknown;
    final week = TrainingWeek(routine, preferences);
    scheduleSuggested = week.suggested;
    final consecutive = <String>{};
    // Include Sunday → Monday because this is a repeating weekly schedule.
    for (var i = 0; i < 7; i++) {
      final first = week.slots[i].day;
      final second = week.slots[(i + 1) % 7].day;
      if (first == null || second == null) continue;
      consecutive.addAll(
        (zonesPerDay[first.id] ?? {})
            .intersection(zonesPerDay[second.id] ?? {})
            .where((zone) => zone != 'core'),
      );
    }
    consecutiveZones = Set.unmodifiable(consecutive);
  }

  static const zoneLabels = {
    'pecho': 'Pecho',
    'espalda': 'Espalda',
    'hombros': 'Hombros',
    'brazos': 'Brazos',
    'piernas': 'Piernas',
    'core': 'Core',
  };
  late final Map<String, int> sessionsByZone, setsByZone;
  late final int unclassifiedItems;
  late final bool scheduleSuggested;
  late final Set<String> consecutiveZones;

  // These broad regions identify obvious gaps only. They do not establish
  // complete coverage of quads, hamstrings, lats, etc.
  List<String> get lowFrequencyRegions => [
    for (final zone in const ['pecho', 'espalda', 'piernas'])
      if ((sessionsByZone[zone] ?? 0) < 2) zoneLabels[zone]!,
  ];
}
