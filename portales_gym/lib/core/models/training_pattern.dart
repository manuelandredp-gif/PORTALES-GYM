/// Programmatic movement patterns. These are editorial catalog tags, not a
/// diagnosis of anatomy or a measure of training effectiveness.
enum TrainingPattern {
  unknown,
  push,
  pullHorizontal,
  pullVertical,
  shoulder,
  shoulderAccessory,
  knee,
  kneeAccessory,
  hinge,
  hingeAccessory,
  core,
  coreAccessory,
  chestAccessory,
  rearDelts,
  hipAccessory,
  curl,
  tricepsAccessory,
  calf,
}

extension TrainingPatternX on TrainingPattern {
  static TrainingPattern fromCatalog(String value) => switch (value) {
    'push' => TrainingPattern.push,
    'pull_horizontal' => TrainingPattern.pullHorizontal,
    'pull_vertical' => TrainingPattern.pullVertical,
    'shoulder' => TrainingPattern.shoulder,
    'shoulder_accessory' => TrainingPattern.shoulderAccessory,
    'knee' => TrainingPattern.knee,
    'knee_accessory' => TrainingPattern.kneeAccessory,
    'hinge' => TrainingPattern.hinge,
    'hinge_accessory' => TrainingPattern.hingeAccessory,
    'core' => TrainingPattern.core,
    'core_accessory' => TrainingPattern.coreAccessory,
    'chest_accessory' => TrainingPattern.chestAccessory,
    'rear_delts' => TrainingPattern.rearDelts,
    'hip_accessory' => TrainingPattern.hipAccessory,
    'curl' => TrainingPattern.curl,
    'triceps_accessory' => TrainingPattern.tricepsAccessory,
    'calf' => TrainingPattern.calf,
    _ => TrainingPattern.unknown,
  };

  String get label => switch (this) {
    TrainingPattern.unknown => 'Sin clasificar',
    TrainingPattern.push => 'Empuje horizontal',
    TrainingPattern.pullHorizontal => 'Tirón horizontal',
    TrainingPattern.pullVertical => 'Tirón vertical',
    TrainingPattern.shoulder => 'Empuje de hombro',
    TrainingPattern.shoulderAccessory => 'Hombro accesorio',
    TrainingPattern.knee => 'Dominante de rodilla',
    TrainingPattern.kneeAccessory => 'Rodilla accesorio',
    TrainingPattern.hinge => 'Bisagra de cadera',
    TrainingPattern.hingeAccessory => 'Cadena posterior accesoria',
    TrainingPattern.core => 'Core',
    TrainingPattern.coreAccessory => 'Core accesorio',
    TrainingPattern.chestAccessory => 'Pecho accesorio',
    TrainingPattern.rearDelts => 'Deltoide posterior',
    TrainingPattern.hipAccessory => 'Cadera accesoria',
    TrainingPattern.curl => 'Flexión de codo',
    TrainingPattern.tricepsAccessory => 'Extensión de codo',
    TrainingPattern.calf => 'Pantorrilla',
  };

  Set<String> get indirectZones => switch (this) {
    TrainingPattern.push => const {'hombros', 'brazos'},
    TrainingPattern.pullHorizontal ||
    TrainingPattern.pullVertical => const {'hombros', 'brazos'},
    TrainingPattern.shoulder => const {'brazos'},
    _ => const {},
  };

  Set<String> get recoveryLoads => switch (this) {
    TrainingPattern.push ||
    TrainingPattern.shoulder ||
    TrainingPattern.shoulderAccessory ||
    TrainingPattern.chestAccessory ||
    TrainingPattern.tricepsAccessory => const {'upper_push'},
    TrainingPattern.pullHorizontal ||
    TrainingPattern.pullVertical ||
    TrainingPattern.rearDelts ||
    TrainingPattern.curl => const {'upper_pull'},
    TrainingPattern.knee ||
    TrainingPattern.kneeAccessory ||
    TrainingPattern.hinge ||
    TrainingPattern.hingeAccessory ||
    TrainingPattern.hipAccessory ||
    TrainingPattern.calf => const {'lower'},
    _ => const {},
  };

  bool get foundational => switch (this) {
    TrainingPattern.push ||
    TrainingPattern.pullHorizontal ||
    TrainingPattern.knee ||
    TrainingPattern.hinge => true,
    _ => false,
  };
}
