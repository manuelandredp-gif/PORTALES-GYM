import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/admin/features/auth/rol_panel.dart';
import 'package:portales_gym/admin/features/nutrition/nutrition_admin_screen.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/design_system.dart';

import '../../../support/fake_admin_nutrition_repository.dart';

Widget _app(FakeAdminNutritionRepository fake, RolPanel rol) {
  return ProviderScope(
    overrides: [
      adminNutritionRepositoryProvider.overrideWithValue(fake),
      // El controlador observa la sesión; se estubea para no inicializar Supabase.
      identidadSesionProvider.overrideWith((ref) => Stream.value('admin-a')),
    ],
    child: MaterialApp(
      theme: TemaAdmin.oscuro,
      home: Scaffold(body: NutritionAdminScreen(rol: rol)),
    ),
  );
}

void main() {
  testWidgets('owner ve recetas y puede alternar una (llama al repo)', (
    tester,
  ) async {
    final fake = FakeAdminNutritionRepository();
    await tester.pumpWidget(_app(fake, RolPanel.admin));
    await tester.pumpAndSettle();

    expect(find.text('Avena con huevos'), findsOneWidget);
    expect(find.text('Pollo con arroz'), findsOneWidget);

    // Las dos recetas empiezan habilitadas → sus switches están en true y activos.
    final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
    expect(switches.length, 2);
    expect(
      switches.every((s) => s.onChanged != null),
      isTrue,
      reason: 'owner/admin puede editar',
    );

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(fake.toggles.single.recetaId, 'r1');
    expect(fake.toggles.single.habilitada, isFalse);
  });

  testWidgets('coach ve todo en solo lectura (switches deshabilitados)', (
    tester,
  ) async {
    final fake = FakeAdminNutritionRepository();
    await tester.pumpWidget(_app(fake, RolPanel.coach));
    await tester.pumpAndSettle();

    expect(find.textContaining('Solo lectura'), findsOneWidget);
    final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
    expect(switches.isNotEmpty, isTrue);
    expect(
      switches.every((s) => s.onChanged == null),
      isTrue,
      reason: 'coach no puede editar',
    );

    // Intentar tocar no debe llamar al repo.
    await tester.tap(find.byType(Switch).first, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(fake.toggles, isEmpty);
  });

  testWidgets('un fallo del backend al alternar muestra el error', (
    tester,
  ) async {
    final fake = FakeAdminNutritionRepository(
      falloEscritura: const DatosInvalidos(
        'No tienes permiso para esta operación.',
      ),
    );
    await tester.pumpWidget(_app(fake, RolPanel.admin));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('No tienes permiso'), findsOneWidget);
  });
}
