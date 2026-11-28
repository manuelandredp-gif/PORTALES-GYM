import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/admin/features/auth/rol_panel.dart';
import 'package:portales_gym/admin/features/dashboard/admin_dashboard_screen.dart';
import 'package:portales_gym/admin/features/dashboard/dashboard_providers.dart';
import 'package:portales_gym/admin/features/notices/admin_notices_providers.dart';
import 'package:portales_gym/admin/features/notices/admin_notices_screen.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/models/gym_notice.dart';
import 'package:portales_gym/design_system/design_system.dart';

import '../../support/layout_previews.dart';
import '../../support/phase7_fakes.dart';

AdminNoticeBoard _board() => AdminNoticeBoard.fromJson({
  'audience_counts': {'todos': 412, 'activos': 371, 'en_riesgo': 38},
  'notices': [
    for (final (id, title, type, status, segment, reads, reach) in const [
      (
        'a1',
        'Horario especial por feriado',
        'aviso',
        'publicado',
        'todos',
        205,
        412,
      ),
      (
        'a2',
        'Torneo interno de press banca',
        'evento',
        'programado',
        'activos',
        0,
        0,
      ),
      (
        'a3',
        'Te extrañamos: vuelve esta semana',
        'aviso',
        'borrador',
        'en_riesgo',
        0,
        0,
      ),
      (
        'a4',
        'Cambio de horario de spinning',
        'clase',
        'archivado',
        'activos',
        120,
        0,
      ),
    ])
      {
        'id': id,
        'type': type,
        'title': title,
        'body': null,
        'image_url': null,
        'publish_at': '2026-11-01T14:00:00Z',
        'starts_at': type == 'aviso' ? null : '2026-11-20T14:00:00Z',
        'ends_at': null,
        'status': status,
        'segment': segment,
        'reads': reads,
        'reach': reach,
      },
  ],
});

