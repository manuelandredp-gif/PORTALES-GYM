import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/models/gym_notice.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/notices/notice_detail_screen.dart';
import 'package:portales_gym/socio/features/notices/notices_controller.dart';
import 'package:portales_gym/socio/features/notices/notices_screen.dart';

import '../support/layout_previews.dart';
import '../support/phase7_fakes.dart';

List<GymNotice> _sample() => [
  notice(
    'n1',
    'Horario especial por feriado',
    body: 'El lunes abrimos de 8:00 a 14:00. Recepción cerrada por la tarde.',
  ),
  notice(
    'n2',
    'Clase de movilidad para principiantes',
    type: NoticeType.clase,
    startsAt: DateTime.utc(2026, 11, 4, 23),
  ),
  notice(
    'n3',
    'Torneo interno de press banca',
    type: NoticeType.evento,
    read: true,
    startsAt: DateTime.utc(2026, 11, 20, 14),
  ),
];

Future<GoRouter> _mount(
  WidgetTester tester,
  FakeNoticeRepository repo, {
  double textScale = 1,
  String initial = '/avisos',
}) async {
  phoneView(tester, textScale: textScale);
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/avisos', builder: (_, _) => const NoticesScreen()),
      GoRoute(
        path: '/avisos/:id',
        builder: (_, s) =>
            NoticeDetailScreen(noticeId: s.pathParameters['id']!),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        noticeRepositoryProvider.overrideWithValue(repo),
        identidadSesionProvider.overrideWith((_) => Stream.value('member-a')),
        memberContextProvider.overrideWith((_) async => phase7Member),
      ],
      child: RepaintBoundary(
        key: const ValueKey('preview'),
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: TemaSocio.oscuro,
          routerConfig: router,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  setUpAll(loadPreviewFonts);

  testWidgets('lista con no leídos, pestañas y detalle que marca leído', (
    tester,
  ) async {
    final repo = FakeNoticeRepository(_sample());
    final router = await _mount(tester, repo);
    expect(find.text('Tienes 2 avisos sin leer.'), findsOneWidget);
    expect(find.text('Nuevo'), findsNWidgets(2));
    await captureLayoutPreview(tester, 'fase7-avisos-lista');

    await tester.tap(find.text('Logros'));
    await tester.pumpAndSettle();
    expect(find.text('Horario especial por feriado'), findsNothing);
    expect(find.text('Aún no hay logros'), findsOneWidget);
    await tester.tap(find.text('Avisos').last);
    await tester.pumpAndSettle();
    expect(find.text('Clase de movilidad para principiantes'), findsOneWidget);
    await tester.tap(find.text('Todas'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Horario especial por feriado'));
    await tester.pumpAndSettle();
    expect(repo.read, ['n1']);
    expect(find.textContaining('El lunes abrimos'), findsOneWidget);
    await captureLayoutPreview(tester, 'fase7-avisos-detalle');

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Tienes 1 aviso sin leer.'), findsOneWidget);
    expect(find.text('Nuevo'), findsOneWidget);
  });

  testWidgets('un aviso ya leído no se vuelve a marcar', (tester) async {
    final repo = FakeNoticeRepository(_sample());
    await _mount(tester, repo, initial: '/avisos/n3');
    expect(find.text('Torneo interno de press banca'), findsOneWidget);
    expect(find.textContaining('Empieza:'), findsOneWidget);
    expect(repo.read, isEmpty);
  });

  testWidgets('si falla marcar leído lo dice y conserva el estado', (
    tester,
  ) async {
    final repo = FakeNoticeRepository(_sample())
      ..readFailure = const DatosInvalidos('Aviso no disponible');
    await _mount(tester, repo, initial: '/avisos/n1');
    expect(find.textContaining('No se pudo marcar como leído'), findsOneWidget);
  });

  testWidgets('aviso inexistente o de otra audiencia no se muestra', (
    tester,
  ) async {
    final repo = FakeNoticeRepository(_sample());
    await _mount(tester, repo, initial: '/avisos/otro-gimnasio');
    expect(find.text('Aviso no disponible'), findsOneWidget);
    expect(repo.read, isEmpty);
  });

  testWidgets('sin conexión muestra la copia guardada sin marcar leídos', (
    tester,
  ) async {
    final repo = FakeNoticeRepository(_sample(), fromCache: true);
    await _mount(tester, repo);
    expect(find.textContaining('Sin conexión'), findsOneWidget);
    await tester.tap(find.text('Horario especial por feriado'));
    await tester.pumpAndSettle();
    expect(repo.read, isEmpty);
    expect(find.textContaining('se marcará como leído'), findsOneWidget);
  });

  testWidgets('estado vacío y error con reintento', (tester) async {
    final repo = FakeNoticeRepository([])..listFailure = const SinConexion();
    await _mount(tester, repo);
    expect(find.text('No se pudieron cargar los avisos'), findsOneWidget);
    await captureLayoutPreview(tester, 'fase7-avisos-error');
    repo.listFailure = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Aún no hay avisos'), findsOneWidget);
    expect(find.text('Estás al día.'), findsOneWidget);
  });

  testWidgets('letra al 200 % en lista y detalle', (tester) async {
    final repo = FakeNoticeRepository(_sample());
    await _mount(tester, repo, textScale: 2);
    await captureLayoutPreview(tester, 'fase7-avisos-200');
    await scrollWholePage(tester);
    await _mount(tester, repo, textScale: 2, initial: '/avisos/n2');
    await scrollWholePage(tester);
  });
}
