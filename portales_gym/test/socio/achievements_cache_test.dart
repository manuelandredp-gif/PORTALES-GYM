import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/achievement.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/local/local_database.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/socio/features/achievements/achievement_provider.dart';

import '../support/achievement_catalog.dart';

/// El servidor responde cuando la prueba lo libera.
class _SlowRepository extends PreviewAchievementRepository {
  final release = Completer<void>();
  int refreshes = 0;
  @override
  Future<Result<List<AchievementStatus>>> refresh({
    required String memberId,
  }) async {
    refreshes++;
    await release.future;
    return super.refresh(memberId: memberId);
  }
}

void main() {
  test('Logros abre con lo guardado y luego lo actualiza', () async {
    final db = LocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = _SlowRepository();
    final container = ProviderContainer(
      overrides: [
        identidadSesionProvider.overrideWith((_) => Stream.value('socio-1')),
        memberContextProvider.overrideWith(
          (_) async => const MemberContext(
            id: 'socio-1',
            gymId: 'gym-1',
            name: 'Ana',
            email: 'ana@portales.test',
            role: 'socio',
          ),
        ),
        achievementRepositoryProvider.overrideWithValue(repository),
        localDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(container.dispose);
    container.listen(achievementsProvider, (_, _) {});

    // Primera vez: sin nada guardado, espera al servidor y guarda el resultado.
    final first = container.read(achievementsProvider.future);
    repository.release.complete();
    final fresh = await first;
    expect(fresh.unlocked, isNotEmpty);
    expect(await db.read('socio-1:gym-1', 'achievements'), isNotNull);

    // Segunda apertura: devuelve lo guardado sin esperar al servidor.
    final slow = _SlowRepository();
    final again = ProviderContainer(
      overrides: [
        identidadSesionProvider.overrideWith((_) => Stream.value('socio-1')),
        memberContextProvider.overrideWith(
          (_) async => const MemberContext(
            id: 'socio-1',
            gymId: 'gym-1',
            name: 'Ana',
            email: 'ana@portales.test',
            role: 'socio',
          ),
        ),
        achievementRepositoryProvider.overrideWithValue(slow),
        localDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(again.dispose);
    again.listen(achievementsProvider, (_, _) {});
    final cached = await again.read(achievementsProvider.future);
    expect(cached.unlocked.keys, fresh.unlocked.keys);
    expect(slow.refreshes, 1);
    slow.release.complete();
  });
}
