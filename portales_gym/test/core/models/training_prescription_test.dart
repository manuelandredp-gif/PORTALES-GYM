import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/core/models/onboarding_draft.dart';

void main() {
  test('conserva equipo, ficha, notas y explicación del plan remoto', () {
    final routine = TrainingRoutine.fromJson({
      'id': 'routine',
      'title': 'Propuesta',
      'source': 'plantilla',
      'prescription_context': {'summary': 'Vuelta progresiva tras una pausa.'},
      'routine_days': [
        {
          'id': 'day',
          'name': 'Cuerpo completo',
          'day_index': 1,
          'routine_items': [
            {
              'id': 'item',
              'exercise_id': 'ex',
              'sets': 2,
              'reps': 12,
              'target_weight_kg': 0,
              'notes': 'Carga por ajustar con el entrenador.',
              'exercises': {
                'name': 'Curl martillo',
                'equipment': 'mancuerna',
                'zone': 'brazos',
                'training_metadata': {
                  'library_id': 'hammer-curl',
                  'pattern': 'curl',
                },
              },
            },
          ],
        },
      ],
    });
    final item = routine.days.single.items.single;
    expect(item.equipment, 'mancuerna');
    expect(item.libraryId, 'hammer-curl');
    expect(item.pattern, 'curl');
    expect(item.notes, 'Carga por ajustar con el entrenador.');
    expect(item.weight, 0);
    expect(routine.prescriptionSummary, 'Vuelta progresiva tras una pausa.');
  });

  test('estado actual es independiente de experiencia y persiste sin valores inventados', () {
    final old = OnboardingDraft(answers: {'level': 'avanzado'});
    expect(old.validateStep(4), isNull);
    expect(old.text('training_status'), isEmpty);
    final current = old
        .change('training_status', 'returning')
        .change('session_minutes', '30');
    expect(current.validateStep(4), isNull);
    final restored = OnboardingDraft.fromJson(current.toJson());
    expect(restored.text('training_status'), 'returning');
    expect(restored.text('level'), 'avanzado');
    expect(
      current.change('training_status', 'superman').validateStep(4),
      isNotNull,
    );
    expect(current.change('session_minutes', '999').validateStep(4), isNotNull);
  });
}
