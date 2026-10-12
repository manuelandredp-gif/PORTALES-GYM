import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/admin/features/auth/admin_login_screen.dart';
import 'package:portales_gym/admin/features/socios/socios_screen.dart';
import 'package:portales_gym/core/models/socio_resumen.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/design_system.dart';

import '../../support/fake_auth_repository.dart';
import '../../support/fake_perfil_repository.dart';
import '../../support/fake_socios_repository.dart';

/// Misma auditoría de accesibilidad del proyecto, aplicada a las pantallas del
/// panel admin (regla: cada pantalla nueva es accesible). El llamador arma el
/// `ProviderScope` con sus propios overrides y aquí solo se corren las guías.
Future<void> _auditarGuias(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
}

void main() {
  testWidgets('AdminLoginScreen accesible', (tester) async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          perfilRepositoryProvider.overrideWithValue(FakePerfilRepository()),
        ],
        child: MaterialApp(
          theme: TemaAdmin.oscuro,
          home: const AdminLoginScreen(),
        ),
      ),
    );
    await _auditarGuias(tester);
    handle.dispose();
  });

  testWidgets('SociosScreen accesible', (tester) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sociosRepositoryProvider.overrideWithValue(
            FakeSociosRepository(
              resultado: FakeSociosRepository.pagina(const [
                SocioResumen(
                  id: '1',
                  nombreCompleto: 'Diego Mamani',
                  codigo: 'PG-001',
                ),
              ]),
            ),
          ),
        ],
        // SociosScreen es un panel: necesita un Scaffold alrededor (el del shell).
        child: MaterialApp(
          theme: TemaAdmin.oscuro,
          home: const Scaffold(body: SociosScreen()),
        ),
      ),
    );
    await _auditarGuias(tester);
    handle.dispose();
  });
}
