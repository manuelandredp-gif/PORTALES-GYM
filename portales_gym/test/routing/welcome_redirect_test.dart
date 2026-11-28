import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/routing/member_redirect.dart';

void main() {
  final today = DateTime(2026, 11, 28);
  MemberContext member({bool onboarding = true}) => MemberContext(
    id: 'm',
    gymId: 'g',
    name: 'Ana',
    email: 'ana@portales.test',
    role: 'socio',
    healthConsent: true,
    onboardingDone: onboarding,
    membershipStart: DateTime(2026, 11, 1),
    membershipEnd: DateTime(2026, 12, 31),
    membershipStatus: 'activa',
  );
  String? at(
    String path, {
    bool signedIn = true,
    MemberContext? who,
    bool connected = true,
  }) => memberRedirect(
    path: path,
    connected: connected,
    signedIn: signedIn,
    member: who,
    today: today,
  );

  test('con sesión, la bienvenida lleva directo a Inicio', () {
    expect(at('/', who: member()), '/inicio');
  });
  test('con sesión, la bienvenida lleva al paso pendiente', () {
    expect(at('/', who: null), '/cargando');
    expect(at('/', who: member(onboarding: false)), '/onboarding');
  });
  test('sin sesión o sin conexión, la bienvenida se queda', () {
    expect(at('/', signedIn: false), isNull);
    expect(at('/', connected: false, who: member()), isNull);
  });
}
