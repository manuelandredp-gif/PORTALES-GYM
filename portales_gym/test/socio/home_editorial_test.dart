import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/home/presentation/home_screen.dart';
import 'package:portales_gym/socio/features/home/presentation/home_weekly_goal.dart';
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
    testWidgets('inicio: cada acceso lleva a su sección a escala $scale', (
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
          for (final d in [...homeMainAccesses, ...homeShortcuts])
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
            homeWeeklyGoalProvider.overrideWith(
              (ref) async => (done: 3, goal: 5),
            ),
            myNoticesProvider.overrideWith(_Notices.new),
          ],
          child: MaterialApp.router(
            theme: TemaSocio.oscuro,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Portales Gym'), findsOneWidget);
      expect(find.textContaining('Ana', findRichText: true), findsOneWidget);
      expect(find.text('3/5 entrenamientos'), findsOneWidget);
      expect(find.text('60%'), findsOneWidget);
      for (final d in [...homeMainAccesses, ...homeShortcuts]) {
        await tester.scrollUntilVisible(find.text(d.title), 200);
        await tester.ensureVisible(find.text(d.title));
        await tester.pumpAndSettle();
        await tester.tap(find.text(d.title));
        await tester.pumpAndSettle();
        expect(find.text('Destino ${d.route}'), findsOneWidget);
        router.go('/');
        await tester.pumpAndSettle();
      }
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
          homeWeeklyGoalProvider.overrideWith(
            (ref) async => (done: 3, goal: 5),
          ),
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
