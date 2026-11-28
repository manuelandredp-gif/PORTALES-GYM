import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_controller.dart';

import '../support/preview_repositories.dart';

/// Catálogo guardado al instante; el servidor responde cuando la prueba quiere.
class _Repository extends PreviewNutritionRepository {
  _Repository(this.saved, this.server);
  final List<Recipe>? saved;
  final Result<List<Recipe>> server;
  final release = Completer<void>();
  int loads = 0;
  @override
  Future<List<Recipe>?> cachedCatalog() async => saved;
  @override
  Future<Result<List<Recipe>>> catalog() async {
    loads++;
    await release.future;
    return server;
  }
}

Future<ProviderContainer> _start(_Repository repository) async {
  final container = ProviderContainer(
    overrides: [
      identidadSesionProvider.overrideWith((_) => Stream.value('socio-1')),
      nutritionRepositoryProvider.overrideWithValue(repository),
    ],
  );
  addTearDown(container.dispose);
  container.listen(recipeCatalogProvider, (_, _) {});
  return container;
}

void main() {
  final saved = [previewPlan.meals.first.recipe];
  final fresh = [for (final meal in previewPlan.meals) meal.recipe];

  test('abre con el catálogo guardado y luego lo actualiza', () async {
    final repository = _Repository(saved, Exito(fresh));
    final container = await _start(repository);
    expect(await container.read(recipeCatalogProvider.future), saved);
    repository.release.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(repository.loads, 1);
    expect(container.read(recipeCatalogProvider).value, fresh);
  });

  test('sin conexión se queda con el catálogo guardado', () async {
    final repository = _Repository(saved, const Fallo(SinConexion()));
    final container = await _start(repository);
    expect(await container.read(recipeCatalogProvider.future), saved);
    repository.release.complete();
    await Future<void>.delayed(Duration.zero);
    expect(container.read(recipeCatalogProvider).value, saved);
  });

  test('sin catálogo guardado espera al servidor', () async {
    final repository = _Repository(null, Exito(fresh));
    final container = await _start(repository);
    repository.release.complete();
    expect(await container.read(recipeCatalogProvider.future), fresh);
  });
}
