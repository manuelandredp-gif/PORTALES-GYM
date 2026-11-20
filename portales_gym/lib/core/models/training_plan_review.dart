import 'onboarding_draft.dart';
import 'training.dart';
import 'training_pattern.dart';
import 'training_week.dart';

/// Describes prescribed work, never completed work or a clinical assessment.
/// A catalog zone is not evidence that every muscle in that zone is trained.
class TrainingPlanReview {
  TrainingPlanReview(TrainingRoutine routine, OnboardingDraft? preferences) {
    final frequencies = <String, int>{};
    final volumes = <String, int>{};
    final zonesPerDay = <String, Set<String>>{};
    final patternsPerDay = <String, Set<TrainingPattern>>{};
    final recoveryPerDay = <String, Set<String>>{};
    final patternFrequency = <TrainingPattern, int>{};
    final patternVolume = <TrainingPattern, int>{};
    final overlapVolume = <String, int>{};
    final durations = <String, int>{};
    var unknown = 0;
    var unknownPatterns = 0;
    for (final day in routine.days) {
      final zones = <String>{};
      final patterns = <TrainingPattern>{};
      final recoveryLoads = <String>{};
      var validItems = 0;
      var seconds = warmupSeconds;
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
        validItems++;
        zones.add(item.zone);
        volumes.update(
          item.zone,
          (n) => n + item.sets,
          ifAbsent: () => item.sets,
        );
        final pattern = TrainingPatternX.fromCatalog(item.pattern);
        if (pattern == TrainingPattern.unknown) {
          unknownPatterns++;
        } else {
          patterns.add(pattern);
          recoveryLoads.addAll(pattern.recoveryLoads);
          patternVolume.update(
            pattern,
            (n) => n + item.sets,
            ifAbsent: () => item.sets,
          );
          for (final zone in pattern.indirectZones.where(
            (z) => z != item.zone,
          )) {
            overlapVolume.update(
              zone,
              (n) => n + item.sets,
              ifAbsent: () => item.sets,
            );
          }
        }
        seconds += item.sets * estimatedSetSeconds;
        seconds += (item.sets - 1) * item.restSeconds;
        seconds += transitionSeconds;
      }
      for (final zone in zones) {
        frequencies.update(zone, (n) => n + 1, ifAbsent: () => 1);
      }
      zonesPerDay[day.id] = zones;
      patternsPerDay[day.id] = patterns;
      recoveryPerDay[day.id] = recoveryLoads;
      durations[day.id] = validItems == 0 ? 0 : seconds;
    }
    for (final patterns in patternsPerDay.values) {
      for (final pattern in patterns) {
        patternFrequency.update(pattern, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    sessionsByZone = Map.unmodifiable(frequencies);
    setsByZone = Map.unmodifiable(volumes);
    sessionsByPattern = Map.unmodifiable(patternFrequency);
    setsByPattern = Map.unmodifiable(patternVolume);
    indirectSetsByZone = Map.unmodifiable(overlapVolume);
    estimatedSecondsByDay = Map.unmodifiable(durations);
    unclassifiedItems = unknown;
    unclassifiedPatterns = unknownPatterns;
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
    final consecutiveRecovery = <String>{};
    for (var i = 0; i < 7; i++) {
      final first = week.slots[i].day;
      final second = week.slots[(i + 1) % 7].day;
      if (first == null || second == null) continue;
      consecutiveRecovery.addAll(
        (recoveryPerDay[first.id] ?? {}).intersection(
          recoveryPerDay[second.id] ?? {},
        ),
      );
    }
    consecutiveRecoveryLoads = Set.unmodifiable(consecutiveRecovery);
  }

  static const warmupSeconds = 360;
  static const estimatedSetSeconds = 45;
  static const transitionSeconds = 75;

  static const zoneLabels = {
    'pecho': 'Pecho',
    'espalda': 'Espalda',
    'hombros': 'Hombros',
    'brazos': 'Brazos',
    'piernas': 'Piernas',
    'core': 'Core',
  };
  late final Map<String, int> sessionsByZone, setsByZone;
  late final Map<TrainingPattern, int> sessionsByPattern, setsByPattern;
  late final Map<String, int> indirectSetsByZone, estimatedSecondsByDay;
  late final int unclassifiedItems;
  late final int unclassifiedPatterns;
  late final bool scheduleSuggested;
  late final Set<String> consecutiveZones;
  late final Set<String> consecutiveRecoveryLoads;

  Map<String, int> get estimatedMinutesByDay => Map.unmodifiable({
    for (final entry in estimatedSecondsByDay.entries)
      entry.key: (entry.value / 60).ceil(),
  });

  List<TrainingPattern> get missingFoundationalPatterns {
    if (sessionsByPattern.isEmpty) return const [];
    return [
      for (final pattern in TrainingPattern.values)
        if (pattern.foundational && !sessionsByPattern.containsKey(pattern))
          pattern,
    ];
  }

  // These broad regions identify obvious gaps only. They do not establish
  // complete coverage of quads, hamstrings, lats, etc.
  List<String> get lowFrequencyRegions => [
    for (final zone in const ['pecho', 'espalda', 'piernas'])
      if ((sessionsByZone[zone] ?? 0) < 2) zoneLabels[zone]!,
  ];
}
