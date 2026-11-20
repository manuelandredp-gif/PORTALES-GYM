import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/socio/features/training/mvp_example_catalog.dart';
import 'package:portales_gym/socio/features/training/exercise_library_index.dart';

void main() {
  test('conserva los ejemplos únicos de entrenamiento de la maqueta', () {
    final examples = MvpExampleCatalog.exercises;
    expect(examples, hasLength(26));
    expect(examples.map((e) => e.name).toSet(), hasLength(examples.length));
    expect(
      examples.map((e) => e.zone).toSet(),
      containsAll(['Pecho', 'Espalda', 'Hombros', 'Brazos', 'Core', 'Piernas']),
    );
    expect(examples.any((e) => e.name == 'Prensa de piernas'), isTrue);
    expect(examples.any((e) => e.name == 'Plancha'), isTrue);
  });

  test('cubre exactamente el catálogo MVP, sin fusionar gemelos', () {
    final source = File(
      '../Maqueta MVP del applicativo/project/data/gymdata.js',
    ).readAsStringSync();
    final catalog = RegExp(
      r'CATALOG:\s*\[(.*?)\]',
      dotAll: true,
    ).firstMatch(source)!.group(1)!;
    final names = RegExp("'([^']+)'")
        .allMatches(catalog)
        .map((m) => m.group(1)!)
        .toSet();
    expect(MvpExampleCatalog.exercises.map((e) => e.sourceName).toSet(), names);
    expect(MvpExampleCatalog.exercises.map((e) => e.id).toSet(), hasLength(26));
    for (final exercise in MvpExampleCatalog.exercises) {
      expect(exercise.muscles, isNotEmpty);
      expect(exercise.setup, isNotEmpty);
      expect(exercise.movement, isNotEmpty);
      expect(exercise.avoid, isNotEmpty);
      expect(exercise.source.scheme, 'https');
      expect(exercise.source.host, 'www.strengthlog.com');
    }
    expect(MvpExampleCatalog.byId('unknown'), isNull);
  });

  test('busca sin tildes, combina términos y filtra la zona', () {
    final index = ExerciseLibraryIndex();
    expect(
      index.search('triceps cuerda').single.id,
      'tricep-pushdown-with-rope',
    );
    expect(
      index.search('Incline Bench').single.name,
      'Press inclinado con barra',
    );
    expect(index.search('gemelos'), hasLength(2));
    expect(index.search('curl', zone: 'Piernas').single.id, 'seated-leg-curl');
    expect(index.search('curl', zone: 'Pecho'), isEmpty);
    expect(index.search('   '), hasLength(26));
  });
}
