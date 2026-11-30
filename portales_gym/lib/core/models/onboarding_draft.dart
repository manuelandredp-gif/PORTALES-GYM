import '../domain/services/nutrition_calculator.dart';

/// Borrador persistente. No asigna respuestas ficticias ni marca el cierre.
class OnboardingDraft {
  OnboardingDraft({this.step = 0, Map<String, Object?> answers = const {}})
    : answers = Map.unmodifiable(answers);
  final int step;
  final Map<String, Object?> answers;

  static const levels = {
    'principiante': 'Principiante',
    'intermedio': 'Intermedio',
    'avanzado': 'Avanzado',
  };
  static const trainingStatuses = {
    'starting': 'Estoy empezando o llevo tiempo sin entrenar',
    'returning': 'Estoy retomando después de una pausa',
    'consistent': 'Entreno fuerza de forma constante',
  };

  String? get trainingReadinessError {
    if (text('training_status').isNotEmpty &&
        !trainingStatuses.containsKey(text('training_status'))) {
      return 'Selecciona tu estado de entrenamiento actual.';
    }
    if (text('session_minutes').isNotEmpty &&
        !const ['30', '45', '60', '75'].contains(text('session_minutes'))) {
      return 'Selecciona el tiempo disponible por sesión.';
    }
    return null;
  }

  static const steps = [
    'Bienvenida',
    'Objetivo',
    'Tu cuerpo',
    'Entrenamiento',
    'Experiencia',
    'Días por semana',
    'Zonas',
    'Limitaciones',
    'Alimentación',
    'Despensa',
    'Preferencias y alergias',
    'Resumen',
    'Preparar el plan',
    'Listo',
  ];

  static const _simplifiedSteps = [0, 1, 2, 4, 5, 7, 8, 10, 11, 12, 13];
  bool get simplified => answers['simplified_onboarding'] == true;
  List<int> get visibleSteps => simplified
      ? _simplifiedSteps
      : List.generate(steps.length, (index) => index, growable: false);

  int adjacentStep(int delta) {
    final visible = visibleSteps;
    final index = visible.indexOf(step);
    return visible[(index + delta).clamp(0, visible.length - 2)];
  }

  String get suggestedTrainingMode {
    final days = number('days_per_week') ?? 0;
    if (days <= 3) return 'full_body';
    final usesSplit =
        days >= 5 &&
        text('level') != 'principiante' &&
        text('training_status') == 'consistent' &&
        (number('session_minutes') ?? 0) >= 45;
    return usesSplit ? 'ppl' : 'upper_lower';
  }

  String text(String key) => answers[key]?.toString() ?? '';
  double? number(String key) => double.tryParse(text(key).replaceAll(',', '.'));
  List<String> list(String key) {
    final value = answers[key];
    return value is List ? value.whereType<String>().toList() : [];
  }

  OnboardingDraft change(String key, Object? value) =>
      OnboardingDraft(step: step, answers: {...answers, key: value});
  OnboardingDraft atStep(int value) =>
      OnboardingDraft(step: value, answers: answers);

  String? validateStep(int index) => switch (index) {
    1 =>
      const [
            'grasa',
            'musculo',
            'mantener',
            'tonificar',
            'rendimiento',
            'salud',
          ].contains(text('goal'))
          ? null
          : 'Selecciona un objetivo.',
    2 => _bodyError(),
    3 =>
      const ['full_body', 'upper_lower', 'ppl'].contains(text('train_mode'))
          ? null
          : 'Selecciona cómo deseas entrenar.',
    4 =>
      const ['principiante', 'intermedio', 'avanzado'].contains(text('level'))
          ? trainingReadinessError
          : 'Selecciona tu experiencia.',
    5 => scheduleError ?? activityError,
    6 =>
      list('focus_zones').isNotEmpty &&
              list('focus_zones').every(
                const [
                  'pecho',
                  'espalda',
                  'hombros',
                  'brazos',
                  'core',
                  'piernas',
                ].contains,
              )
          ? null
          : 'Selecciona zonas válidas.',
    7 => switch (text('has_limitations')) {
      'false' => null,
      'true' =>
        text('limitations').trim().isEmpty
            ? 'Cuéntanos brevemente la lesión o el dolor.'
            : null,
      _ => 'Indica si tienes alguna lesión o dolor.',
    },
    8 =>
      const ['omnivora', 'vegetariana', 'vegana'].contains(text('diet_mode'))
          ? null
          : 'Selecciona tu estilo de alimentación.',
    9 =>
      answers['pantry_strict'] == true && list('pantry_food_ids').isEmpty
          ? 'Marca los ingredientes disponibles o desactiva la despensa estricta para preparar una lista de compras.'
          : null,
    10 =>
      answers['allergies_confirmed'] == true
          ? null
          : 'Confirma tus alergias o indica que no tienes.',
    _ => null,
  };

