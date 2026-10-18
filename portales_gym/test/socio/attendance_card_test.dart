import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/attendance_history.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/core/repositories/attendance_repository.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/routing/member_redirect.dart';
import 'package:portales_gym/socio/features/attendance/attendance_controller.dart';
import 'package:portales_gym/socio/features/attendance/attendance_screen.dart';
import 'package:portales_gym/socio/features/attendance/attendance_calendar.dart';
import 'package:portales_gym/socio/features/profile/member_pass_provider.dart';
import 'package:portales_gym/socio/features/profile/member_card_screen.dart';

import '../support/layout_previews.dart';

const member = MemberContext(
  id: 'member-a',
  gymId: 'gym-a',
  name: 'Diego Mamani Quispe',
  email: 'diego@portales.test',
  role: 'socio',
  memberCode: 'PG01428',
  healthConsent: true,
  onboardingDone: true,
);

class AttendanceFixture implements AttendanceRepository {
  int calls = 0;
  @override
  Future<Result<List<DateTime>>> visits({
    required String memberId,
    required String gymId,
    required DateTime since,
    required DateTime until,
  }) async {
    calls++;
    expect(memberId, 'member-a');
    expect(gymId, 'gym-a');
    return Exito([
      DateTime.parse('2026-10-14T04:30:00Z'),
      DateTime.parse('2026-10-14T05:10:00Z'),
    ]);
  }
}

