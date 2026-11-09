import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/home/presentation/home_screen.dart';
import 'package:portales_gym/socio/features/home/presentation/home_feature_card.dart';
import 'package:portales_gym/socio/features/notices/notices_controller.dart';
import 'package:portales_gym/socio/features/training/training_providers.dart';

import '../support/layout_previews.dart';

class _Notices extends MyNoticesController {
  @override
  Future<NoticeFeed> build() async => const NoticeFeed(
    notices: [],
    fromCache: false,
    scope: (memberId: 'a', gymId: 'g'),
  );
}

void main() {
  setUpAll(loadPreviewFonts);
  for (final scale in [1.0, 2.0]) {
    testWidgets('editorial home all destinations and menu at scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
          for (final d in homeDestinations)
            GoRoute(
              path: d.route,
              builder: (_, _) => Scaffold(body: Text('Destino ${d.route}')),
            ),
          GoRoute(
            path: '/escanear',
            builder: (_, _) => const Scaffold(body: Text('Escáner')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memberContextProvider.overrideWith(
              (ref) async => const MemberContext(
                id: 'a',
                gymId: 'g',
                name: 'Ana Flores',
                email: '',
                role: 'socio',
              ),
            ),
            workoutSyncProvider.overrideWith((ref) {}),
            myNoticesProvider.overrideWith(_Notices.new),
          ],
          child: MaterialApp.router(
            theme: TemaSocio.oscuro,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('PORTALES GYM'), findsOneWidget);
      expect(find.text('Bienvenido'), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
      for (final d in homeDestinations) {
        await tester.scrollUntilVisible(find.text(d.title), 200);
        await tester.ensureVisible(find.text(d.title));
        await tester.pumpAndSettle();
        await tester.tap(find.text(d.title));
        await tester.pumpAndSettle();
        expect(find.text('Destino ${d.route}'), findsOneWidget);
        router.go('/');
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.byTooltip('Abrir menú'));
      await tester.tap(find.byTooltip('Abrir menú'));
      await tester.pumpAndSettle();
      expect(find.text('Tu Portales Gym'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('home photographic preview', (tester) async {
    tester.view.physicalSize = const Size(390, 1540);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const boundary = ValueKey('preview');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memberContextProvider.overrideWith(
            (ref) async => const MemberContext(
              id: 'a',
              gymId: 'g',
              name: 'Ana Flores',
              email: '',
              role: 'socio',
            ),
          ),
          workoutSyncProvider.overrideWith((ref) {}),
          myNoticesProvider.overrideWith(_Notices.new),
        ],
        child: MaterialApp(
          theme: TemaSocio.oscuro,
          home: Scaffold(
            body: RepaintBoundary(key: boundary, child: const HomeScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await captureLayoutPreview(tester, 'inicio-portales');
    expect(tester.takeException(), isNull);
  });
}
