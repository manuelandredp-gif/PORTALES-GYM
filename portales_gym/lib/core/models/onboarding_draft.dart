/// Borrador persistente. No asigna respuestas ficticias ni marca el cierre.
class OnboardingDraft {
  OnboardingDraft({this.step = 0, Map<String, Object?> answers = const {}})
    : answers = Map.unmodifiable(answers);
  final int step;
  final Map<String, Object?> answers;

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
          ? null
          : 'Selecciona tu experiencia.',
    5 =>
      _range(number('days_per_week'), 2, 6) &&
              number('days_per_week') ==
                  number('days_per_week')!.roundToDouble()
          ? null
          : 'Selecciona de 2 a 6 días.',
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
    8 =>
      const ['omnivora', 'vegetariana', 'vegana'].contains(text('diet_mode'))
          ? null
          : 'Selecciona tu estilo de alimentación.',
    10 =>
      answers['allergies_confirmed'] == true
          ? null
          : 'Confirma tus alergias o indica que no tienes.',
    _ => null,
  };

  String? validateAll() {
    for (var i = 1; i <= 10; i++) {
      final error = validateStep(i);
      if (error != null) return error;
    }
    return null;
  }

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
