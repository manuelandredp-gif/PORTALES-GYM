import 'package:flutter/material.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/data/supabase/supabase_init.dart';
import 'package:portales_gym/routing/socio_router.dart';

import '../support/fake_auth_repository.dart';
import '../support/fake_member_repository.dart';

MemberContext _member({bool consent = false, bool completed = false}) =>
    MemberContext(
      id: 'member-a',
      gymId: 'gym-a',
      gymName: 'Gym A',
      name: 'Ana',
      email: 'ana@test.example',
      role: 'socio',
      healthConsent: consent,
      onboardingDone: completed,
      membershipStart: DateTime(2020),
      membershipEnd: DateTime(2100),
      membershipStatus: 'activa',
    );

void main() {
  testWidgets(
    'QR privado vuelve al destino tras login, consentimiento y cuestionario',
    (tester) async {
      final auth = FakeAuthRepository();
      final member = FakeMemberRepository(context: _member());
      final c = ProviderContainer(
        overrides: [
          estadoConexionProvider.overrideWith(
            (ref) async => EstadoConexion.conectado,
          ),
          authRepositoryProvider.overrideWithValue(auth),
          memberRepositoryProvider.overrideWithValue(member),
        ],
      );
      final subscription = c.listen(socioRouterProvider, (_, _) {});
      addTearDown(() {
        subscription.close();
        c.dispose();
        auth.dispose();
      });
      final router = c.read(socioRouterProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp.router(
            theme: TemaSocio.oscuro,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      router.go('/entrada/gym-a');
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/login');
      await auth.iniciarSesion(
        correo: 'ana@test.example',
        password: 'test-only',
      );
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/consentimiento');
      member.context = _member(consent: true);
      c.invalidate(memberContextProvider);
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/onboarding');
      member.context = _member(consent: true, completed: true);
      c.invalidate(memberContextProvider);
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/entrada/gym-a');
      expect(find.text('Registrar asistencia'), findsOneWidget);
    },
  );
}