  String? validateAll() {
    for (final i in visibleSteps.where((index) => index <= 10)) {
      final error = validateStep(i);
      if (error != null) return error;
    }
    return null;
  }

  static const weekdays = {
    '1': 'Lunes',
    '2': 'Martes',
    '3': 'Miércoles',
    '4': 'Jueves',
    '5': 'Viernes',
    '6': 'Sábado',
    '7': 'Domingo',
  };
  Map<String, String> get trainingSchedule {
    final value = answers['training_schedule'];
    return value is Map
        ? {for (final e in value.entries) '${e.key}': '${e.value}'}
        : {};
  }

  String? get scheduleError {
    final days = number('days_per_week');
    if (!_range(days, 1, 7) || days != days!.roundToDouble()) {
      return 'Elige de 1 a 7 días.';
    }
    // Existing drafts remain resumable; new schedule selections opt into v2.
    if (answers['workflow_version'] != 2) return null;
    final schedule = trainingSchedule;
    if (schedule.length != days.toInt()) {
      return 'Selecciona exactamente ${days.toInt()} días en el calendario.';
    }
    if (schedule.entries.any(
      (e) =>
          !weekdays.containsKey(e.key) ||
          !['manana', 'tarde', 'noche'].contains(e.value),
    )) {
      return 'Elige mañana, tarde o noche para cada día.';
    }
    return null;
  }

  NutritionEstimate? get estimate {
    if (_bodyError() != null ||
        activityError != null ||
        answers['professional_review'] == true ||
        text('allergies').trim().isNotEmpty) {
      return null;
    }
    return NutritionCalculator.estimate(
      weightKg: number('weight_kg')!,
      heightCm: number('height_cm')!,
      age: number('age')!.toInt(),
      sex: text('sex'),
      activity: number('activity_factor') ?? 1.375,
      goal: text('goal'),
    );
  }

  /// Legacy drafts keep their values. New/reviewed drafts require a choice
  /// based on the whole day rather than an inferred gym frequency.
  String? get activityError =>
      answers['activity_choice_required'] == true &&
          (answers['activity_manual'] != true ||
              !NutritionCalculator.activityFactors.contains(
                number('activity_factor'),
              ))
      ? 'Elige tu actividad de todo el día para estimar tu energía.'
      : null;

  String? fieldError(String key) => switch (key) {
    'weight_kg' =>
      _range(number(key), 20, 400)
          ? null
          : 'Ingresa un peso entre 20 y 400 kg.',
    'height_cm' =>
      _range(number(key), 100, 250)
          ? null
          : 'Ingresa una altura entre 100 y 250 cm.',
    'age' =>
      _range(number(key), 14, 100) &&
              number(key) == number(key)!.roundToDouble()
          ? null
          : 'Ingresa una edad entera entre 14 y 100 años.',
    _ => null,
  };

  String? _bodyError() {
    if (!_range(number('weight_kg'), 20, 400)) {
      return 'El peso debe estar entre 20 y 400 kg.';
    }
    if (!_range(number('height_cm'), 100, 250)) {
      return 'La talla debe estar entre 100 y 250 cm.';
    }
    if (!_range(number('age'), 14, 100) ||
        number('age') != number('age')!.roundToDouble()) {
      return 'La edad debe ser un número entero entre 14 y 100 años.';
    }
    if (!const ['masculino', 'femenino'].contains(text('sex'))) {
      return 'Selecciona el dato para el cálculo metabólico.';
    }
    return null;
  }

  Map<String, Object?> toJson() => {'step': step, 'answers': answers};
  Map<String, Object?> get serverAnswers => {
    ...answers,
    if (simplified) ...{
      'train_mode': suggestedTrainingMode,
      // The existing RPC requires zones; all zones represent no preference.
      'focus_zones': const [
        'pecho',
        'espalda',
        'hombros',
        'brazos',
        'core',
        'piernas',
      ],
    },
    for (final key in ['weight_kg', 'height_cm'])
      if (number(key) != null) key: number(key),
    for (final key in ['age', 'days_per_week'])
      if (number(key) != null) key: number(key)!.toInt(),
  };
  factory OnboardingDraft.fromJson(Map<String, dynamic> json) =>
      OnboardingDraft(
        step: (json['step'] as num?)?.toInt().clamp(0, 13) ?? 0,
        answers: Map<String, Object?>.from(json['answers'] as Map? ?? {}),
      );
}

bool _range(double? value, double min, double max) =>
    value != null && value.isFinite && value >= min && value <= max;
