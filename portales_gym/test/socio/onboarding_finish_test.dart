import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/onboarding_draft.dart';

/// Un borrador COMPLETO y válido (cubre los pasos que `validateAll` revisa).
OnboardingDraft _completo() => OnboardingDraft(
  answers: {
    'goal': 'musculo',
    'weight_kg': 80,
    'height_cm': 180,
    'age': 30,
    'sex': 'masculino',
    'train_mode': 'full_body',
    'level': 'intermedio',
    'days_per_week': 4,
    'focus_zones': ['pecho', 'espalda'],
    'diet_mode': 'omnivora',
    'allergies_confirmed': true,
    'has_limitations': 'false',
  },
);

void main() {
  group('Finalización del cuestionario (gate validateAll)', () {
    test('modo desconocido y zonas corruptas no se envían al servidor', () {
      expect(
        _completo().change('train_mode', 'gimnasio').validateAll(),
        isNotNull,
      );
      expect(
        _completo().change('focus_zones', 'piernas').validateAll(),
        isNotNull,
      );
      expect(
        _completo().change('focus_zones', ['zona-inexistente']).validateAll(),
        isNotNull,
      );
    });
    test('un borrador vacío NO puede finalizar', () {
      expect(OnboardingDraft().validateAll(), isNotNull);
    });

    test('un borrador completo y válido SÍ puede finalizar', () {
      expect(_completo().validateAll(), isNull);
    });

    test('falta un paso → no finaliza (p. ej. sin zonas de foco)', () {
      final sinZonas = OnboardingDraft(
        answers: {..._completo().answers, 'focus_zones': <String>[]},
      );
      expect(sinZonas.validateAll(), isNotNull);
    });

    test('alergias no confirmadas → no finaliza', () {
      final sinAlergias = OnboardingDraft(
        answers: {..._completo().answers, 'allergies_confirmed': false},
      );
      expect(sinAlergias.validateAll(), isNotNull);
    });

    test('edad fraccionaria → no finaliza', () {
      final edadRota = OnboardingDraft(
        answers: {..._completo().answers, 'age': 30.5},
      );
      expect(edadRota.validateAll(), isNotNull);
    });
  });
}
