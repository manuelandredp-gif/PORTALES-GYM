import 'dart:async';

import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/data/supabase/supabase_init.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/access/access_screens.dart';
import 'package:portales_gym/socio/features/access/welcome_screen.dart';

import '../support/fake_auth_repository.dart';
import '../support/layout_previews.dart';

Widget _app(Widget screen, FakeAuthRepository auth) => ProviderScope(
  overrides: [
    estadoConexionProvider.overrideWith(
      (ref) async => EstadoConexion.conectado,
    ),
    authRepositoryProvider.overrideWithValue(auth),
  ],
  child: RepaintBoundary(
    key: const ValueKey('preview'),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: TemaSocio.oscuro,
      home: screen,
    ),
  ),
);

void main() {
  setUpAll(loadPreviewFonts);

  for (final (size, scale) in [
    (const Size(360, 800), 1.0),
    (const Size(320, 568), 2.0),
  ]) {
    testWidgets(
      'salir sin aceptar visible y pulsable sobre la barra Android $size $scale',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 34);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final auth = FakeAuthRepository(sesionInicial: true);
        addTearDown(auth.dispose);
        await tester.pumpWidget(_app(const HealthConsentScreen(), auth));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView), const Offset(0, -4000));
        await tester.pumpAndSettle();
        final exit = find.widgetWithText(TextButton, 'Salir sin aceptar');
        expect(
          tester.getRect(exit).bottom,
          lessThanOrEqualTo(size.height - 34),
        );
        expect(tester.getRect(exit).top, greaterThanOrEqualTo(24));
        expect(tester.takeException(), isNull);
        if (scale == 1) {
          await captureLayoutPreview(tester, 'consentimiento-margen-android');
        }
        await tester.tap(exit);
        await tester.pump();
        expect(auth.haySesion, false);
      },
    );
  }

  testWidgets('bienvenida separa logo, título y acciones en teléfono', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 34);
    addTearDown(tester.view.reset);
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    await tester.pumpWidget(_app(const WelcomeScreen(), auth));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/images/logo.webp'),
        tester.element(find.byType(WelcomeScreen)),
      ),
    );
    await tester.pumpAndSettle();
    final logo = tester.getRect(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.semanticLabel == 'Portales Gym',
      ),
    );
    final heading = tester.getRect(find.text('Entrena a tu ritmo.'));
    final primary = tester.getRect(find.byType(FilledButton));
    final secondary = tester.getRect(find.byType(OutlinedButton));
    expect(heading.top - logo.bottom, greaterThanOrEqualTo(24));
    expect(secondary.top - primary.bottom, greaterThanOrEqualTo(16));
    expect(secondary.bottom, lessThanOrEqualTo(766));
    expect(tester.takeException(), isNull);
    await captureLayoutPreview(tester, 'bienvenida-pesas-amarillas');
  });

  testWidgets(
    'reintentar una cuenta muestra carga sin conservar el error anterior',
    (tester) async {
      final pending = Completer<MemberContext>();
      var calls = 0;
      final auth = FakeAuthRepository(sesionInicial: true);
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            identidadSesionProvider.overrideWith(
              (_) => Stream.value(auth.userId),
            ),
            memberContextProvider.overrideWith((_) async {
              if (++calls == 1) throw const SinConexion();
              return pending.future;
            }),
            authRepositoryProvider.overrideWithValue(auth),
          ],
          child: MaterialApp(
            theme: TemaSocio.oscuro,
            home: const AccessLoadingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Revisemos tu acceso'), findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      expect(find.text('Revisemos tu acceso'), findsNothing);
      expect(find.text('Preparando tu cuenta'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      pending.completeError(const SinConexion());
      await tester.pumpAndSettle();
      expect(find.text('Revisemos tu acceso'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final scale in [1.0, 2.0]) {
    testWidgets('error de cuenta accesible con texto $scale', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final auth = FakeAuthRepository(sesionInicial: true);
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(auth),
            identidadSesionProvider.overrideWith(
              (_) => Stream.value(auth.userId),
            ),
            memberContextProvider.overrideWith(
              (_) async => throw const SinConexion(),
            ),
          ],
          child: RepaintBoundary(
            key: const ValueKey('preview'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: TemaSocio.oscuro,
              home: const AccessLoadingScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Revisemos tu acceso'), findsOneWidget);
      await tester.ensureVisible(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await captureLayoutPreview(tester, 'acceso-error-$scale');
    });
  }
}
