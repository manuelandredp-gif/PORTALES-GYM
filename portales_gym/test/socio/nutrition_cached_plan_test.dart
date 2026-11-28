import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_controller.dart';

import '../support/preview_repositories.dart';

/// Devuelve un plan guardado al instante y deja la respuesta del servidor
/// pendiente hasta que la prueba la libera.
class _SlowServerRepository extends PreviewNutritionRepository {
  _SlowServerRepository(this.serverResult);
  final Result<NutritionPlan?> serverResult;
  final server = Completer<void>();
  int loads = 0;

  @override
  Future<NutritionPlan?> cachedPlan() async => previewPlan;

  @override
  Future<Result<NutritionPlan?>> loadPlan() async {
    loads++;
    await server.future;
    return serverResult;
  }
}

Future<ProviderContainer> _start(_SlowServerRepository repository) async {
  final container = ProviderContainer(
    overrides: [
      identidadSesionProvider.overrideWith((ref) => Stream.value('socio-1')),
      nutritionRepositoryProvider.overrideWithValue(repository),
    ],
  );
  addTearDown(container.dispose);
  container.listen(nutritionControllerProvider, (_, _) {});
  await container.read(nutritionControllerProvider.future);
  return container;
}

void main() {
  test(
    'muestra el plan guardado sin esperar al servidor y luego lo actualiza',
    () async {
      final repository = _SlowServerRepository(const Exito(null));
      final container = await _start(repository);

      expect(
        container.read(nutritionControllerProvider).value?.plan,
        previewPlan,
      );

      repository.server.complete();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(repository.loads, 1);
      expect(container.read(nutritionControllerProvider).value?.plan, isNull);
    },
  );

  test('si el servidor falla conserva el plan guardado', () async {
    final repository = _SlowServerRepository(const Fallo(SinConexion()));
    final container = await _start(repository);

    repository.server.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(repository.loads, 1);
    expect(
      container.read(nutritionControllerProvider).value?.plan,
      previewPlan,
    );
  });
}
