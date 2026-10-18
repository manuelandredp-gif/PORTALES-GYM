import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/attendance_history.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/data/supabase/supabase_init.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/socio_app.dart';
import 'package:portales_gym/socio/features/attendance/attendance_screen.dart';
import 'package:portales_gym/socio/features/profile/member_card_screen.dart';
import 'package:portales_gym/socio/features/profile/member_pass_provider.dart';

import '../support/fake_auth_repository.dart';

/// Auditoría de accesibilidad con las pautas que trae Flutter
/// (las mismas que revisan las herramientas de auditoría de apps):
/// - Botones de al menos 48x48 (Android) y 44x44 (iOS).
/// - Todo botón con una etiqueta que lea el lector de pantalla.
/// - Contraste de texto suficiente (WCAG AA: 4.5:1; 3:1 en texto grande).
Future<void> _auditar(WidgetTester tester, EstadoConexion estado) async {
  final handle = tester.ensureSemantics();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        estadoConexionProvider.overrideWith((ref) async => estado),
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
      ],
      child: const SocioApp(),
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
  for (final estado in EstadoConexion.values) {
    testWidgets('pantalla de arranque accesible (${estado.name})', (
      tester,
    ) async {
      await _auditar(tester, estado);
    });
  }

  testWidgets('soporta letra al 200 % en un teléfono pequeño sin desbordarse', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          estadoConexionProvider.overrideWith(
            (ref) async => EstadoConexion.sinRespuesta,
          ),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        ],
        child: const SocioApp(),
      ),
    );
    await tester.pump();

    // Un desborde ("RenderFlex overflowed") se reporta como excepción.
    expect(tester.takeException(), isNull);
  });

  final member = MemberContext(
    id: 'member-a',
    gymId: 'gym-a',
    name: 'Diego Mamani Quispe',
    email: 'diego@portales.test',
    role: 'socio',
    memberCode: 'PG01428',
    healthConsent: true,
    onboardingDone: true,
    gymName: 'Portales Gym',
    membershipStatus: 'activa',
    membershipStart: DateTime(2026, 10, 1),
    membershipEnd: DateTime(2026, 10, 31),
  );

  testWidgets('pantalla de asistencia accesible', (tester) async {
    final handle = tester.ensureSemantics();
    final history = AttendanceHistory(
      days: [DateTime.utc(2026, 10, 12), DateTime.utc(2026, 10, 13)],
      today: DateTime.utc(2026, 10, 14),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: TemaSocio.oscuro,
        home: Scaffold(
          body: AttendanceContent(
            data: AttendanceViewState(history: history),
            previous: () {},
            next: () {},
            select: (_) {},
            refresh: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('pantalla de tarjeta de socio accesible', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: TemaSocio.oscuro,
        home: Scaffold(
          body: MemberCardContent(
            data: MemberPassData(
              member: member,
              today: DateTime(2026, 10, 14),
            ),
            refresh: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });
}
