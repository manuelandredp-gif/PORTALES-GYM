import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/data/supabase/supabase_init.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/routing/member_redirect.dart';
import 'package:portales_gym/routing/socio_router.dart';
import 'package:portales_gym/shared/licenses/font_licenses.dart';
import 'package:portales_gym/shared/licenses/app_licenses_page.dart';

import '../support/fake_auth_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<LicenseEntry> notices;
  setUpAll(() async {
    notices = await bundledFontLicenses().toList();
  });
  setUp(() {
    LicenseRegistry.reset();
    // Real bundled notices, loaded before widget fake time starts. Asset I/O is
    // covered separately below; navigation must not depend on disk scheduling.
    LicenseRegistry.addLicense(() => Stream.fromIterable(notices));
  });

  test(
    'both bundled font notices retain the complete original license',
    () async {
      final entries = await bundledFontLicenses().toList();
      expect(entries.map((e) => e.packages.single), ['Inter', 'Big Shoulders']);
      for (final entry in entries) {
        final text = entry.paragraphs.map((p) => p.text).join('\n');
        expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'));
        expect(text, contains('TERMINATION'));
        expect(text, contains('DISCLAIMER'));
      }
    },
  );

  for (final connection in [
    EstadoConexion.sinConfigurar,
    EstadoConexion.sinRespuesta,
  ]) {
    testWidgets(
      'licenses work during initialization and after $connection at 200 percent',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final pending = Completer<EstadoConexion>();
        final auth = FakeAuthRepository();
        final container = ProviderContainer(
          overrides: [
            estadoConexionProvider.overrideWith((ref) => pending.future),
            authRepositoryProvider.overrideWithValue(auth),
          ],
        );
        addTearDown(() {
          container.dispose();
          auth.dispose();
        });
        final router = container.read(socioRouterProvider);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: TemaSocio.oscuro,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final link = find.text('Licencias de la aplicación');
        await tester.ensureVisible(link);
        await tester.tap(link);
        await tester.pump();
        await tester.pumpAndSettle();
        expect(find.byType(AppLicensesPage), findsOneWidget);
        expect(find.text('Licencias'), findsOneWidget);
        expect(find.text('Inter'), findsOneWidget);
        pending.complete(connection);
        await tester.pumpAndSettle();
        expect(find.byType(AppLicensesPage), findsOneWidget);
        await tester.ensureVisible(find.text('Inter'));
        await tester.tap(find.text('Inter'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.textContaining('SIL OPEN FONT LICENSE'),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.textContaining('SIL OPEN FONT LICENSE'), findsWidgets);
        expect(tester.takeException(), isNull);
        expect(auth.llamadasIniciarSesion, 0);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  test(
    'only the exact licenses path is public; member gates stay enforced',
    () {
      String? redirect(String path, {bool connected = true}) => memberRedirect(
        path: path,
        connected: connected,
        signedIn: false,
        member: null,
        today: DateTime(2026, 11, 2),
      );
      expect(redirect('/licencias', connected: false), isNull);
      expect(redirect('/licencias'), isNull);
      expect(redirect('/licencias/privado'), '/login');
      expect(redirect('/rutinas'), '/login');
      expect(redirect('/perfil/eliminar'), '/login');
    },
  );
}