Future<void> _desktop(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(loadPreviewFonts);

  group('avisos del panel', () {
    Future<FakeAdminNoticeRepository> mount(
      WidgetTester tester,
      RolPanel rol,
    ) async {
      await _desktop(tester);
      final repo = FakeAdminNoticeRepository(_board());
      await tester.pumpWidget(
        previewApp(
          theme: TemaAdmin.oscuro,
          overrides: [adminNoticeRepositoryProvider.overrideWithValue(repo)],
          child: Scaffold(body: AdminNoticesScreen(rol: rol)),
        ),
      );
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('lista estado, audiencia y lecturas (fórmula del MVP)', (
      tester,
    ) async {
      final repo = await mount(tester, RolPanel.admin);
      expect(find.text('205 de 412 leyeron (50 %)'), findsOneWidget);
      for (final s in ['Publicado', 'Programado', 'Borrador', 'Archivado']) {
        expect(find.text(s), findsOneWidget);
      }
      expect(find.textContaining('En riesgo de baja'), findsOneWidget);
      // El archivado no ofrece edición.
      expect(find.text('Editar'), findsNWidgets(3));
      expect(repo.boardCalls, 1);
      await captureLayoutPreview(tester, 'fase7-panel-avisos');
    });

    testWidgets('el editor valida antes de enviar y guarda con audiencia', (
      tester,
    ) async {
      final repo = await mount(tester, RolPanel.owner);
      await tester.tap(find.text('Nuevo aviso'));
      await tester.pumpAndSettle();
      expect(find.text('Todos los socios (412 hoy)'), findsOneWidget);
      await captureLayoutPreview(tester, 'fase7-panel-aviso-editor');
      await tester.enterText(find.widgetWithText(TextField, 'Título'), 'Ok');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('entre 3 y 120'), findsOneWidget);
      expect(repo.saves, isEmpty);

      await tester.enterText(
        find.widgetWithText(TextField, 'Título'),
        'Mantenimiento de duchas',
      );
      await tester.tap(find.text('Todos los socios (412 hoy)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Solo activos (371 hoy)').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      final (id, draft) = repo.saves.single;
      expect(id, isNull);
      expect(draft.segment, NoticeSegment.activos);
      expect(draft.isDraft, isFalse);
      expect(find.text('Nuevo aviso'), findsOneWidget);
      expect(repo.boardCalls, 2);
    });

    testWidgets(
      'un evento exige fecha de inicio y el error del servidor se muestra',
      (tester) async {
        final repo = await mount(tester, RolPanel.admin);
        repo.saveFailure = const DatosInvalidos('Aviso no encontrado');
        await tester.tap(find.text('Editar').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Guardar'));
        await tester.pumpAndSettle();
        expect(find.text('Aviso no encontrado'), findsOneWidget);
        expect(repo.saves.single.$1, 'a1');
        expect(
          repo.saves.single.$2.publishAt,
          DateTime.parse('2026-11-01T14:00:00Z'),
        );
      },
    );

    testWidgets('archivar pide confirmación', (tester) async {
      final repo = await mount(tester, RolPanel.admin);
      await tester.tap(find.text('Archivar').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Archivar'));
      await tester.pumpAndSettle();
      expect(repo.archived, ['a1']);
    });

    testWidgets('el coach no consulta ni publica avisos', (tester) async {
      final repo = await mount(tester, RolPanel.coach);
      expect(
        find.textContaining('corresponde a administración'),
        findsOneWidget,
      );
      expect(find.text('Nuevo aviso'), findsNothing);
      expect(repo.boardCalls, 0);
    });
  });

  group('dashboard', () {
    Future<FakeGymMetricsRepository> mount(
      WidgetTester tester,
      RolPanel rol, {
      bool validated = false,
      bool isDefault = true,
      Failure? failure,
    }) async {
      await _desktop(tester);
      final repo = FakeGymMetricsRepository(
        dashboardFixture(validated: validated, isDefault: isDefault),
      )..failure = failure;
      // Un ProviderScope nuevo por montaje: no reutiliza el contenedor anterior.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        previewApp(
          theme: TemaAdmin.oscuro,
          overrides: [gymMetricsRepositoryProvider.overrideWithValue(repo)],
          child: Scaffold(body: AdminDashboardScreen(rol: rol)),
        ),
      );
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('muestra KPIs y reglas como pendientes, nunca aprobadas', (
      tester,
    ) async {
      final repo = await mount(tester, RolPanel.admin);
      expect(repo.requestedDays, [28]);
      expect(find.text('Socios activos'), findsOneWidget);
      expect(find.text('63 %'), findsOneWidget);
      expect(
        find.textContaining('Pendientes de validación del dueño'.toLowerCase()),
        findsOneWidget,
      );
      expect(find.textContaining('no están aprobados'), findsOneWidget);
      expect(find.textContaining('Validadas'), findsNothing);
      expect(find.text('Validar como dueño'), findsNothing);
      expect(
        find.textContaining('no se muestra un porcentaje de ocupación'),
        findsOneWidget,
      );
      await captureLayoutPreview(tester, 'fase7-panel-dashboard');
      await tester.scrollUntilVisible(
        find.text('Socio de prueba sin visitas · PG-T2'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(
        find.text('Socio de prueba sin visitas · PG-T2'),
      );
      await tester.pumpAndSettle();
      await captureLayoutPreview(tester, 'fase7-panel-retencion');

      await tester.scrollUntilVisible(
        find.text('7 días'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('7 días'));
      await tester.pumpAndSettle();
      expect(repo.requestedDays, [28, 7]);
    });

    testWidgets('editar reglas las guarda como propuesta', (tester) async {
      final repo = await mount(tester, RolPanel.admin);
      await tester.scrollUntilVisible(
        find.text('Editar reglas'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Editar reglas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar reglas'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Riesgo alto: días sin venir'),
        '14',
      );
      await tester.tap(find.text('Guardar como propuesta'));
      await tester.pumpAndSettle();
      final saved = repo.savedRules.single;
      expect(saved.highDays, 14);
      expect(saved.validatedByOwner, isFalse);
    });

    testWidgets(
      'solo el dueño ve «Validar» y únicamente sobre reglas guardadas',
      (tester) async {
        var repo = await mount(tester, RolPanel.owner);
        expect(find.text('Validar como dueño'), findsNothing);
        repo = await mount(tester, RolPanel.owner, isDefault: false);
        await tester.scrollUntilVisible(
          find.text('Validar como dueño'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('Validar como dueño'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Validar como dueño'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Validar'));
        await tester.pumpAndSettle();
        expect(repo.validations, 1);
        repo = await mount(tester, RolPanel.admin, isDefault: false);
        expect(find.text('Validar como dueño'), findsNothing);
      },
    );

    testWidgets('error y coach', (tester) async {
      await mount(tester, RolPanel.admin, failure: const SinConexion());
      expect(find.textContaining('Sin conexión'), findsOneWidget);
      final coach = await mount(tester, RolPanel.coach);
      expect(find.textContaining('consulta administración'), findsOneWidget);
      expect(coach.requestedDays, isEmpty);
    });
  });
}
