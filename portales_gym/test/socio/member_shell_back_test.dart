import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/member_shell.dart';

import '../support/layout_previews.dart';

void main() {
  setUpAll(loadPreviewFonts);
  testWidgets('atrás desde otra pestaña vuelve a Inicio y no cierra la app', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/inicio',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => MemberShell(navigation: shell),
          branches: [
            for (final path in const [
              '/inicio',
              '/logros',
              '/rutinas',
              '/perfil',
              '/nutricion',
              '/progreso',
            ])
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: path,
                    builder: (_, _) => Text('pantalla $path'),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: TemaSocio.oscuro,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Más opciones'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Comida'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comida'));
    await tester.pumpAndSettle();
    expect(find.text('pantalla /nutricion'), findsOneWidget);

    final handled = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(handled, isTrue, reason: 'no debe cerrar la app');
    expect(find.text('pantalla /inicio'), findsOneWidget);
  });

  testWidgets('con letra al 200 % la pestaña activa no corta su nombre', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (path, label) in const [
      ('/inicio', 'Inicio'),
      ('/nutricion', 'Comidas'),
      ('/progreso', 'Progreso'),
      ('/rutinas', 'Entreno'),
      ('/perfil', 'Perfil'),
    ]) {
      final router = GoRouter(
        initialLocation: path,
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, _, shell) => MemberShell(navigation: shell),
            branches: [
              for (final p in const [
                '/inicio',
                '/logros',
                '/rutinas',
                '/perfil',
                '/nutricion',
                '/progreso',
              ])
                StatefulShellBranch(
                  routes: [
                    GoRoute(path: p, builder: (_, _) => const SizedBox()),
                  ],
                ),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: TemaSocio.oscuro,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
      expect(paragraph.didExceedMaxLines, isFalse, reason: label);
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
    }
  });
}
