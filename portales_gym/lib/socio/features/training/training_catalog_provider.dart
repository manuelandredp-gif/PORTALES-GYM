import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/training_catalog_exercise.dart';
import '../../../core/repositories/training_repository.dart';
import '../../../data/providers.dart';
import 'training_providers.dart';

final trainingCatalogRepositoryProvider = Provider<TrainingCatalogRepository?>((
  ref,
) {
  // Publicly bundled guides are also available with no connected backend.
  if (ref.watch(identidadSesionProvider).asData?.value == null) return null;
  final repository = ref.watch(trainingRepositoryProvider);
  return repository is TrainingCatalogRepository
      ? repository as TrainingCatalogRepository
      : null;
});

final trainingCatalogProvider =
    FutureProvider.autoDispose<List<TrainingCatalogExercise>>((ref) async {
      final repository = ref.watch(trainingCatalogRepositoryProvider);
      if (repository == null) return const [];
      final result = await repository.loadExerciseCatalog();
      if (result.falloOnull case final failure?) throw failure;
      return result.valorOnull!;
    }, retry: (_, _) => null);
