import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/auth/presentation/login_screen.dart';
import 'package:portales_gym/socio/features/auth/presentation/nueva_clave_screen.dart';
import 'package:portales_gym/socio/features/auth/presentation/recuperar_clave_screen.dart';
import 'package:portales_gym/socio/features/access/welcome_screen.dart';
import 'package:portales_gym/data/supabase/supabase_init.dart';

import '../../../support/fake_auth_repository.dart';
import '../../../support/layout_previews.dart';

/// Misma auditoría que la pantalla de arranque, aplicada a las pantallas nuevas
/// de la Fase II.4 (regla del proyecto: cada pantalla nueva es accesible).
Future<void> _auditar(WidgetTester tester, Widget pantalla) async {
  final fake = FakeAuthRepository(correoActual: 'diego@portales.test');
  addTearDown(fake.dispose);
  final handle = tester.ensureSemantics();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(fake),
        estadoConexionProvider.overrideWith(
          (ref) async => EstadoConexion.sinConfigurar,
        ),
      ],
      child: MaterialApp(theme: TemaSocio.oscuro, home: pantalla),
    ),
  );
  await tester.pump();

  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  handle.dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadPreviewFonts);
  testWidgets(
    'LoginScreen accesible',
    (t) async => _auditar(t, const LoginScreen()),
  );
  testWidgets(
    'RecuperarClaveScreen accesible',
    (t) async => _auditar(t, const RecuperarClaveScreen()),
  );
  testWidgets(
    'NuevaClaveScreen accesible',
    (t) async => _auditar(t, const NuevaClaveScreen()),
  );
  testWidgets(
    'Bienvenida accesible',
    (t) async => _auditar(t, const WelcomeScreen()),
  );
}