void main() {
  setUpAll(loadPreviewFonts);
  test(
    'el controlador agrupa la medianoche de Lima, no la fecha UTC',
    () async {
      final repo = AttendanceFixture();
      final container = ProviderContainer(
        overrides: [
          identidadSesionProvider.overrideWith((_) => Stream.value('member-a')),
          memberContextProvider.overrideWith((_) async => member),
          attendanceRepositoryProvider.overrideWithValue(repo),
          clockProvider.overrideWithValue(
            Clock.fixed(DateTime.parse('2026-10-14T20:00:00Z')),
          ),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        attendanceControllerProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);
      final data = await container.read(attendanceControllerProvider.future);
      expect(data.history.days, {
        DateTime.utc(2026, 10, 13),
        DateTime.utc(2026, 10, 14),
      });
      expect(data.streak, 2);
      expect(repo.calls, 1);
      container.read(attendanceControllerProvider.notifier).moveMonth(-1);
      expect(
        container.read(attendanceControllerProvider).value!.month.month,
        9,
      );
    },
  );
  test(
    'otra identidad no lee asistencia; QR ausente no inventa código',
    () async {
      final repo = AttendanceFixture();
      final container = ProviderContainer(
        overrides: [
          identidadSesionProvider.overrideWith((_) => Stream.value('member-b')),
          memberContextProvider.overrideWith((_) async => member),
          attendanceRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        attendanceControllerProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);
      await expectLater(
        container.read(attendanceControllerProvider.future),
        throwsA(anything),
      );
      expect(repo.calls, 0);
      const noCode = MemberContext(
        id: 'b',
        gymId: 'gym-a',
        name: 'Socio',
        email: '',
        role: 'socio',
      );
      expect(
        MemberPassData(member: noCode, today: DateTime(2026, 10, 14)).qr,
        isNull,
      );
    },
  );
  test(
    'tarjeta vencida visible solo tras autenticar; QR no cambia su contrato',
    () {
      final card = MemberPassData(
        member: member,
        today: DateTime(2026, 10, 14),
      );
      expect(card.active, isFalse);
      expect(card.status, 'Sin membresía vigente');
      expect(jsonDecode(card.qr!), {
        'type': 'member_identity',
        'gym_id': 'gym-a',
        'member_code': 'PG01428',
      });
      expect(
        memberRedirect(
          path: '/tarjeta',
          connected: true,
          signedIn: true,
          member: member,
          today: DateTime(2026, 10, 14),
        ),
        isNull,
      );
      expect(
        memberRedirect(
          path: '/tarjeta',
          connected: true,
          signedIn: false,
          member: null,
          today: DateTime(2026, 10, 14),
        ),
        '/login',
      );
    },
  );
  testWidgets(
    'escanear permite volver al calendario y una entrada directa permite volver a Inicio',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/asistencia',
        routes: [
          GoRoute(
            path: '/inicio',
            builder: (_, _) => const Scaffold(body: Text('Inicio de prueba')),
          ),
          GoRoute(
            path: '/asistencia',
            builder: (_, _) => const AttendanceScreen(),
          ),
          GoRoute(
            path: '/escanear',
            builder: (_, _) => Scaffold(
              appBar: AppBar(title: const Text('Escáner de prueba')),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            identidadSesionProvider.overrideWith(
              (_) => Stream.value('member-a'),
            ),
            memberContextProvider.overrideWith((_) async => member),
            attendanceRepositoryProvider.overrideWithValue(AttendanceFixture()),
            clockProvider.overrideWithValue(
              Clock.fixed(DateTime.parse('2026-10-14T20:00:00Z')),
            ),
          ],
          child: MaterialApp.router(
            theme: TemaSocio.oscuro,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Registrar mi entrada'),
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 20,
      );
      await tester.tap(find.text('Registrar mi entrada'));
      await tester.pumpAndSettle();
      expect(find.text('Escáner de prueba'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(AttendanceScreen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Inicio de prueba'), findsOneWidget);
    },
  );
  for (final scale in [1.0, 2.0]) {
    testWidgets('calendario y tarjeta a 360 px con letra $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      DateTime? selected;
      final history = AttendanceHistory(
        days: [
          for (final day in [2, 5, 6, 8, 12, 13, 14])
            DateTime.utc(2026, 10, day),
        ],
        today: DateTime.utc(2026, 10, 14),
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('preview'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: TemaSocio.oscuro,
            home: Scaffold(
              appBar: AppBar(
                title: const Text('Mi constancia'),
                leading: BackButton(onPressed: () {}),
              ),
              body: AttendanceContent(
                data: AttendanceViewState(history: history),
                previous: () {},
                next: () {},
                refresh: () {},
                select: (date) => selected = date,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await captureLayoutPreview(tester, 'asistencia-$scale');
      final day = find.byWidgetPredicate(
        (widget) =>
            widget is AttendanceCalendarDay && widget.cell.date.day == 13,
      );
      await tester.scrollUntilVisible(
        day,
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 25,
      );
      await tester.ensureVisible(day);
      await tester.pumpAndSettle();
      await tester.tap(day);
      expect(selected, DateTime.utc(2026, 10, 13));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byType(AttendanceCalendar));
      await tester.pumpAndSettle();
      await captureLayoutPreview(tester, 'calendario-$scale');
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('preview'),
          child: MaterialApp(
            key: ValueKey('tarjeta-$scale'),
            debugShowCheckedModeBanner: false,
            theme: TemaSocio.oscuro,
            home: Scaffold(
              appBar: AppBar(
                title: const Text('Mi tarjeta'),
                leading: BackButton(onPressed: () {}),
              ),
              body: MemberCardContent(
                data: MemberPassData(
                  member: MemberContext(
                    id: member.id,
                    gymId: member.gymId,
                    name: member.name,
                    email: member.email,
                    role: 'socio',
                    memberCode: member.memberCode,
                    membershipStatus: 'activa',
                    membershipStart: DateTime(2026, 10, 1),
                    membershipEnd: DateTime(2026, 10, 31),
                  ),
                  today: DateTime(2026, 10, 14),
                ),
                refresh: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await captureLayoutPreview(tester, 'tarjeta-$scale');
      await tester.scrollUntilVisible(
        find.byType(QrImageView),
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 25,
      );
      await tester.ensureVisible(find.byType(QrImageView));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MemberCardQr>(find.byType(MemberCardQr)).data.qr,
        contains('PG01428'),
      );
      expect(tester.takeException(), isNull);
      await captureLayoutPreview(tester, 'tarjeta-qr-$scale');
    });
  }
}
