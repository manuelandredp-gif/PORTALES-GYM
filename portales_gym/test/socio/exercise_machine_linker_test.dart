import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/socio/features/training/exercise_machine_linker.dart';

TrainingItem _item(String name) => TrainingItem(
  id: 'id',
  exerciseId: 'eid',
  name: name,
  sets: 3,
  reps: 10,
  restSeconds: 90,
  instructions: '',
);

void main() {
  group('ExerciseMachineLinker', () {
    // ── Positive matches (6 confirmed exercises) ──

    test('links pectoral fly exercise to PORTALES-001', () {
      final link = ExerciseMachineLinker.link(
        _item('Aperturas de pecho en máquina'),
      );
      expect(link, isNotNull);
      expect(link!.machineCode, 'PORTALES-001');
      expect(link.exerciseSlug, 'pectoral-fly');
      expect(link.provisional, isFalse);
      expect(link.videoAsset, contains('pectoral-fly'));
      expect(link.photoAsset, contains('PORTALES-001-photo'));
    });

    test('links reverse fly exercise to PORTALES-001', () {
      final link = ExerciseMachineLinker.link(
        _item('Deltoides posterior en máquina'),
      );
      expect(link, isNotNull);
      expect(link!.machineCode, 'PORTALES-001');
      expect(link.exerciseSlug, 'reverse-fly');
      expect(link.photoAsset, contains('PORTALES-001-photo'));
    });

    test('links shoulder press to PORTALES-003', () {
      final link = ExerciseMachineLinker.link(
        _item('Press de hombros en máquina'),
      );
      expect(link, isNotNull);
      expect(link!.machineCode, 'PORTALES-003');
    });

    test('links hip abduction to PORTALES-005', () {
      final link = ExerciseMachineLinker.link(
        _item('Abducción de cadera en máquina'),
      );
      expect(link, isNotNull);
      expect(link!.machineCode, 'PORTALES-005');
      expect(link.exerciseSlug, 'hip-abduction');
    });

    test('links hip adduction to PORTALES-005', () {
      final link = ExerciseMachineLinker.link(
        _item('Aducción de cadera en máquina'),
      );
      expect(link, isNotNull);
      expect(link!.machineCode, 'PORTALES-005');
      expect(link.exerciseSlug, 'hip-adduction');
    });

    test('links biceps curl to PORTALES-006', () {
      final link = ExerciseMachineLinker.link(
        _item('Curl de bíceps en máquina'),
      );
      expect(link, isNotNull);
      expect(link!.machineCode, 'PORTALES-006');
    });

    // ── Null for unrecognized / no local machine ──

    test('returns null for unrecognized exercise', () {
      expect(ExerciseMachineLinker.link(_item('Prensa de piernas')), isNull);
    });

    test('returns null for bench press', () {
      expect(ExerciseMachineLinker.link(_item('Press de banca')), isNull);
    });

    // ── Animation populated ──

    test('animation is populated for linked exercises', () {
      final link = ExerciseMachineLinker.link(
        _item('Curl de bíceps en máquina'),
      );
      expect(link?.animation, isNotNull);
      expect(link!.animation!.primaryMuscles, contains('Bíceps'));
    });

    // ── Photo vs render distinction ──

    test('photoAsset and renderThumbnail are distinct paths', () {
      final link = ExerciseMachineLinker.link(
        _item('Aperturas de pecho en máquina'),
      );
      expect(link, isNotNull);
      expect(link!.photoAsset, contains('-photo.webp'));
      expect(link.renderThumbnail, isNot(contains('-photo')));
    });

    // ── ADVERSARIAL: ambiguous / free-weight variants → null ──

    test('apertura inversa matches reverse-fly, not pectoral-fly', () {
      final link = ExerciseMachineLinker.link(
        _item('Apertura inversa en máquina'),
      );
      expect(link, isNotNull);
      expect(link!.exerciseSlug, 'reverse-fly');
      expect(link.machineCode, 'PORTALES-001');
    });

    test('aperturas inversas matches reverse-fly', () {
      final link = ExerciseMachineLinker.link(
        _item('Aperturas inversas en máquina'),
      );
      expect(link, isNotNull);
      expect(link!.exerciseSlug, 'reverse-fly');
    });

    test('aperturas con mancuernas → null (free weight)', () {
      expect(
        ExerciseMachineLinker.link(_item('Aperturas con mancuernas')),
        isNull,
      );
    });

    test('apertura con mancuerna → null (free weight)', () {
      expect(
        ExerciseMachineLinker.link(_item('Apertura con mancuerna')),
        isNull,
      );
    });

    test('aperturas en cable → null (cable)', () {
      expect(ExerciseMachineLinker.link(_item('Aperturas en cable')), isNull);
    });

    test('apertura lateral → null (not pectoral fly)', () {
      expect(ExerciseMachineLinker.link(_item('Apertura lateral')), isNull);
    });

    test('curl de bíceps con mancuernas → null (free weight)', () {
      expect(
        ExerciseMachineLinker.link(_item('Curl de bíceps con mancuernas')),
        isNull,
      );
    });

    test('curl de bíceps con barra → null (free weight)', () {
      expect(
        ExerciseMachineLinker.link(_item('Curl de bíceps con barra')),
        isNull,
      );
    });

    test('curl de bíceps con barra EZ → null (free weight)', () {
      expect(
        ExerciseMachineLinker.link(_item('Curl de bíceps con barra EZ')),
        isNull,
      );
    });

    test('press militar con barra → null (free weight)', () {
      expect(
        ExerciseMachineLinker.link(_item('Press militar con barra')),
        isNull,
      );
    });

    test('press de hombro con mancuernas → null (free weight)', () {
      expect(
        ExerciseMachineLinker.link(_item('Press de hombro con mancuernas')),
        isNull,
      );
    });

    test('press militar (ambiguous, no keyword match) → null', () {
      expect(ExerciseMachineLinker.link(_item('Press militar')), isNull);
    });

    test('reverse fly con banda elástica → null (band)', () {
      expect(
        ExerciseMachineLinker.link(_item('Reverse fly con banda elástica')),
        isNull,
      );
    });

    test('curl de bíceps en polea → null (cable)', () {
      expect(
        ExerciseMachineLinker.link(_item('Curl de bíceps en polea')),
        isNull,
      );
    });

    test('sentadilla smith → null (smith machine, not PORTALES)', () {
      expect(ExerciseMachineLinker.link(_item('Sentadilla en Smith')), isNull);
    });

    for (final name in [
      'Aperturas',
      'Curl de bíceps',
      'Deltoides posterior',
      'Abducción de cadera',
      'Press de hombros',
      'Curl femoral en máquina',
      'Aperturas en máquina desconocida',
    ]) {
      test('ambiguous exercise $name has no invented equipment', () {
        expect(ExerciseMachineLinker.link(_item(name)), isNull);
      });
    }
  });
}
